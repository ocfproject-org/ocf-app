// SPDX-License-Identifier: Apache-2.0
#include "timeline_render.hpp"

#include <FLAC/metadata.h>
#include <FLAC/stream_encoder.h>
#include <atomic>
#include <cerrno>
#include <cstdio>
#include <cstring>
#include <cstdlib>
#include <filesystem>
#include <fcntl.h>
#include <sys/stat.h>
#ifdef _WIN32
#include <io.h>
#else
#include <unistd.h>
#endif

namespace {
using Metadata = std::unique_ptr<FLAC__StreamMetadata, decltype(&FLAC__metadata_object_delete)>;
using Encoder = std::unique_ptr<FLAC__StreamEncoder, decltype(&FLAC__stream_encoder_delete)>;

class Stage {
 public:
  explicit Stage(const char* path) : path_(std::filesystem::u8path(path)) {}
  Stage(const Stage&) = delete;
  Stage& operator=(const Stage&) = delete;
  ~Stage() {
    if (file_) std::fclose(file_);
    if (owned_ && !complete_) {
      std::error_code ec;
      std::filesystem::remove(path_, ec);
    }
  }

  ma_result open() {
#ifdef _WIN32
    const int fd = _wopen(path_.c_str(), _O_WRONLY | _O_CREAT | _O_EXCL |
                           _O_BINARY | _O_NOINHERIT, _S_IREAD | _S_IWRITE);
#else
    const int fd = ::open(path_.c_str(), O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0600);
#endif
    if (fd < 0) return errno == EEXIST ? MA_ALREADY_EXISTS : MA_IO_ERROR;
    owned_ = true;
#ifdef _WIN32
    file_ = _fdopen(fd, "wb");
    if (!file_) _close(fd);
#else
    file_ = fdopen(fd, "wb");
    if (!file_) close(fd);
#endif
    return file_ ? MA_SUCCESS : MA_IO_ERROR;
  }

  ma_result finish() {
    if (!file_) return MA_IO_ERROR;
    const auto file = file_;
    file_ = nullptr;
    const bool flushed = std::fflush(file) == 0;
    const bool closed = std::fclose(file) == 0;
    complete_ = flushed && closed;
    return complete_ ? MA_SUCCESS : MA_IO_ERROR;
  }

  static FLAC__StreamEncoderWriteStatus write(
      const FLAC__StreamEncoder*, const FLAC__byte* bytes, size_t len,
      uint32_t, uint32_t, void* ctx) {
    const auto file = static_cast<Stage*>(ctx)->file_;
    return std::fwrite(bytes, 1, len, file) == len ?
        FLAC__STREAM_ENCODER_WRITE_STATUS_OK : FLAC__STREAM_ENCODER_WRITE_STATUS_FATAL_ERROR;
  }
  static FLAC__StreamEncoderSeekStatus seek(
      const FLAC__StreamEncoder*, FLAC__uint64 offset, void* ctx) {
    const auto file = static_cast<Stage*>(ctx)->file_;
    if (offset > static_cast<FLAC__uint64>(INT64_MAX)) return FLAC__STREAM_ENCODER_SEEK_STATUS_ERROR;
#ifdef _WIN32
    const auto result = _fseeki64(file, static_cast<int64_t>(offset), SEEK_SET);
#else
    const auto result = fseeko(file, static_cast<off_t>(offset), SEEK_SET);
#endif
    return result == 0 ? FLAC__STREAM_ENCODER_SEEK_STATUS_OK :
                         FLAC__STREAM_ENCODER_SEEK_STATUS_ERROR;
  }
  static FLAC__StreamEncoderTellStatus tell(
      const FLAC__StreamEncoder*, FLAC__uint64* offset, void* ctx) {
    const auto file = static_cast<Stage*>(ctx)->file_;
#ifdef _WIN32
    const auto position = _ftelli64(file);
#else
    const auto position = ftello(file);
#endif
    if (position < 0) return FLAC__STREAM_ENCODER_TELL_STATUS_ERROR;
    *offset = static_cast<FLAC__uint64>(position);
    return FLAC__STREAM_ENCODER_TELL_STATUS_OK;
  }

