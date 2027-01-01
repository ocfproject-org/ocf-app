// SPDX-License-Identifier: Apache-2.0
#include "engine.h"
#include "audio_file.hpp"

#include <array>
#include <algorithm>
#include <cmath>
#include <complex>
#include <string_view>
#include <FLAC/metadata.h>
#include <FLAC/stream_encoder.h>
#include <memory>
#include <cstdio>
#include <filesystem>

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

// A separate source-window path, never the resampling timeline renderer.
// 1 means input precision is not admitted: caller may choose float WAV.
static int extract_source_flac(const char* source, const char* destination,
                            double from, double to, bool wholeRecording) {
  const ma_uint64 max_bytes = (wholeRecording?4096ULL:512ULL) * 1024 * 1024;
  if (!source || !destination || !*source || !*destination ||
      !std::isfinite(from) || !std::isfinite(to) || from < 0 ||
      to <= from || to > 86400) return MA_INVALID_ARGS;
  const std::string_view name(source);
  unsigned bits = 0;
  ma_encoding_format encoding = ma_encoding_format_unknown;
  if (name.size() >= 5 && name.substr(name.size()-5) == ".flac") {
    FLAC__StreamMetadata info{};
    if (!FLAC__metadata_get_streaminfo(source, &info)) return MA_INVALID_FILE;
    bits = info.data.stream_info.bits_per_sample;
    encoding = ma_encoding_format_flac;
  } else if (name.size() >= 4 && name.substr(name.size()-4) == ".wav") {
    ma_decoder probe{};
    auto cfg = ma_decoder_config_init(ma_format_unknown, 0, 0);
    cfg.encodingFormat = ma_encoding_format_wav;
    const auto status = ocf::open_decoder(source, &cfg, &probe);
    if (status != MA_SUCCESS) return status;
    switch (probe.outputFormat) {
      case ma_format_u8: bits = 8; break;
      case ma_format_s16: bits = 16; break;
      case ma_format_s24: bits = 24; break;
      case ma_format_s32: bits = 32; break;
      default: break;
    }
    ma_decoder_uninit(&probe);
    encoding = ma_encoding_format_wav;
  }
  // Never convert a floating-point decoder to integer just to claim losslessness.
  if (bits < 8 || bits > 32) return 1;
  ma_decoder decoder{};
  auto cfg = ma_decoder_config_init(ma_format_s32, 0, 0);
  cfg.encodingFormat = encoding;
  auto result = ocf::open_decoder(source, &cfg, &decoder);
  if (result != MA_SUCCESS) return result;
  struct DecoderGuard { ma_decoder& value; ~DecoderGuard(){ma_decoder_uninit(&value);} } guard{decoder};
  const auto channels = decoder.outputChannels, rate = decoder.outputSampleRate;
  if ((channels != 1 && channels != 2) || rate == 0 || rate > 384000)
    return 1;
  ma_uint64 length = 0;
  result = ma_decoder_get_length_in_pcm_frames(&decoder,&length);
  if (result != MA_SUCCESS) return result;
  const auto first = wholeRecording ? ma_uint64{0} : static_cast<ma_uint64>(std::llround(from * rate)),
             end = wholeRecording ? length : static_cast<ma_uint64>(std::llround(to * rate));
  if (first >= end || end > length || end-first > max_bytes / (channels*sizeof(int32_t)))
    return MA_OUT_OF_RANGE;
  if (first && (result=ma_decoder_seek_to_pcm_frame(&decoder,first)) != MA_SUCCESS) return result;
  using Encoder = std::unique_ptr<FLAC__StreamEncoder, decltype(&FLAC__stream_encoder_delete)>;
  Encoder encoder(FLAC__stream_encoder_new(), FLAC__stream_encoder_delete);
  if (!encoder) return MA_OUT_OF_MEMORY;
  if (!FLAC__stream_encoder_set_channels(encoder.get(), channels) ||
      !FLAC__stream_encoder_set_bits_per_sample(encoder.get(), bits) ||
      !FLAC__stream_encoder_set_sample_rate(encoder.get(), rate) ||
      !FLAC__stream_encoder_set_compression_level(encoder.get(), 5) ||
      !FLAC__stream_encoder_set_verify(encoder.get(), true) ||
      !FLAC__stream_encoder_set_total_samples_estimate(encoder.get(),end-first))
    return 1;
  // Destination is an app-owned, exclusively allocated empty staging file.
#ifdef _WIN32
  auto wide=ocf::widen_path(destination);
  if (wide.empty()) return MA_INVALID_ARGS;
  auto* file=_wfopen(wide.c_str(), L"wb");
#else
  auto* file=std::fopen(destination, "wb");
#endif
  if (!file) return MA_IO_ERROR;
  // libFLAC owns and closes FILE after successful init.
  if (FLAC__stream_encoder_init_FILE(encoder.get(),file,nullptr,nullptr)
      != FLAC__STREAM_ENCODER_INIT_STATUS_OK) { std::fclose(file); return MA_IO_ERROR; }
  std::array<FLAC__int32,4096> samples{};
  const int64_t scale=int64_t{1} << (32-bits);
  for (ma_uint64 remaining=end-first;remaining;) {
    const auto want=std::min<ma_uint64>(remaining,samples.size()/channels);
    ma_uint64 got=0;
    result=ma_decoder_read_pcm_frames(&decoder,samples.data(),want,&got);
    if ((result!=MA_SUCCESS && result!=MA_AT_END)||got!=want) return MA_INVALID_FILE;
    for (ma_uint64 i=0;i<got*channels;i++) {
      // Refuse unexpectedly nonrepresentable decode instead of quantizing.
      if (samples[i] % scale != 0) return MA_INVALID_FILE;
      samples[i]=static_cast<FLAC__int32>(samples[i]/scale);
    }
    if (!FLAC__stream_encoder_process_interleaved(encoder.get(),samples.data(),
                  static_cast<uint32_t>(got))) return MA_IO_ERROR;
    remaining-=got;
  }
  return FLAC__stream_encoder_finish(encoder.get()) ? MA_SUCCESS : MA_IO_ERROR;
}

