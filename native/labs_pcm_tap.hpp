// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "pcm_queue.hpp"

#include <algorithm>
#include <array>
#include <atomic>
#include <cstdint>
#include <cstring>

namespace ocf {

// The audio callback publishes a bounded copy. The visual worker alone
// starts/stops and drains the feed. Rendering can be late without delaying audio.
class LabsPcmTap {
 public:
  void enable(bool value) noexcept {
    if (value == enabled_.load(std::memory_order_relaxed)) {
      return;
    }
    // With the consumer serialized, drop anything from a previous viewing.
    if (value) discard();
    enabled_.store(value, std::memory_order_release);
    if (!value) discard();
  }

  void publish(const Stereo* frames, std::uint32_t count) noexcept {
    if (enabled_.load(std::memory_order_relaxed)) queue_.push(frames, count);
  }

  std::uint32_t read(float* interleaved, std::uint32_t count) noexcept {
    if (!interleaved || !enabled_.load(std::memory_order_relaxed)) return 0;
    std::array<Stereo, 512> frames{};
    static_assert(sizeof(Stereo) == sizeof(float) * 2);
    // Drop older samples after a slow graphics frame rather than replaying
    // seconds behind the audio. Never write outside the caller's frame count.
    count = std::min<std::uint32_t>(count, frames.size());
    auto pending = queue_.readable();
    while (pending > count) {
      const auto consumed = queue_.pop(frames.data(), std::min<std::uint32_t>(
          pending - count, frames.size()));
      pending -= consumed;
    }
    const auto consumed = queue_.pop(frames.data(), count);
    std::memcpy(interleaved, frames.data(), consumed * sizeof(Stereo));
    return consumed;
  }

 private:
  void discard() noexcept {
    std::array<Stereo, 128> scratch{};
    auto pending = queue_.readable();
    while (pending != 0) {
      pending -= queue_.pop(scratch.data(),
          std::min<std::uint32_t>(pending, scratch.size()));
    }
  }

  static_assert(std::atomic<bool>::is_always_lock_free);
  std::atomic<bool> enabled_{false};
  PcmQueue<4096> queue_;
};
}  // namespace ocf