 private:
  std::filesystem::path path_;
  std::FILE* file_ = nullptr;
  bool owned_ = false;
  bool complete_ = false;
};

std::uint32_t network_u32(const std::uint8_t* p) {
  return (std::uint32_t(p[0]) << 24) | (std::uint32_t(p[1]) << 16) |
         (std::uint32_t(p[2]) << 8) | p[3];
}

unsigned png_channels(unsigned color) {
  switch (color) {
    case 0: return 1;
    case 2: return 3;
    case 4: return 2;
    case 6: return 4;
    default: return 0;
  }
}

bool valid_png_header(const std::uint8_t* p, std::uint32_t size) {
  constexpr std::uint8_t header[] = {137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13,
                                      'I', 'H', 'D', 'R'};
  return p && size >= 45 && size <= 2 * 1024 * 1024 &&
         std::memcmp(p, header, sizeof header) == 0 &&
         network_u32(p + 16) != 0 && network_u32(p + 20) != 0 &&
         std::uint64_t(network_u32(p + 16)) * network_u32(p + 20) <= 12 * 1024 * 1024 &&
         png_channels(p[25]) != 0 &&
         (p[24] == 8 || p[24] == 16 ||
          (p[25] == 0 && (p[24] == 1 || p[24] == 2 || p[24] == 4)));
}

FLAC__int32 s24(float value) {
  const double clamped = std::max(-1., std::min(1., static_cast<double>(value)));
  if (clamped <= -1.) return -8388608;
  return static_cast<FLAC__int32>(std::llround(clamped * 8388607.));
}
}  // namespace

