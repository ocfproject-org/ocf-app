// SPDX-License-Identifier: Apache-2.0
#pragma once
#include "pcm_queue.hpp"
#include "audio_file.hpp"
#include "third_party/miniaudio.h"

#if defined(OCF_FARFIELD)
#include <cmath>
#include <string_view>
#include "farfield.h"
#include "ocf_farfield_plans.hpp"
#endif

#include <array>
#include <atomic>
#include <chrono>
#include <memory>
#include <thread>
#include <vector>

namespace ocf {

// A decoder is used by exactly one producer after prebuffering and is never
// called from the device callback. The buffer capacity is constant regardless
// of input duration. The producer owns seek, decoding and resampling.
class PcmStream {
 public:
  static constexpr std::uint32_t capacity = 32768;
  static constexpr std::uint32_t batch = 1024;
  PcmStream(const PcmStream&) = delete;
  PcmStream& operator=(const PcmStream&) = delete;

  static std::unique_ptr<PcmStream> open(const char* path, bool repeat,
                                        std::uint32_t sample_rate,
                                        ma_result& result,
                                        std::uint32_t crossfade_frames = 0,
                                        std::uint64_t start_frame = 0) {
    if (!path || !*path || sample_rate == 0) {
      result = MA_INVALID_ARGS;
      return nullptr;
    }
    auto stream = std::unique_ptr<PcmStream>(new PcmStream);
    const auto config = ma_decoder_config_init(ma_format_f32, 2, sample_rate);
    result = open_decoder(path, &config, &stream->decoder_);
    if (result != MA_SUCCESS) return nullptr;
    stream->initialized_ = true;
    stream->repeat_ = repeat;
    if (start_frame) {
      result = repeat ? MA_INVALID_ARGS :
          ma_decoder_seek_to_pcm_frame(&stream->decoder_, start_frame);
      if (result != MA_SUCCESS) return nullptr;
    }
    if (repeat && crossfade_frames >= 2) {
      ma_uint64 length = 0;
      result = ma_decoder_get_length_in_pcm_frames(&stream->decoder_, &length);
      if (result != MA_SUCCESS || length < 5) {
        if (result == MA_SUCCESS) result = MA_INVALID_FILE;
        return nullptr;
      }
      stream->crossfade_ = static_cast<std::uint32_t>(
          std::min<std::uint64_t>(crossfade_frames, (length - 1) / 2));
      stream->length_ = length;
      stream->head_.resize(stream->crossfade_);
    }
    return start(std::move(stream), result);
  }

#if defined(OCF_FARFIELD)
  static std::unique_ptr<PcmStream> open_farfield(std::string_view id, bool repeat,
                                                 std::uint32_t sample_rate,
                                                 ma_result& result) {
    const auto plan = farfield_plan(id);
    result = MA_INVALID_ARGS;
    if (!plan.data) return nullptr;
    auto stream = std::unique_ptr<PcmStream>(new PcmStream);
    stream->bed_.reset(ff_open_bed(plan.data, plan.size, 0));
    auto* bed = stream->bed_.get();
    result = MA_INVALID_FILE;
    // A single Quick Play pass lasts 20 minutes. Shorter timers, fades and
    // wall deadlines still belong to the mixer, downstream of the queue.
    if (!bed || ff_rate(bed) != sample_rate ||
        (!repeat && !ff_set_hold(bed, 1200ull * sample_rate))) return nullptr;
    return start(std::move(stream), result);
  }
#endif

 private:
  static std::unique_ptr<PcmStream> start(std::unique_ptr<PcmStream> stream,
                                          ma_result& result) {
    // Validate first decoded frames, including the short-track case.
    while (stream->queue_.readable() < 8 * batch && !stream->finished()) {
      stream->write_once();
    }
    if (stream->queue_.readable() == 0 || stream->failure() != MA_SUCCESS) {
      result = stream->failure();
      if (result == MA_SUCCESS) result = MA_INVALID_FILE;
      return nullptr;
    }
    try {
      stream->worker_ = std::thread([p = stream.get()] { p->produce(); });
    } catch (...) {
      result = MA_OUT_OF_MEMORY;
      return nullptr;
    }
    result = MA_SUCCESS;
    return stream;
  }

 public:
  ~PcmStream() {
    stopping_.store(true, std::memory_order_release);
    if (worker_.joinable()) worker_.join();
    if (initialized_) ma_decoder_uninit(&decoder_);
  }

  // Callback-side only: no allocation, waiting, file handles or decoder use.
  std::uint32_t read(Stereo* output, std::uint32_t frames) noexcept {
    const auto n = queue_.pop(output, frames);
    if (n != frames) {
      std::fill(output + n, output + frames, Stereo{});
      if (!finished()) underruns_.fetch_add(1, std::memory_order_relaxed);
    }
    return n;
  }

