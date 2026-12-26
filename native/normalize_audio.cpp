// SPDX-License-Identifier: Apache-2.0
// Decode selected compressed audio to bounded native-rate interleaved float WAV.
// The caller supplies a new app-owned destination and removes it on failure.
#include "engine.h"
#include "audio_file.hpp"
#include <array>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstring>
#include <limits>
#include <filesystem>
#include <memory>
#include <string>
#include <string_view>
#include <vector>

namespace {
int64_t available_bytes(const char* destination) {
  if(!destination||!*destination)return -1;
  std::error_code error;
  auto parent=std::filesystem::u8path(destination).parent_path();
  if(parent.empty())parent=std::filesystem::path(".");
  const auto space=std::filesystem::space(parent,error);
  if(error || space.available>static_cast<uintmax_t>(INT64_MAX))return -1;
  return static_cast<int64_t>(space.available);
}
bool can_fit(const char* destination,uint64_t bytes) {
  const auto available=available_bytes(destination);
  return available<0 || static_cast<uint64_t>(available)>=bytes;
}
class DecodeControl {
 public:
  explicit DecodeControl(const char* path) : path_(path && *path ? std::filesystem::u8path(path) : std::filesystem::path{}) {}
  bool cancelled() {
    if (path_.empty()) return false;
    auto now = std::chrono::steady_clock::now();
    if (now < next_) return cancelled_;
    next_ = now + std::chrono::milliseconds(100);
    std::error_code error;
    cancelled_ = cancelled_ || std::filesystem::exists(path_, error) || bool(error);
    return cancelled_;
  }
 private:
  std::filesystem::path path_;
  std::chrono::steady_clock::time_point next_{};
  bool cancelled_ = false;
};
class Writer {
 public:
  ~Writer() { if (ready_) ma_encoder_uninit(&encoder_); }
  bool open(const char* path, unsigned channels, unsigned rate) {
    if (ready_ || channels < 1 || channels > 2 || rate < 8000 || rate > 384000) return false;
    auto config = ma_encoder_config_init(ma_encoding_format_wav, ma_format_f32, channels, rate);
    path_=path;
    const auto result=ocf::open_encoder(path, &config, &encoder_);
    ready_ = result == MA_SUCCESS;
    if(!ready_)error_=result==MA_NO_SPACE||!can_fit(path,65536)?MA_NO_SPACE:MA_IO_ERROR;
    channels_ = channels;
    return ready_;
  }
  bool append(const float* samples, ma_uint64 frames) {
    // Leave room for RIFF headers and do not permit integer wrap or a silently
    // truncated file. Float PCM preserves channels and up to 24-bit precision.
    constexpr ma_uint64 max_data = 0xffffffffULL - 65536;
    if (!ready_ || frames > (max_data / (4 * channels_)) - frames_) return false;
    for (ma_uint64 i=0; i<frames*channels_; ++i)
      if (!std::isfinite(samples[i])) return false;
    // Platform codecs often deliver 1024-frame AAC packets. Accumulate
    // bounded PCM batches rather than issuing a separate encoder write per
    // compressed packet. A successful finish explicitly flushes the tail.
    const auto count=frames*channels_;
    for(ma_uint64 i=0;i<count;) {
      const auto n=std::min<ma_uint64>(count-i, pending_.size()-pending_count_);
      std::memcpy(pending_.data()+pending_count_,samples+i,n*sizeof(float));
      pending_count_+=n;i+=n;
      if(pending_count_==pending_.size() && !flush())return false;
    }
    frames_ += frames;
    return true;
  }
  ma_uint64 frames() const { return frames_; }
  bool finish() {return ready_&&flush();}
  ma_result error() const {return error_;}
 private:
  bool flush() {
    if(!pending_count_)return true;
    ma_uint64 written=0;
    const auto frames=pending_count_/channels_;
    const auto result=ma_encoder_write_pcm_frames(&encoder_,pending_.data(),frames,&written);
    if(result!=MA_SUCCESS||written!=frames){error_=result==MA_NO_SPACE||!can_fit(path_.c_str(),65536)?MA_NO_SPACE:MA_IO_ERROR;return false;}
    pending_count_=0;return true;
  }
  std::string path_;
  ma_result error_=MA_IO_ERROR;
  std::array<float,65536> pending_{};
  std::size_t pending_count_=0;