int ocf_extract_source_flac(const char* source, const char* destination,
                            double from, double to) {
  return extract_source_flac(source,destination,from,to,false);
}

// Verify finalized FLAC against the entire original waveform, not only the
// encoder input. Both decoders run native-rate integer PCM, with no resampler.
static int verify_recording_flac(const char* source,const char* destination) {
  ma_decoder a{}, b{};
  auto in=ma_decoder_config_init(ma_format_s32,0,0),
       out=ma_decoder_config_init(ma_format_s32,0,0);
  in.encodingFormat=ma_encoding_format_wav;
  out.encodingFormat=ma_encoding_format_flac;
  auto status=ocf::open_decoder(source,&in,&a);
  if(status!=MA_SUCCESS)return status;
  struct Guard {ma_decoder& value;~Guard(){ma_decoder_uninit(&value);}} ga{a};
  status=ocf::open_decoder(destination,&out,&b);
  if(status!=MA_SUCCESS)return status;
  Guard gb{b};
  if(a.outputChannels!=b.outputChannels||a.outputSampleRate!=b.outputSampleRate||
     (a.outputChannels!=1&&a.outputChannels!=2))return MA_INVALID_FILE;
  ma_uint64 length=0,other=0;
  if(ma_decoder_get_length_in_pcm_frames(&a,&length)!=MA_SUCCESS||
     ma_decoder_get_length_in_pcm_frames(&b,&other)!=MA_SUCCESS||!length||length!=other)
    return MA_INVALID_FILE;
  std::array<int32_t,4096> input{},decoded{};
  for(ma_uint64 remaining=length;remaining;){
    const auto count=std::min<ma_uint64>(remaining,input.size()/a.outputChannels);
    ma_uint64 x=0,y=0;
    const auto sa=ma_decoder_read_pcm_frames(&a,input.data(),count,&x),
               sb=ma_decoder_read_pcm_frames(&b,decoded.data(),count,&y);
    if((sa!=MA_SUCCESS&&sa!=MA_AT_END)||(sb!=MA_SUCCESS&&sb!=MA_AT_END)||
       x!=count||y!=count||!std::equal(input.begin(),input.begin()+count*a.outputChannels,decoded.begin()))
      return MA_INVALID_FILE;
    remaining-=count;
  }
  return MA_SUCCESS;
}

// Full recording source uses the exact decoder frame length; no timing rounding
// or clip ceiling. App-owned WAV draft remains untouched on all outcomes.
int ocf_encode_recording_flac(const char* source,const char* destination) {
  if (!source || !destination || std::string_view(source).size()<4 ||
      std::string_view(source).substr(std::string_view(source).size()-4)!=".wav") return MA_INVALID_ARGS;
  // Keep enough space for a worst-case larger FLAC and final filesystem work.
  // The source stays intact even if a later write fails or storage changes.
  std::error_code ec;
  const auto sourceBytes=std::filesystem::file_size(std::filesystem::u8path(source),ec);
  if(ec)return MA_IO_ERROR;
  const auto space=std::filesystem::space(std::filesystem::u8path(destination).parent_path(),ec);
  if(!ec&&(space.available<sourceBytes||space.available-sourceBytes<1024*1024))return MA_OUT_OF_MEMORY;
  const auto status=extract_source_flac(source,destination,0,1,true);
  return status==MA_SUCCESS?verify_recording_flac(source,destination):status;
}

int ocf_extract_timeline_window(const char* source, const char* destination,
                                uint64_t from, uint64_t to, uint64_t length) {
  if (length == 0 || to > length || length > 86400ull * 48000)
    return MA_INVALID_ARGS;
  return extract(source, destination, from / 48000.0, to / 48000.0, length);
}