  bool drained() const noexcept { return finished() && queue_.readable() == 0; }
  ma_result failure() const noexcept {
    return error_.load(std::memory_order_acquire);
  }
  std::uint32_t underruns() const noexcept {
    return underruns_.load(std::memory_order_relaxed);
  }

 private:
  PcmStream() = default;

  bool finished() const noexcept {
    return done_.load(std::memory_order_acquire);
  }

  void finish(ma_result code) noexcept {
    error_.store(code, std::memory_order_relaxed);
    done_.store(true, std::memory_order_release);
  }

  void write_once() noexcept {
    auto want = std::min(batch, queue_.write_space());
    if (!want) return;
#if defined(OCF_FARFIELD)
    if (bed_) {
      const auto n = ff_read_f32(bed_.get(), raw_.data(), want);
      for (std::size_t i = 0; i < n; ++i) {
        const float l = raw_[2*i], r = raw_[2*i+1];
        if (!std::isfinite(l) || !std::isfinite(r)) return finish(MA_INVALID_FILE);
        // Link both ears, including the peak guard, before OCF lane gains.
        const float peak = std::max(std::abs(l), std::abs(r));
        const float gain = peak > 2.5f ? 0.5f / peak : 0.2f;
        pcm_[i] = {l * gain, r * gain};
      }
      queue_.push(pcm_.data(), static_cast<std::uint32_t>(n));
      if (n < want) finish(MA_SUCCESS);
      return;
    }
#endif
    const auto cross_start = length_ - crossfade_;
    if (crossfade_) {
      const auto boundary = position_ < cross_start ? cross_start : length_;
      want = static_cast<std::uint32_t>(std::min<std::uint64_t>(want, boundary - position_));
      if (want == 0) return finish(MA_INVALID_FILE);
    }
    ma_uint64 frames = 0;
    const auto result = ma_decoder_read_pcm_frames(&decoder_, raw_.data(), want, &frames);
    if (result != MA_SUCCESS && result != MA_AT_END) {
      finish(result);
      return;
    }
    if (crossfade_ && frames != want) return finish(MA_INVALID_FILE);
    for (ma_uint64 i = 0; i < frames; ++i) {
      auto v = Stereo{raw_[2*i], raw_[2*i+1]};
      const auto frame = position_ + i;
      if (crossfade_ && frame < crossfade_) {
        head_[frame] = v;
      } else if (crossfade_ && frame >= cross_start) {
        const auto x = frame - cross_start;
        const auto w = static_cast<float>(x) / static_cast<float>(crossfade_ - 1);
        const auto first = head_[x];
        v = {v.left * (1 - w) + first.left * w,
             v.right * (1 - w) + first.right * w};
      }
      pcm_[i] = v;
    }
    queue_.push(pcm_.data(), static_cast<std::uint32_t>(frames));
    if (crossfade_) {
      position_ += frames;
      if (position_ == length_) {
        const auto seek = ma_decoder_seek_to_pcm_frame(&decoder_, crossfade_);
        if (seek != MA_SUCCESS) return finish(seek);
        position_ = crossfade_;
      }
      return;
    }
    decoded_ += frames;
    if (result == MA_AT_END || frames == 0) {
      if (decoded_ == 0) return finish(MA_INVALID_FILE);
      if (!repeat_) return finish(MA_SUCCESS);
      const auto seek = ma_decoder_seek_to_pcm_frame(&decoder_, 0);
      if (seek != MA_SUCCESS) return finish(seek);
      decoded_ = 0;
    }
  }

  void produce() noexcept {
    while (!stopping_.load(std::memory_order_acquire) && !finished()) {
      if (queue_.write_space() < batch) {
        std::this_thread::sleep_for(std::chrono::milliseconds(3));
      } else {
        write_once();
      }
    }
  }

#if defined(OCF_FARFIELD)
  // Access transfers to the producer after prebuffering. The destructor
  // joins it before this member releases the stream.
  std::unique_ptr<ff_stream, decltype(&ff_close)> bed_{nullptr, &ff_close};
#endif
  ma_decoder decoder_{};
  PcmQueue<capacity> queue_;
  std::array<float, 2 * batch> raw_{};
  std::array<Stereo, batch> pcm_{};
  std::thread worker_;
  std::atomic<bool> stopping_{false}, done_{false};
  std::atomic<ma_result> error_{MA_SUCCESS};
  std::atomic<std::uint32_t> underruns_{0};
  std::vector<Stereo> head_;
  std::uint32_t crossfade_ = 0;
  std::uint64_t decoded_ = 0, position_ = 0, length_ = 0;
  bool repeat_ = false, initialized_ = false;
};
}  // namespace ocf
