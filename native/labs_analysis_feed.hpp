// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "mixer.hpp"

#include <atomic>
#include <cstdint>
#include <cstring>
#include <type_traits>

namespace ocf {

// Experimental SPSC transport only. No engine/ProjectM wiring.
// One audio producer publishes a bounded copy; the sole consumer controls
// enable/disable and drains off the audio thread. A full queue drops newest,
// bumps the loss epoch and never blocks playback.
class LabsAnalysisFeed {
 public:
  static constexpr std::uint32_t max_frames = 1024;
  // The callback currently publishes 128-frame packets (2.67 ms at
  // 48 kHz). Reserve about 171 ms of backlogged packets while the worker
  // computes a four-second estimate or waits to be scheduled. The old 16
  // slots held only 42.7 ms and could lose the result during FFT processing.
  // The queue remains fixed-size and lock-free, with the same loss epoch
  // invalidation and no producer waits (about 512 KiB of sample storage).
  static constexpr std::uint32_t slots = 64;

  struct Stamp {
    std::uint64_t first_frame;
    std::uint32_t source_epoch;  // caller advances for seek/route/stream/resume
    std::uint32_t sample_rate;
    std::uint32_t count;
    std::uint32_t subscription;
    std::uint32_t loss_epoch;
  };
  struct Block {
    Stamp stamp;
    Stereo samples[max_frames];
  };

  void set_enabled(bool enabled) noexcept {
    // Control and consumption are serialized on one worker. A racing audio
    // callback can finish its old packet, which the consumer will reject.
    auto previous = subscription_.load(std::memory_order_relaxed);
    while ((previous & 1u) != static_cast<std::uint32_t>(enabled) &&
           !subscription_.compare_exchange_weak(previous, previous + 1,
               std::memory_order_release, std::memory_order_relaxed)) {}
  }

  // Seek, pause/resume, or route reset can invalidate an already issued
  // frame before a replacement packet arrives. May run on a lifecycle
  // notifier or on the producer after an underrun; one lock-free RMW.
  void invalidate() noexcept {
    subscription_.fetch_add(2, std::memory_order_release);
  }

  [[nodiscard]] bool active() const noexcept {
    return (subscription_.load(std::memory_order_relaxed) & 1u) != 0;
  }

  [[nodiscard]] std::uint32_t publication_token() const noexcept {
    return subscription_.load(std::memory_order_acquire);
  }

  // False means no packet queued, never that playback should try again.
  bool publish(const Stereo* source, std::uint32_t count,
               std::uint32_t rate, std::uint64_t first_frame,
               std::uint32_t source_epoch) noexcept {
    return publish_current(source, count, rate, first_frame, source_epoch,
                           publication_token());
  }

  bool publish_current(const Stereo* source, std::uint32_t count,
                       std::uint32_t rate, std::uint64_t first_frame,
                       std::uint32_t source_epoch,
                       std::uint32_t subscription) noexcept {
    if ((subscription & 1u) == 0 || count == 0 ||
        subscription != publication_token()) return false;
    const auto end = end_.load(std::memory_order_relaxed);
    if (!source || count > max_frames || rate == 0 ||
        end - begin_.load(std::memory_order_acquire) >= slots) {
      loss_epoch_.fetch_add(1, std::memory_order_release);
      return false;
    }
    auto& target = ring_[end & (slots - 1)];
    target.stamp = {first_frame, source_epoch, rate, count, subscription,
                    loss_epoch_.load(std::memory_order_relaxed)};
    std::memcpy(target.samples, source, count * sizeof(Stereo));
    end_.store(end + 1, std::memory_order_release);
    return true;
  }

  // One bounded drain attempt per invocation. Obsolete subscription/loss
  // packets never reach the worker. The worker rechecks current() immediately
  // before emitting a derived candidate, since loss can race analysis.
  bool pop(Block& output) noexcept {
    for (std::uint32_t attempt = 0; attempt < slots; ++attempt) {
      const auto begin = begin_.load(std::memory_order_relaxed);
      if (begin == end_.load(std::memory_order_acquire)) return false;
      const auto& block = ring_[begin & (slots - 1)];
      const auto stamp = block.stamp;
      if (current(stamp)) {
        output.stamp = stamp;
        std::memcpy(output.samples, block.samples, stamp.count * sizeof(Stereo));
        begin_.store(begin + 1, std::memory_order_release);
        if (current(stamp)) return true;
      } else {
        begin_.store(begin + 1, std::memory_order_release);
      }
    }
    return false;
  }

  [[nodiscard]] bool current(const Stamp& stamp) const noexcept {
    return (stamp.subscription & 1u) != 0 &&
        stamp.subscription == subscription_.load(std::memory_order_acquire) &&
        stamp.loss_epoch == loss_epoch_.load(std::memory_order_acquire);
  }

  // Window builder uses this before appending more data. It must discard its
  // previous spectrum/partial window on false; frame zero after seek is fine.
  [[nodiscard]] static bool contiguous(const Stamp& prior,
                                       const Stamp& next) noexcept {
    return prior.source_epoch == next.source_epoch &&
        prior.subscription == next.subscription &&
        prior.loss_epoch == next.loss_epoch &&
        prior.sample_rate == next.sample_rate &&
        next.first_frame >= prior.first_frame &&
        next.first_frame - prior.first_frame == prior.count;
  }

 private:
  static_assert((slots & (slots - 1)) == 0);
  static_assert(std::atomic<std::uint32_t>::is_always_lock_free);
  static_assert(std::is_trivially_copyable_v<Stereo>);
  alignas(64) std::atomic<std::uint32_t> subscription_{0};
  alignas(64) std::atomic<std::uint32_t> begin_{0};
  alignas(64) std::atomic<std::uint32_t> end_{0};
  alignas(64) std::atomic<std::uint32_t> loss_epoch_{0};
  Block ring_[slots];  // Construct off audio thread.
};

}  // namespace ocf
