// SPDX-License-Identifier: Apache-2.0
#pragma once
#include "pcm_queue.hpp"
#include "pcm_decoder.hpp"

#include <array>
#include <atomic>
#include <chrono>
#include <memory>
#include <optional>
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
                                        std::uint64_t start_frame = 0,
                                        std::optional<std::uint64_t> hold = std::nullopt) {
    if (!path || !*path || sample_rate == 0) {
      result = MA_INVALID_ARGS;
      return nullptr;
    }
    auto stream = std::unique_ptr<PcmStream>(new PcmStream);
    const auto config = ma_decoder_config_init(ma_format_f32, 2, sample_rate);
    result = stream->decoder_.open(path, config,
        hold.value_or(repeat ? 0 : PcmDecoder::single_pass));
    if (result != MA_SUCCESS) return nullptr;
    stream->repeat_ = repeat;
    if (start_frame) {
      result = repeat ? MA_INVALID_ARGS :
          stream->decoder_.seek(start_frame);
      if (result != MA_SUCCESS) return nullptr;
    }
    // Continuous synthesis has no file boundary to crossfade.
    if (repeat && crossfade_frames >= 2 && !stream->decoder_.generated()) {
      ma_uint64 length = 0;
      result = stream->decoder_.length(&length);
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
    auto stream = std::unique_ptr<PcmStream>(new PcmStream);
    result = stream->decoder_.open_farfield(id, sample_rate, repeat ? 0 : PcmDecoder::single_pass);
    if (result != MA_SUCCESS) return nullptr;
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
    const auto cross_start = length_ - crossfade_;
    if (crossfade_) {
      const auto boundary = position_ < cross_start ? cross_start : length_;
      want = static_cast<std::uint32_t>(std::min<std::uint64_t>(want, boundary - position_));
      if (want == 0) return finish(MA_INVALID_FILE);
    }
    ma_uint64 frames = 0;
    const auto result = decoder_.read(raw_.data(), want, &frames);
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
        const auto seek = decoder_.seek(crossfade_);
        if (seek != MA_SUCCESS) return finish(seek);
        position_ = crossfade_;
      }
      return;
    }
    decoded_ += frames;
    if (result == MA_AT_END || frames == 0) {
      if (decoded_ == 0) return finish(MA_INVALID_FILE);
      if (!repeat_) return finish(MA_SUCCESS);
      const auto seek = decoder_.seek(0);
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

  // Access transfers to the producer after prebuffering. The destructor
  // joins it before this member releases the stream.
  PcmDecoder decoder_;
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
  bool repeat_ = false;
};
}  // namespace ocf