static int render_timeline_flac(const ocf_timeline_block* blocks, uint32_t count,
                             const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                             uint64_t stop, uint64_t fade, const ocf_timeline_c1* waking,
                             const char* destination, const char* title,
                             const uint8_t* png, uint32_t png_size,
                             ocf_export_progress progress, void* context,
                             const ocf_timeline_c1_window* window, uint32_t window_count = 1,
                             std::optional<std::uint64_t> bed_transition_frames = std::nullopt,
                             ocf::TimelineStream::OptionalMix mix = {std::nullopt, ocf::TimelineStream::TransitionCue::none, {}},
                             uint64_t final_fade = 0, const ocf_timeline_join* joins = nullptr,
                             uint32_t join_count = 0, float master = 1.f) {
  try {
    if (!destination || !*destination || !title || !*title ||
        std::strlen(title) > 4096 || !valid_png_header(png, png_size))
      return MA_INVALID_ARGS;
    const auto active = [&](uint64_t frames, uint64_t total) {
      return !progress || progress(frames, total, context) != 0;
    };
    if (!active(0, 0)) return MA_CANCELLED;

    Metadata comments(FLAC__metadata_object_new(FLAC__METADATA_TYPE_VORBIS_COMMENT),
                      FLAC__metadata_object_delete);
    Metadata picture(FLAC__metadata_object_new(FLAC__METADATA_TYPE_PICTURE),
                     FLAC__metadata_object_delete);
    Metadata seektable(FLAC__metadata_object_new(FLAC__METADATA_TYPE_SEEKTABLE),
                       FLAC__metadata_object_delete);
    Stage stage(destination);
    Encoder encoder(FLAC__stream_encoder_new(), FLAC__stream_encoder_delete);
    if (!comments || !picture || !seektable || !encoder) return MA_OUT_OF_MEMORY;
    FLAC__StreamMetadata_VorbisComment_Entry entry{};
    if (!FLAC__metadata_object_vorbiscomment_entry_from_name_value_pair(&entry, "TITLE", title))
      return MA_INVALID_ARGS;
    if (!FLAC__metadata_object_vorbiscomment_append_comment(comments.get(), entry, false)) {
      std::free(entry.entry);
      return MA_OUT_OF_MEMORY;
    }
    picture->data.picture.type = FLAC__STREAM_METADATA_PICTURE_TYPE_FRONT_COVER;
    picture->data.picture.width = network_u32(png + 16);
    picture->data.picture.height = network_u32(png + 20);
    picture->data.picture.depth = png[24] * png_channels(png[25]);
    char mime[] = "image/png";
    if (!FLAC__metadata_object_picture_set_mime_type(picture.get(), mime, true) ||
        !FLAC__metadata_object_picture_set_data(picture.get(), const_cast<uint8_t*>(png),
                                                png_size, true))
      return MA_OUT_OF_MEMORY;

    std::array<FLAC__int32, ocf::TimelineStream::batch * 2> out{};
    uint64_t frames_written = 0;
    auto sink = [&](const ocf::Stereo* pcm, uint32_t size, uint64_t first, uint64_t total) {
      if (!first) {
        if (!active(0, total)) return MA_CANCELLED;
        FLAC__StreamMetadata* tags[] = {comments.get(), picture.get(), seektable.get()};
        if (!FLAC__metadata_object_seektable_template_append_spaced_points_by_samples(
                seektable.get(), 5 * ocf::TimelineStream::rate, total) ||
            !FLAC__stream_encoder_set_channels(encoder.get(), 2) ||
            !FLAC__stream_encoder_set_bits_per_sample(encoder.get(), 24) ||
            !FLAC__stream_encoder_set_sample_rate(encoder.get(), ocf::TimelineStream::rate) ||
            !FLAC__stream_encoder_set_compression_level(encoder.get(), 5) ||
            !FLAC__stream_encoder_set_verify(encoder.get(), true) ||
            !FLAC__stream_encoder_set_total_samples_estimate(encoder.get(), total) ||
            !FLAC__stream_encoder_set_metadata(encoder.get(), tags, 3))
          return MA_ERROR;
        const auto opened = stage.open();
        if (opened != MA_SUCCESS) return opened;
        if (FLAC__stream_encoder_init_stream(encoder.get(), Stage::write, Stage::seek, Stage::tell,
                                             nullptr, &stage) != FLAC__STREAM_ENCODER_INIT_STATUS_OK)
          return MA_IO_ERROR;
      } else if (!active(first, total)) return MA_CANCELLED;
      for (std::uint32_t i = 0; i < size; ++i) {
        out[i * 2] = s24(pcm[i].left);
        out[i * 2 + 1] = s24(pcm[i].right);
      }
      if (!FLAC__stream_encoder_process_interleaved(encoder.get(), out.data(), size))
        return MA_IO_ERROR;
      frames_written += size;
      return MA_SUCCESS;
    };
    const auto result = ocf::render_timeline_pcm(blocks, count, sweeps, sweep_count, stop, fade,
        waking, master, sink, [] { return false; }, window, window_count, bed_transition_frames, mix, final_fade, joins, join_count);
    if (result != MA_SUCCESS) return result;
    if (!active(frames_written, frames_written)) return MA_CANCELLED;
    if (!FLAC__stream_encoder_finish(encoder.get())) return MA_IO_ERROR;
    return stage.finish();
  } catch (const std::bad_alloc&) {
    return MA_OUT_OF_MEMORY;
  } catch (...) {
    return MA_ERROR;
  }
}

int ocf_render_timeline_flac(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1* waking, const char* destination,
    const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context) {
  return render_timeline_flac(blocks, count, sweeps, sweep_count, stop, fade,
                             waking, destination, title, png, png_size, progress, context, nullptr);
}

int ocf_render_timeline_flac_v2(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* waking, const char* destination,
    const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context) {
  return render_timeline_flac(blocks, count, sweeps, sweep_count, stop, fade,
                             nullptr, destination, title, png, png_size, progress, context, waking);
}

int ocf_render_timeline_flac_v3(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context) {
  if ((windows == nullptr) != (window_count == 0)) return MA_INVALID_ARGS;
  return render_timeline_flac(blocks, count, sweeps, sweep_count, stop, fade,
                             nullptr, destination, title, png, png_size, progress, context,
                             windows, window_count);
}