// SPDX-License-Identifier: Apache-2.0
// A display-only analysis of the source, with a bounded caller-owned buffer.
extern "C" OCF_API int ocf_clip_view(const char* path, double from, double to,
                                    uint32_t columns, uint32_t bands, float* output) {
  constexpr uint32_t rate = 48000, fft_size = 1024;
  if (!path || !*path || !output || !std::isfinite(from) || !std::isfinite(to) ||
      from < 0 || to <= from || to > 86400 || columns < 8 || columns > 384 ||
      (bands != 0 && (bands < 8 || bands > 96))) return MA_INVALID_ARGS;
  ma_decoder decoder{};
  auto config = ma_decoder_config_init(ma_format_f32, 2, rate);
  auto status = ocf::open_decoder(path, &config, &decoder);
  if (status != MA_SUCCESS) return status;
  struct Guard { ma_decoder& decoder; ~Guard() { ma_decoder_uninit(&decoder); } } guard{decoder};
  ma_uint64 length = 0;
  status = ma_decoder_get_length_in_pcm_frames(&decoder, &length);
  if (status != MA_SUCCESS) return status;
  const auto begin = static_cast<ma_uint64>(std::llround(from * rate));
  const auto end = std::min(length, static_cast<ma_uint64>(std::llround(to * rate)));
  if (begin >= end) return MA_OUT_OF_RANGE;
  status = ma_decoder_seek_to_pcm_frame(&decoder, begin);
  if (status != MA_SUCCESS) return status;
  std::array<float, 8192> samples{};
  if (!bands) {
    // Stream each frame once, keeping the peak separately for both channels.
    ma_uint64 pos = begin;
    for (uint32_t col = 0; col < columns; ++col) {
      const auto right = begin + (end - begin) * (col + 1) / columns;
      float peak[2]{};
      while (pos < right) {
        const auto count = std::min<ma_uint64>(samples.size() / 2, right - pos);
        ma_uint64 got = 0;
        status = ma_decoder_read_pcm_frames(&decoder, samples.data(), count, &got);
        if ((status != MA_SUCCESS && status != MA_AT_END) || got != count)
          return MA_INVALID_FILE;
        for (ma_uint64 frame = 0; frame < got; ++frame)
          for (int ch = 0; ch < 2; ++ch)
            peak[ch] = std::max(peak[ch], std::abs(samples[frame * 2 + ch]));
        pos += got;
      }
      output[col * 2] = std::min(1.0f, peak[0]);
      output[col * 2 + 1] = std::min(1.0f, peak[1]);
    }
    return MA_SUCCESS;
  }
  using Complex = std::complex<double>;
  constexpr double tau = 6.283185307179586;
  std::array<Complex, fft_size> fft{};
  std::array<double, fft_size> hann{};
  for (uint32_t n = 0; n < fft_size; ++n)
    hann[n] = 0.5 - 0.5 * std::cos(tau * n / (fft_size - 1));
  // An FFT at the center of each visible column. Combine channel powers
  // rather than adding samples, so opposite stereo phases never cancel.
  for (uint32_t col = 0; col < columns; ++col) {
    const auto center = begin + (end - begin) * (2 * col + 1) / (2 * columns);
    const auto first = center > fft_size / 2 ? center - fft_size / 2 : 0;
    if (ma_decoder_seek_to_pcm_frame(&decoder, first) != MA_SUCCESS) return MA_INVALID_FILE;
    ma_uint64 got = 0;
    status = ma_decoder_read_pcm_frames(&decoder, samples.data(), fft_size, &got);
    if (status != MA_SUCCESS && status != MA_AT_END) return status;
    std::array<double, fft_size / 2> power{};
    for (uint32_t ch = 0; ch < 2; ++ch) {
      for (uint32_t n = 0, rev = 0; n < fft_size; ++n) {
        fft[rev] = n < got ? samples[2 * n + ch] * hann[n] : 0.;
        for (uint32_t bit = fft_size / 2; bit > 0; bit >>= 1) {
          rev ^= bit;
          if (rev & bit) break;
        }
      }
      for (uint32_t len = 2; len <= fft_size; len *= 2) {
        const auto step = std::polar(1., -tau / len);
        for (uint32_t a = 0; a < fft_size; a += len) {
          Complex w = 1.;
          for (uint32_t k = 0; k < len / 2; ++k, w *= step) {
            const auto u = fft[a + k];
            const auto v = fft[a + k + len / 2] * w;
            fft[a + k] = u + v;
            fft[a + k + len / 2] = u - v;
          }
        }
      }
      for (uint32_t k = 0; k < power.size(); ++k)
        power[k] += std::norm(fft[k]);
    }
    for (uint32_t band = 0; band < bands; ++band) {
      constexpr uint32_t upper_bins = fft_size / 4; // 0–12 kHz.
      const auto lo = band * upper_bins / bands;
      const auto hi = (band + 1) * upper_bins / bands;
      const auto peak = *std::max_element(power.begin() + lo, power.begin() + hi);
      const auto db = 10. * std::log10(std::max(1e-12, peak * 8. / (fft_size * fft_size)));
      output[col * bands + band] = std::clamp(static_cast<float>((db + 85.) / 85.), 0.f, 1.f);
    }
  }
  return MA_SUCCESS;
}
