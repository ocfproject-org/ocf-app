// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "audio_file.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <memory>
#include <string_view>

#if defined(OCF_FARFIELD)
#include "farfield.h"
#include "ocf_farfield_plans.hpp"
#endif

namespace ocf {

// Keep source selection, ownership and the stereo peak guard identical in
// the stream producer, the timeline producer and offline rendering. As with
// ma_decoder, a single worker owns the decoder after prebuffering.
class PcmDecoder {
 public:
  static constexpr std::uint64_t single_pass = 1200ull * 48000;
  static constexpr std::string_view prefix = "ocf-farfield:";

  PcmDecoder() = default;
  PcmDecoder(const PcmDecoder&) = delete;
  PcmDecoder& operator=(const PcmDecoder&) = delete;
  ~PcmDecoder() { if (initialized_) ma_decoder_uninit(&file_); }

  static bool is_preset(std::string_view path) noexcept {
    return path.substr(0, prefix.size()) == prefix;
  }

  ma_result open(const char* path, const ma_decoder_config& config,
                 [[maybe_unused]] std::uint64_t hold = single_pass) {
    if (!path || !*path) return MA_INVALID_ARGS;
    if (is_preset(path)) {
#if defined(OCF_FARFIELD)
      if (config.channels != 2 || config.format != ma_format_f32) return MA_FORMAT_NOT_SUPPORTED;
      const auto source = std::string_view(path).substr(prefix.size());
      const auto query = source.find('?');
      if (query != std::string_view::npos) {
        constexpr std::string_view key = "?frames=";
        if (source.substr(query, key.size()) != key) return MA_INVALID_ARGS;
        hold = 0;
        for (const char c : source.substr(query + key.size())) {
          if (c < '0' || c > '9') return MA_INVALID_ARGS;
          hold = 10 * hold + (c - '0');
          if (hold > 86400ull * 48000) return MA_OUT_OF_RANGE;
        }
        if (!hold) return MA_INVALID_ARGS;
      }
      return open_farfield(source.substr(0, query), config.sampleRate, hold);
#else
      // Never treat a virtual source as a relative file in a file-only build.
      return MA_FORMAT_NOT_SUPPORTED;
#endif
    }
    const auto result = open_decoder(path, &config, &file_);
    initialized_ = result == MA_SUCCESS;
    return result;
  }

#if defined(OCF_FARFIELD)
  ma_result open_farfield(std::string_view id, ma_uint32 rate, std::uint64_t hold) {
    plan_ = farfield_plan(id);
    if (!plan_.data || !std::isfinite(plan_.gain) || plan_.gain <= 0.f) return MA_INVALID_ARGS;
    hold_ = hold;
    bed_.reset(ff_open_bed(plan_.data, plan_.size, 0));
    if (!bed_ || ff_rate(bed_.get()) != rate ||
        (hold_ && !ff_set_hold(bed_.get(), hold_))) return MA_INVALID_FILE;
    return MA_SUCCESS;
  }
#endif

  bool generated() const noexcept {
#if defined(OCF_FARFIELD)
    return bed_ != nullptr;
#else
    return false;
#endif
  }

  ma_result length(ma_uint64* frames) {
#if defined(OCF_FARFIELD)
    if (bed_) {
      *frames = hold_;  // Zero denotes an indefinite bed.
      return MA_SUCCESS;
    }
#endif
    return ma_decoder_get_length_in_pcm_frames(&file_, frames);
  }

  ma_result input_format(ma_uint32* channels, ma_uint32* rate) {
#if defined(OCF_FARFIELD)
    if (bed_) {
      if (channels) *channels = 2;
      *rate = ff_rate(bed_.get());
      return MA_SUCCESS;
    }
#endif
    return ma_data_source_get_data_format(file_.pBackend, nullptr, channels, rate, nullptr, 0);
  }

  ma_result seek(std::uint64_t offset) {
#if defined(OCF_FARFIELD)
    if (bed_) {
      if (hold_ && offset >= hold_) return MA_OUT_OF_RANGE;
      // FFBD has no seek operation. Replay short prefixes exactly. For a
      // deeper jump restart the steady bed with its normal attack and the
      // correct remaining hold. Never synthesize minutes of discarded audio
      // on a seek or while preparing the next block of a running session.
      const auto replay = offset <= 48000 ? offset : 0;
      if (ff_position(bed_.get())) {
        bed_.reset(ff_open_bed(plan_.data, plan_.size, 0));
        if (!bed_) return MA_INVALID_FILE;
      }
      if (hold_ && !ff_set_hold(bed_.get(), hold_ - offset + replay))
        return MA_INVALID_FILE;
      std::array<float, 1024> discard{};
      for (auto left = replay; left;) {
        const auto n = std::min<std::uint64_t>(left, discard.size() / 2);
        if (ff_read_f32(bed_.get(), discard.data(), n) != n) return MA_INVALID_FILE;
        left -= n;
      }
      return MA_SUCCESS;
    }
#endif
    return ma_decoder_seek_to_pcm_frame(&file_, offset);
  }

  ma_result read(void* output, ma_uint64 count, ma_uint64* frames) noexcept {
#if defined(OCF_FARFIELD)
    if (bed_) {
      auto* raw = static_cast<float*>(output);
      *frames = ff_read_f32(bed_.get(), raw, static_cast<std::size_t>(count));
      for (ma_uint64 i = 0; i < *frames; ++i) {
        const float l = raw[2*i], r = raw[2*i+1];
        if (!std::isfinite(l) || !std::isfinite(r)) return MA_INVALID_FILE;
        // Apply the preset's fixed calibration, with a linked stereo peak
        // guard before OCF lane gains. Never normalize individual buffers.
        const float peak = std::max(std::abs(l), std::abs(r));
        const float gain = peak * plan_.gain > 0.5f ? 0.5f / peak : plan_.gain;
        raw[2*i] = l * gain;
        raw[2*i+1] = r * gain;
      }
      return *frames < count ? MA_AT_END : MA_SUCCESS;
    }
#endif
    return ma_decoder_read_pcm_frames(&file_, output, count, frames);
  }

 private:
#if defined(OCF_FARFIELD)
  FarfieldPlan plan_{};
  std::uint64_t hold_ = 0;
  std::unique_ptr<ff_stream, decltype(&ff_close)> bed_{nullptr, &ff_close};
#endif
  ma_decoder file_{};
  bool initialized_ = false;
};

}  // namespace ocf