  ma_encoder encoder_{};
  ma_uint64 frames_ = 0;
  unsigned channels_ = 0;
  bool ready_ = false;
};
}  // namespace

#if defined(__APPLE__)
#include <AudioToolbox/AudioToolbox.h>
#include <CoreFoundation/CoreFoundation.h>
namespace {
int decode(const char* source, const char* destination, bool ogg, DecodeControl& control) {
  if (ogg) return MA_FORMAT_NOT_SUPPORTED;
  auto url = CFURLCreateFromFileSystemRepresentation(nullptr,
      reinterpret_cast<const UInt8*>(source), std::strlen(source), false);
  if (!url) return MA_INVALID_ARGS;
  ExtAudioFileRef file = nullptr;
  auto status = ExtAudioFileOpenURL(url, &file);
  CFRelease(url);
  if (status || !file) return MA_FORMAT_NOT_SUPPORTED;
  struct Guard { ExtAudioFileRef file; ~Guard(){ExtAudioFileDispose(file);} } guard{file};
  AudioStreamBasicDescription input{};
  UInt32 size = sizeof input;
  if (ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileDataFormat, &size, &input))
    return MA_INVALID_FILE;
  switch (input.mFormatID) {
    case kAudioFormatMPEG4AAC:
    case kAudioFormatMPEG4AAC_HE:
    case kAudioFormatMPEG4AAC_HE_V2:
    case kAudioFormatMPEG4AAC_LD:
    case kAudioFormatMPEG4AAC_ELD:
    case kAudioFormatAppleLossless: break;
    default: return MA_FORMAT_NOT_SUPPORTED;
  }
  if (input.mChannelsPerFrame < 1 || input.mChannelsPerFrame > 2 ||
      !std::isfinite(input.mSampleRate) || input.mSampleRate < 8000 ||
      input.mSampleRate > 384000 || std::floor(input.mSampleRate) != input.mSampleRate)
    return MA_FORMAT_NOT_SUPPORTED;
  AudioStreamBasicDescription output{};
  output.mSampleRate = input.mSampleRate;
  output.mFormatID = kAudioFormatLinearPCM;
  output.mFormatFlags = kAudioFormatFlagsNativeFloatPacked;
  output.mBytesPerPacket = output.mBytesPerFrame = sizeof(float)*input.mChannelsPerFrame;
  output.mFramesPerPacket = 1;
  output.mChannelsPerFrame = input.mChannelsPerFrame;
  output.mBitsPerChannel = 32;
  if (ExtAudioFileSetProperty(file, kExtAudioFileProperty_ClientDataFormat, sizeof output, &output))
    return MA_FORMAT_NOT_SUPPORTED;
  SInt64 expected = 0;
  size = sizeof expected;
  if (ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileLengthFrames, &size, &expected) ||
      expected <= 0) return MA_INVALID_FILE;
  if(static_cast<uint64_t>(expected)>(0xffffffffULL-65536)/(4*output.mChannelsPerFrame))return MA_OUT_OF_RANGE;
  if(!can_fit(destination,static_cast<uint64_t>(expected)*output.mChannelsPerFrame*4+65536))return MA_NO_SPACE;
  Writer writer;
  if (!writer.open(destination, output.mChannelsPerFrame, static_cast<unsigned>(output.mSampleRate)))
    return writer.error();
  std::array<float, 8192> data{};
  while (true) {
    if (control.cancelled()) return MA_CANCELLED;
    UInt32 frames = static_cast<UInt32>(data.size()/output.mChannelsPerFrame);
    AudioBufferList buffer{1, {{output.mChannelsPerFrame,
        frames*output.mBytesPerFrame, data.data()}}};
    if (ExtAudioFileRead(file, &frames, &buffer)) return MA_INVALID_FILE;
    if (!frames) break;
    if (frames > data.size()/output.mChannelsPerFrame ||
        !writer.append(data.data(), frames)) return writer.error();
  }
  if(writer.frames()!=static_cast<ma_uint64>(expected))return MA_INVALID_FILE;
  return writer.finish()?MA_SUCCESS:writer.error();
}
} // namespace
#elif defined(__ANDROID__)
#include <media/NdkMediaCodec.h>
#include <media/NdkMediaExtractor.h>
#include <media/NdkMediaFormat.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
namespace {
int decode(const char* source, const char* destination, bool ogg, DecodeControl& control) {
  using Clock = std::chrono::steady_clock;
  const int fd = open(source, O_RDONLY | O_CLOEXEC);
  if (fd < 0) return MA_INVALID_FILE;
  struct Fd { int fd; ~Fd(){close(fd);} } fdGuard{fd};
  struct stat st{};
  if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0) return MA_INVALID_FILE;
  std::unique_ptr<AMediaExtractor, decltype(&AMediaExtractor_delete)>
      demux(AMediaExtractor_new(), &AMediaExtractor_delete);
  if (!demux || AMediaExtractor_setDataSourceFd(demux.get(), fd, 0, st.st_size) != AMEDIA_OK)
    return MA_INVALID_FILE;
  using Format = std::unique_ptr<AMediaFormat, decltype(&AMediaFormat_delete)>;
  Format format(nullptr, &AMediaFormat_delete);
  size_t track = 0;
  std::string_view codecType;
  for (size_t i=0; i<AMediaExtractor_getTrackCount(demux.get()); ++i) {
    Format candidate(AMediaExtractor_getTrackFormat(demux.get(), i), &AMediaFormat_delete);
    const char* mime = nullptr;
    if (!candidate || !AMediaFormat_getString(candidate.get(), "mime", &mime)) return MA_INVALID_FILE;
    if (!mime || std::string_view(mime).substr(0,6) != "audio/") continue;
    if (format) return MA_FORMAT_NOT_SUPPORTED;  // No guessing among audio tracks.
    format = std::move(candidate);
    track = i;
    codecType = mime;
  }
  if (!format || (ogg ? codecType != "audio/vorbis" && codecType != "audio/opus"
      : codecType != "audio/mp4a-latm" && codecType != "audio/alac"))
    return MA_FORMAT_NOT_SUPPORTED;
  int32_t channels = 0, rate = 0;
  if (!AMediaFormat_getInt32(format.get(), "channel-count", &channels) ||
      !AMediaFormat_getInt32(format.get(), "sample-rate", &rate) ||
      channels < 1 || channels > 2 || rate < 8000 || rate > 384000 ||
      AMediaExtractor_selectTrack(demux.get(), track) != AMEDIA_OK) return MA_FORMAT_NOT_SUPPORTED;
  // Do not force resampling or downmixing; handle the actual PCM encoding.
  std::unique_ptr<AMediaCodec, decltype(&AMediaCodec_delete)> codec(
      AMediaCodec_createDecoderByType(codecType.data()), &AMediaCodec_delete);
  if (!codec || AMediaCodec_configure(codec.get(), format.get(), nullptr, nullptr, 0) != AMEDIA_OK ||
      AMediaCodec_start(codec.get()) != AMEDIA_OK) return MA_FORMAT_NOT_SUPPORTED;
  struct Stop { AMediaCodec* codec; ~Stop(){AMediaCodec_stop(codec);} } stop{codec.get()};
  int64_t durationUs = 0;
  AMediaFormat_getInt64(format.get(), "durationUs", &durationUs);
  const double expectedFrames = durationUs > 0 ? static_cast<double>(durationUs)*rate/1e6 : 0;
  if (expectedFrames > (0xffffffffULL-65536)/(4*channels)) return MA_OUT_OF_RANGE;
  if(expectedFrames>0 && !can_fit(destination,static_cast<uint64_t>(std::ceil(expectedFrames))*4*channels+65536))return MA_NO_SPACE;
  Writer writer;
  bool formatReady = false, inputDone = false, firstPacket = true;
  // AAC MP4 edit lists can expose a legitimate negative first packet time
  // for codec priming. NDK input timestamps are unsigned. Shift the entire
  // input clock by one common offset and discard only PCM presented before
  // the original time zero, instead of rejecting common M4A recordings.
  int64_t timestampShiftUs = 0;
  ma_uint64 decodedAfterPriming = 0;
  const auto targetFrames = expectedFrames > 0
      ? static_cast<ma_uint64>(std::llround(expectedFrames)) : 0;
  int32_t encoding = 2;
  auto progress = Clock::now();
  const auto started = progress;
  while (Clock::now()-progress < std::chrono::seconds(20) &&
         Clock::now()-started < std::chrono::hours(2)) {
    if (control.cancelled()) return MA_CANCELLED;
    if (!inputDone) {
      const auto index = AMediaCodec_dequeueInputBuffer(codec.get(), 10000);
      if (index >= 0) {
        size_t capacity = 0;
        auto data = AMediaCodec_getInputBuffer(codec.get(), index, &capacity);
        if (!data) return MA_INVALID_FILE;
        const auto count = AMediaExtractor_readSampleData(demux.get(), data, capacity);
        if (count < 0) {
          if (AMediaCodec_queueInputBuffer(codec.get(), index, 0, 0, 0,
              AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM) != AMEDIA_OK) return MA_INVALID_FILE;
          inputDone = true;
        } else {
          const auto time = AMediaExtractor_getSampleTime(demux.get());
          if (firstPacket) {
            if (time < -1000000) return MA_INVALID_FILE;
            if (time < 0) timestampShiftUs = -time;
            firstPacket = false;
          }
          if (!count || static_cast<size_t>(count) > capacity ||
              time < -timestampShiftUs || time > 86400LL*1000000 ||
              (AMediaExtractor_getSampleFlags(demux.get()) & 2u) ||
              AMediaCodec_queueInputBuffer(codec.get(), index, 0, count,
                  static_cast<uint64_t>(time+timestampShiftUs), 0) != AMEDIA_OK)
            return MA_INVALID_FILE;
          AMediaExtractor_advance(demux.get());
        }
        progress = Clock::now();
      } else if (index != AMEDIACODEC_INFO_TRY_AGAIN_LATER) return MA_INVALID_FILE;
    }
    AMediaCodecBufferInfo info{};
    const auto index = AMediaCodec_dequeueOutputBuffer(codec.get(), &info, 10000);
    if (index == AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED) {
      Format actual(AMediaCodec_getOutputFormat(codec.get()), &AMediaFormat_delete);
      int32_t outputChannels = 0, outputRate = 0, outputEncoding = 2;
      if (!actual || !AMediaFormat_getInt32(actual.get(), "channel-count", &outputChannels) ||
          !AMediaFormat_getInt32(actual.get(), "sample-rate", &outputRate)) return MA_INVALID_FILE;
      AMediaFormat_getInt32(actual.get(), "pcm-encoding", &outputEncoding);
      if (outputChannels != channels || outputRate != rate ||
          (outputEncoding != 2 && outputEncoding != 4 && outputEncoding != 21))
        return MA_FORMAT_NOT_SUPPORTED;
      if (formatReady && encoding != outputEncoding) return MA_FORMAT_NOT_SUPPORTED;
      encoding = outputEncoding;
      if (!formatReady && !writer.open(destination, channels, rate)) return writer.error();
      formatReady = true;
      progress = Clock::now();
    } else if (index >= 0) {
      size_t capacity = 0;
      auto data = AMediaCodec_getOutputBuffer(codec.get(), index, &capacity);
      if (info.size < 0 || info.offset < 0 || static_cast<size_t>(info.offset) > capacity ||
          static_cast<size_t>(info.size) > capacity-static_cast<size_t>(info.offset))
        return MA_INVALID_FILE;
      if (info.size && !(info.flags & AMEDIACODEC_BUFFER_FLAG_CODEC_CONFIG)) {
        if (!data || !formatReady) return MA_INVALID_FILE;
        const auto width = encoding == 2 ? 2u : encoding == 4 ? 4u : 3u;
        const size_t bytes = static_cast<size_t>(info.size);
        if (bytes % (width*channels) || bytes > 16*1024*1024) return MA_INVALID_FILE;
        std::array<float,8192> buffer{};
        auto input = data + info.offset;
        const size_t availableFrames = bytes/(width*channels);
        size_t dropped = 0;
        if (info.presentationTimeUs < timestampShiftUs) {
          if (info.presentationTimeUs < -1000000) return MA_INVALID_FILE;
          dropped = std::min<ma_uint64>(availableFrames,
              static_cast<ma_uint64>(std::llround(
                static_cast<double>(timestampShiftUs-info.presentationTimeUs)*rate/1e6)));
        }
        input += dropped*width*channels;
        const size_t frames = availableFrames-dropped;
        decodedAfterPriming += frames;
        // Device extractors differ on whether duration includes preroll and
        // the final codec packet. Keep the actually decoded PCM clock, not an
        // inferred trim or padded tail, and reject a gross discrepancy.
        if (targetFrames && decodedAfterPriming > targetFrames+4096) return MA_INVALID_FILE;
        for (size_t samples = frames*channels; samples != 0;) {
          size_t n = std::min(samples, buffer.size());
          n -= n % channels;
          for (size_t j=0; j<n; ++j, input+=width) {
            if (encoding == 4) std::memcpy(&buffer[j], input, 4);
            else if (encoding == 2) {
              int16_t pcm; std::memcpy(&pcm, input, 2);
              buffer[j] = pcm/32768.0f;
            } else {
              int32_t pcm = input[0] | (input[1]<<8) | (input[2]<<16);
              if (pcm & 0x800000) pcm -= 0x1000000;
              buffer[j] = pcm/8388608.0f;
            }
          }
          if (!writer.append(buffer.data(), n/channels)) return writer.error();
          samples -= n;
        }
      }
      if (AMediaCodec_releaseOutputBuffer(codec.get(), index, false) != AMEDIA_OK) return MA_INVALID_FILE;
      if (info.flags & AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM)
        return inputDone && writer.frames() && (!expectedFrames || writer.frames()+4096 >= expectedFrames)
            ? (writer.finish()?MA_SUCCESS:writer.error()) : MA_INVALID_FILE;
      progress = Clock::now();
    } else if (index != AMEDIACODEC_INFO_TRY_AGAIN_LATER &&
               index != AMEDIACODEC_INFO_OUTPUT_BUFFERS_CHANGED) return MA_INVALID_FILE;
  }
  return MA_INVALID_FILE;  // No progress or absolute timeout; don't save partial output.
}
} // namespace
#elif defined(_WIN32)
#include <mfapi.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <wrl/client.h>
namespace {
using Microsoft::WRL::ComPtr;
int decode(const char* source, const char* destination, bool ogg, DecodeControl& control) {
  if (ogg) return MA_FORMAT_NOT_SUPPORTED;
  const auto wide = ocf::widen_path(source);
  if (wide.empty()) return MA_INVALID_ARGS;
  const HRESULT init = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  if (FAILED(init) && init != RPC_E_CHANGED_MODE) return MA_FORMAT_NOT_SUPPORTED;
  struct Com { HRESULT init; ~Com(){if(SUCCEEDED(init)) CoUninitialize();} } com{init};
  // Windows N editions may lack Media Foundation. Do not make the whole
  // audio DLL fail to load: resolve the optional OS services only on import.
  struct SystemModule {
    HMODULE handle;
    ~SystemModule(){if(handle) FreeLibrary(handle);}
  } platform{LoadLibraryExW(L"mfplat.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32)},
    readwrite{LoadLibraryExW(L"mfreadwrite.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32)};
  if (!platform.handle || !readwrite.handle) return MA_FORMAT_NOT_SUPPORTED;
  const auto startup = reinterpret_cast<decltype(&MFStartup)>(GetProcAddress(platform.handle,"MFStartup"));
  const auto shutdown = reinterpret_cast<decltype(&MFShutdown)>(GetProcAddress(platform.handle,"MFShutdown"));
  const auto createType = reinterpret_cast<decltype(&MFCreateMediaType)>(GetProcAddress(platform.handle,"MFCreateMediaType"));
  const auto createReader = reinterpret_cast<decltype(&MFCreateSourceReaderFromURL)>(GetProcAddress(readwrite.handle,"MFCreateSourceReaderFromURL"));
  if (!startup || !shutdown || !createType || !createReader ||
      FAILED(startup(MF_VERSION, MFSTARTUP_LITE))) return MA_FORMAT_NOT_SUPPORTED;
  struct MF { decltype(&MFShutdown) shutdown; ~MF(){shutdown();} } mf{shutdown};
  ComPtr<IMFSourceReader> reader;
  if (FAILED(createReader(wide.c_str(), nullptr, &reader)))
    return MA_FORMAT_NOT_SUPPORTED;
  constexpr DWORD stream = MF_SOURCE_READER_FIRST_AUDIO_STREAM;
  if (FAILED(reader->SetStreamSelection(MF_SOURCE_READER_ALL_STREAMS, FALSE)) ||
      FAILED(reader->SetStreamSelection(stream, TRUE))) return MA_INVALID_FILE;
  ComPtr<IMFMediaType> native;
  UINT32 channels = 0, rate = 0;
  GUID subtype{};
  if (FAILED(reader->GetNativeMediaType(stream, 0, &native)) ||
      FAILED(native->GetGUID(MF_MT_SUBTYPE, &subtype)) ||
      FAILED(native->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &channels)) ||
      FAILED(native->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &rate)) ||
      channels < 1 || channels > 2 || rate < 8000 || rate > 384000)
    return MA_FORMAT_NOT_SUPPORTED;
  // AAC is supplied by Media Foundation. ALAC FourCC media subtype may
  // be available with a compatible installed decoder; never install one.
  const GUID alac = {0x63616c61,0,0x0010,{0x80,0,0,0xaa,0,0x38,0x9b,0x71}};
  if (subtype != MFAudioFormat_AAC && subtype != alac) return MA_FORMAT_NOT_SUPPORTED;
  ComPtr<IMFMediaType> output;
  if (FAILED(createType(&output)) ||
      FAILED(output->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio)) ||
      FAILED(output->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_Float)) ||
      FAILED(reader->SetCurrentMediaType(stream, nullptr, output.Get()))) return MA_FORMAT_NOT_SUPPORTED;
  ComPtr<IMFMediaType> actual;
  UINT32 actualChannels = 0, actualRate = 0, bits = 0;
  if (FAILED(reader->GetCurrentMediaType(stream, &actual)) ||
      FAILED(actual->GetGUID(MF_MT_SUBTYPE, &subtype)) || subtype != MFAudioFormat_Float ||
      FAILED(actual->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &actualChannels)) ||
      FAILED(actual->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &actualRate)) ||
      FAILED(actual->GetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, &bits)) ||
      actualChannels != channels || actualRate != rate || bits != 32) return MA_FORMAT_NOT_SUPPORTED;
  Writer writer;
  if (!writer.open(destination, channels, rate)) return writer.error();
  unsigned empty = 0;
  while (empty < 1024) {
    if (control.cancelled()) return MA_CANCELLED;
    DWORD flags = 0;
    ComPtr<IMFSample> sample;
    if (FAILED(reader->ReadSample(stream, 0, nullptr, &flags, nullptr, &sample)) ||
        (flags & (MF_SOURCE_READERF_ERROR | MF_SOURCE_READERF_NATIVEMEDIATYPECHANGED |
            MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED))) return MA_INVALID_FILE;
    if (sample) {
      ComPtr<IMFMediaBuffer> buffer;
      if (FAILED(sample->ConvertToContiguousBuffer(&buffer))) return MA_INVALID_FILE;
      BYTE* data = nullptr;
      DWORD size = 0;
      if (FAILED(buffer->Lock(&data, nullptr, &size))) return MA_INVALID_FILE;
      const bool ok = size && size % (sizeof(float)*channels) == 0 &&
          writer.append(reinterpret_cast<const float*>(data), size/(sizeof(float)*channels));
      buffer->Unlock();
      if (!ok) return writer.error();
      empty = 0;
    } else ++empty;
    if (flags & MF_SOURCE_READERF_ENDOFSTREAM) return writer.frames() ? (writer.finish()?MA_SUCCESS:writer.error()) : MA_INVALID_FILE;
  }
  return MA_INVALID_FILE;
}
} // namespace
#else
namespace {
int decode(const char*, const char*, bool, DecodeControl&) { return MA_FORMAT_NOT_SUPPORTED; }
}
#endif

int ocf_normalize_selected_audio(const char* source, const char* destination, int ogg) {
  return ocf_normalize_selected_audio_v2(source,destination,ogg,nullptr);
}

int ocf_normalize_selected_audio_v2(const char* source, const char* destination, int ogg, const char* cancel_path) {
  if (!source || !*source || !destination || !*destination || std::strcmp(source,destination)==0)
    return MA_INVALID_ARGS;
  try { DecodeControl control(cancel_path);
    if (control.cancelled()) return MA_CANCELLED;
    return decode(source,destination,ogg != 0,control); }
  catch (...) { return MA_ERROR; }
}

int64_t ocf_audio_storage_available(const char* path) {
  try {return available_bytes(path);}catch(...){return -1;}
}
