// SPDX-License-Identifier: Apache-2.0
#include "engine.h"
#include "audio_file.hpp"

#include <array>
#include <algorithm>
#include <cmath>
#include <string_view>

static int extract(const char* source, const char* destination,
                   double from, double to, ma_uint64 timeline_frames) {
  constexpr ma_uint64 max_bytes = 512ULL * 1024 * 1024;
  if (!source || !destination || !*source || !*destination ||
      !std::isfinite(from) || !std::isfinite(to) ||
      from < 0 || to <= from || to > 86400) return MA_INVALID_ARGS;
  // Native callers must supply a fresh destination in app-owned staging.
  ma_decoder decoder{};
  auto config = ma_decoder_config_init(ma_format_f32, 0, 0);
  if (timeline_frames != 0) {
    const std::string_view name(source);
    const auto dot = name.rfind('.');
    const auto extension = dot == std::string_view::npos ? std::string_view{} : name.substr(dot);
    if (extension == ".wav") config.encodingFormat = ma_encoding_format_wav;
    else if (extension == ".flac") config.encodingFormat = ma_encoding_format_flac;
    else return MA_FORMAT_NOT_SUPPORTED;
  }
  auto code = ocf::open_decoder(source, &config, &decoder);
  if (code != MA_SUCCESS) return code;
  struct DecoderGuard {
    ma_decoder& value;
    ~DecoderGuard() { ma_decoder_uninit(&value); }
  } input{decoder};
  const auto channels = decoder.outputChannels;
  const auto rate = decoder.outputSampleRate;
  if ((channels != 1 && channels != 2) || rate == 0 || rate > 384000)
    return MA_FORMAT_NOT_SUPPORTED;
  const auto first = static_cast<ma_uint64>(std::llround(from * rate));
  const auto end = static_cast<ma_uint64>(std::llround(to * rate));
  if (first >= end || end - first > max_bytes / (channels * sizeof(float)))
    return MA_OUT_OF_RANGE;
  ma_uint64 length = 0;
  code = ma_decoder_get_length_in_pcm_frames(&decoder, &length);
  if (code != MA_SUCCESS) return code;
  if (timeline_frames != 0 && (rate != 48000 || length != timeline_frames))
    return MA_FORMAT_NOT_SUPPORTED;
  if (end > length) return MA_OUT_OF_RANGE;
  if (first != 0) {
    code = ma_decoder_seek_to_pcm_frame(&decoder, first);
    if (code != MA_SUCCESS) return code;
  }
  const auto output_cfg = ma_encoder_config_init(
      ma_encoding_format_wav, ma_format_f32, channels, rate);
  ma_encoder writer{};
  code = ocf::open_encoder(destination, &output_cfg, &writer);
  if (code != MA_SUCCESS) return code;
  struct EncoderGuard {
    ma_encoder& value;
    ~EncoderGuard() { ma_encoder_uninit(&value); }
  } output{writer};
  std::array<float, 4096> data{};
  for (ma_uint64 remaining = end - first; remaining != 0;) {
    const auto target = std::min<ma_uint64>(remaining, data.size() / channels);
    ma_uint64 decoded = 0, written = 0;
    code = ma_decoder_read_pcm_frames(&decoder, data.data(), target, &decoded);
    if (code != MA_SUCCESS && code != MA_AT_END) return code;
    if (decoded != target) return MA_INVALID_FILE;
    code = ma_encoder_write_pcm_frames(&writer, data.data(), decoded, &written);
    if (code != MA_SUCCESS) return code;
    if (written != decoded) return MA_IO_ERROR;
    remaining -= written;
  }
  return MA_SUCCESS;
}

int ocf_extract_clip(const char* source, const char* destination,
                     double from, double to) {
  return extract(source, destination, from, to, 0);
}

int ocf_extract_timeline_window(const char* source, const char* destination,
                                uint64_t from, uint64_t to, uint64_t length) {
  if (length == 0 || to > length || length > 86400ull * 48000)
    return MA_INVALID_ARGS;
  return extract(source, destination, from / 48000.0, to / 48000.0, length);
}