int ocf_render_timeline_flac_v4(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context, uint64_t bed_transition_frames) {
  if ((windows == nullptr) != (window_count == 0) ||
      bed_transition_frames < ocf::TimelineStream::minimum_requested_blend ||
      bed_transition_frames > ocf::TimelineStream::maximum_requested_blend) return MA_INVALID_ARGS;
  return render_timeline_flac(blocks, count, sweeps, sweep_count, stop, fade,
                             nullptr, destination, title, png, png_size, progress, context,
                             windows, window_count, bed_transition_frames);
}

int ocf_render_timeline_flac_v5(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context, uint64_t bed_transition_frames, uint32_t mix_flags) {
  const auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix || (windows == nullptr) != (window_count == 0) ||
      (bed_transition_frames && (bed_transition_frames < ocf::TimelineStream::minimum_requested_blend ||
      bed_transition_frames > ocf::TimelineStream::maximum_requested_blend))) return MA_INVALID_ARGS;
  return render_timeline_flac(blocks, count, sweeps, sweep_count, stop, fade,
                             nullptr, destination, title, png, png_size, progress, context,
                             windows, window_count,
                             bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt, *mix);
}

int ocf_render_timeline_flac_v6(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context, uint64_t bed_transition_frames,
    uint32_t mix_flags, const char* ambience) {
  auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix || mix->noise || !ambience || !*ambience ||
      (windows == nullptr) != (window_count == 0) ||
      (bed_transition_frames && (bed_transition_frames < ocf::TimelineStream::minimum_requested_blend ||
      bed_transition_frames > ocf::TimelineStream::maximum_requested_blend))) return MA_INVALID_ARGS;
  try {
    mix->ambience = ambience;
    return render_timeline_flac(blocks, count, sweeps, sweep_count, stop, fade,
        nullptr, destination, title, png, png_size, progress, context,
        windows, window_count,
        bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt, *mix);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}

int ocf_render_timeline_flac_v7(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context, uint64_t bed_transition_frames,
    uint32_t mix_flags, const char* ambience, uint64_t final_fade) {
  auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix || (ambience && (!*ambience || mix->noise)) ||
      (windows == nullptr) != (window_count == 0) ||
      (bed_transition_frames && (bed_transition_frames < ocf::TimelineStream::minimum_requested_blend ||
      bed_transition_frames > ocf::TimelineStream::maximum_requested_blend))) return MA_INVALID_ARGS;
  try {
    if (ambience) mix->ambience = ambience;
    return render_timeline_flac(blocks, count, sweeps, sweep_count, stop, fade,
        nullptr, destination, title, png, png_size, progress, context,
        windows, window_count,
        bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt,
        *mix, final_fade);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}

int ocf_render_timeline_flac_v8(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context, uint64_t bed_transition_frames,
    uint32_t mix_flags, const char* ambience, uint64_t final_fade,
    const ocf_timeline_join* joins, uint32_t join_count) {
  auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix || (ambience && (!*ambience || mix->noise)) ||
      (windows == nullptr) != (window_count == 0) ||
      (bed_transition_frames && (bed_transition_frames < ocf::TimelineStream::minimum_requested_blend ||
      bed_transition_frames > ocf::TimelineStream::maximum_requested_blend))) return MA_INVALID_ARGS;
  try {
    if (ambience) mix->ambience = ambience;
    return render_timeline_flac(blocks, count, sweeps, sweep_count, stop, fade,
        nullptr, destination, title, png, png_size, progress, context,
        windows, window_count,
        bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt,
        *mix, final_fade, joins, join_count);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}

