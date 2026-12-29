// SPDX-License-Identifier: Apache-2.0
#pragma once
#include "mixer.hpp"

#include <array>
#include <atomic>
#include <cstdint>

namespace ocf {

// Worker thread is the only producer. The mixer is the only consumer.
// Unsigned monotonic counters permit wrap without a special reset path.
template <std::uint32_t Capacity, typename Frame = Stereo>
class PcmQueue {
 public:
  static_assert(Capacity > 0 && (Capacity & (Capacity - 1)) == 0);
  static_assert(Capacity < (std::uint32_t{1} << 31));
  static_assert(std::atomic<std::uint32_t>::is_always_lock_free);

  [[nodiscard]] std::uint32_t write_space() const noexcept {
    const auto end = end_.load(std::memory_order_relaxed);
    const auto begin = begin_.load(std::memory_order_acquire);
    return Capacity - (end - begin);
  }

  [[nodiscard]] std::uint32_t readable() const noexcept {
    const auto begin = begin_.load(std::memory_order_relaxed);
    const auto end = end_.load(std::memory_order_acquire);
    return end - begin;
  }

  std::uint32_t push(const Frame* source, std::uint32_t count) noexcept {
    const auto end = end_.load(std::memory_order_relaxed);
    count = std::min(count, write_space());
    for (std::uint32_t i = 0; i < count; ++i) {
      data_[(end + i) & (Capacity - 1)] = source[i];
    }
    end_.store(end + count, std::memory_order_release);
    return count;
  }

  std::uint32_t pop(Frame* target, std::uint32_t count) noexcept {
    const auto begin = begin_.load(std::memory_order_relaxed);
    count = std::min(count, readable());
    for (std::uint32_t i = 0; i < count; ++i) {
      target[i] = data_[(begin + i) & (Capacity - 1)];
    }
    begin_.store(begin + count, std::memory_order_release);
    return count;
  }

 private:
  alignas(64) std::atomic<std::uint32_t> begin_{0};
  alignas(64) std::atomic<std::uint32_t> end_{0};
  std::array<Frame, Capacity> data_{};
};
}  // namespace ocf