int ocf_render_timeline_flac_v9(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context, uint64_t bed_transition_frames,
    uint32_t mix_flags, const char* ambience, uint64_t final_fade,
    const ocf_timeline_join* joins, uint32_t join_count, const ocf_interval_cue* intervals, uint32_t interval_count) {
  auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix || (ambience && (!*ambience || mix->noise)) ||
      (windows == nullptr) != (window_count == 0) ||
      (bed_transition_frames && (bed_transition_frames < ocf::TimelineStream::minimum_requested_blend ||
      bed_transition_frames > ocf::TimelineStream::maximum_requested_blend))) return MA_INVALID_ARGS;
  try {
    if (!ocf::decode_interval_specs(*mix,intervals,interval_count,count)) return MA_INVALID_ARGS;
    if (ambience) mix->ambience = ambience;
    return render_timeline_flac(blocks, count, sweeps, sweep_count, stop, fade,
        nullptr, destination, title, png, png_size, progress, context,
        windows, window_count,
        bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt,
        *mix, final_fade, joins, join_count);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}

#if defined(OCF_GUIDED_VISUAL_AUDIO)
int ocf_render_guided_visual_mix_flac_v1(
    const ocf_timeline_block* block, const char* ambience, float ambience_gain,
    float master_gain, const char* destination, const char* title,
    const uint8_t* png, uint32_t png_size, ocf_export_progress progress, void* context) {
  if (!block || (ambience && !*ambience) || block->voice_count > 1 ||
      (block->voice_count && !block->voices) || !std::isfinite(ambience_gain) ||
      ambience_gain < 0 || ambience_gain > 1 || !std::isfinite(master_gain) ||
      master_gain < 0 || master_gain > 1) return MA_INVALID_ARGS;
  try {
    ocf::TimelineStream::OptionalMix mix;
    if (ambience) mix.ambience = ambience;
    mix.visual_gains = std::make_shared<ocf::TimelineStream::VisualGains>(
        block->bed_gain, block->voice_count ? block->voices[0].gain : 0.f, ambience_gain);
    return render_timeline_flac(block, 1, nullptr, 0, 0, 0, nullptr,
        destination, title, png, png_size, progress, context, nullptr, 0,
        std::nullopt, mix, 0, nullptr, 0, master_gain);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}
#endif

struct ocf_export_cancel {
  std::atomic<bool> requested{false};
};

ocf_export_cancel* ocf_export_cancel_new() {
  return new (std::nothrow) ocf_export_cancel;
}

void ocf_export_cancel_request(ocf_export_cancel* token) {
  if (token) token->requested.store(true, std::memory_order_release);
}

int ocf_export_cancel_active(const ocf_export_cancel* token) {
  return token && !token->requested.load(std::memory_order_acquire);
}

void ocf_export_cancel_free(ocf_export_cancel* token) {
  delete token;
}

int ocf_publish_timeline_flac(const char* staged, const char* target) {
  try {
    if (!staged || !*staged || !target || !*target) return MA_INVALID_ARGS;
    const auto from = std::filesystem::u8path(staged);
    const auto to = std::filesystem::u8path(target);
    if (!std::filesystem::is_regular_file(std::filesystem::symlink_status(from)))
      return MA_INVALID_FILE;
#ifdef _WIN32
    if (MoveFileExW(from.c_str(), to.c_str(), 0)) return MA_SUCCESS;
    const auto error = GetLastError();
    return error == ERROR_ALREADY_EXISTS || error == ERROR_FILE_EXISTS
        ? MA_ALREADY_EXISTS : MA_IO_ERROR;
#else
#if defined(__linux__) && !defined(__ANDROID__) && defined(RENAME_NOREPLACE)
    if (renameat2(AT_FDCWD, from.c_str(), AT_FDCWD, to.c_str(), RENAME_NOREPLACE) == 0)
      return MA_SUCCESS;
    if (errno == EEXIST) return MA_ALREADY_EXISTS;
    if (errno != EINVAL && errno != ENOSYS && errno != EOPNOTSUPP) return MA_IO_ERROR;
#endif
    std::error_code error;
    std::filesystem::create_hard_link(from, to, error);
    if (!error) return MA_SUCCESS;
    return error == std::errc::file_exists ? MA_ALREADY_EXISTS : MA_IO_ERROR;
#endif
  } catch (...) {
    return MA_IO_ERROR;
  }
}
