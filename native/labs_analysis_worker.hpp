// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "labs_analysis_feed.hpp"
#include "labs_analysis_spectrum.hpp"

#include <algorithm>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <new>
#include <mutex>
#include <thread>

namespace ocf {

// Four-second contiguous-window quality diagnostic, not a spectral model.
// Do not expose these measurements as Focus metadata or route them into PCM.
class LabsAnalysisWorker {
 public:
  struct Sample {
    LabsAnalysisFeed::Stamp stamp{};
    std::uint64_t first_frame = 0;
    double left_rms = 0, right_rms = 0;
    LabsSpectrum::Result spectrum{};
  };

  ~LabsAnalysisWorker() {
    {
      std::lock_guard<std::mutex> lock(lifecycle_);
      done_ = true;
      feed.set_enabled(false);
    }
    wake_.notify_one();
    if (worker_.joinable()) worker_.join();
  }

  // The audio callback never calls this. UI disable does not join or wait
  // for an in-flight FFT; invalidating the feed makes its result obsolete.
  void set_enabled(bool enabled) {
    {
      std::lock_guard<std::mutex> lock(lifecycle_);
      if (enabled && !worker_.joinable())
        worker_ = std::thread([this] { loop(); });
      if (feed.active() == enabled) return;
      cycle_.fetch_add(1, std::memory_order_release);
      feed.set_enabled(enabled);
    }
    wake_.notify_one();
  }

#if defined(OCF_LABS_ANALYSIS_TEST_HOOKS)
  void fail_next_activation_for_test() noexcept { fail_next_.store(true); }
  unsigned poll_count_for_test() const noexcept { return poll_count_.load(); }
#endif

  bool latest(Sample& output) {
    std::lock_guard<std::mutex> lock(result_mutex_);
    if (!feed.current(result_.stamp)) return false;
    output = result_;
    return true;
  }

  LabsAnalysisFeed feed;

 private:
  void loop() noexcept {
    for (;;) {
      std::unique_lock<std::mutex> lock(lifecycle_);
      wake_.wait(lock, [this] { return done_ || feed.active(); });
      if (done_) return;
      const auto cycle = cycle_.load(std::memory_order_relaxed);
      lock.unlock();
      try {
#if defined(OCF_LABS_ANALYSIS_TEST_HOOKS)
        if (fail_next_.exchange(false)) throw std::bad_alloc();
#endif
        analyze(cycle);
      } catch (...) {
        // Do not shut off a newer enable cycle if an older FFT failed.
        lock.lock();
        if (cycle == cycle_.load(std::memory_order_relaxed)) {
          feed.set_enabled(false);
          cycle_.fetch_add(1, std::memory_order_release);
        }
      }
    }
  }

  void analyze(unsigned cycle) {
    LabsAnalysisFeed::Block block;
    std::vector<Stereo> window(4 * 48000);
    LabsSpectrum estimator;
    LabsAnalysisFeed::Stamp prior{};
    std::uint64_t first = 0;
    std::uint32_t frames = 0;
    double left = 0, right = 0;
    while (feed.active() && cycle_.load(std::memory_order_acquire) == cycle) {
      if (!feed.pop(block)) {
#if defined(OCF_LABS_ANALYSIS_TEST_HOOKS)
        poll_count_.fetch_add(1, std::memory_order_relaxed);
#endif
        std::unique_lock<std::mutex> lock(lifecycle_);
        wake_.wait_for(lock, std::chrono::milliseconds(4), [&] {
          return done_ || cycle_.load(std::memory_order_relaxed) != cycle;
        });
        continue;
      }
      const auto stamp = block.stamp;
      if (!LabsAnalysisFeed::contiguous(prior, stamp) ||
          stamp.sample_rate < 32000 || stamp.sample_rate > 48000) {
        frames = 0;
        left = right = 0;
      }
      prior = stamp;
      if (stamp.sample_rate < 32000 || stamp.sample_rate > 48000) continue;
      const auto target = 4 * stamp.sample_rate;
      for (std::uint32_t i = 0; i < stamp.count; ++i) {
        if (!frames) first = stamp.first_frame + i;
        const auto l = static_cast<double>(block.samples[i].left);
        const auto r = static_cast<double>(block.samples[i].right);
        if (!std::isfinite(l) || !std::isfinite(r)) {
          frames = 0;
          left = right = 0;
          continue;
        }
        window[frames] = block.samples[i];
        left += l * l;
        right += r * r;
        if (++frames == target) {
          if (feed.current(stamp)) {
            const auto spectrum = estimator.measure(window.data(), frames, stamp.sample_rate);
            if (feed.current(stamp)) {
              std::lock_guard<std::mutex> lock(result_mutex_);
              result_ = {stamp, first, std::sqrt(left / frames), std::sqrt(right / frames),
                         spectrum};
            }
          }
          frames = 0;
          left = right = 0;
        }
      }
    }
  }

  std::mutex lifecycle_;
  std::condition_variable wake_;
  bool done_ = false;  // Protected by lifecycle_.
  std::atomic<unsigned> cycle_{0};
#if defined(OCF_LABS_ANALYSIS_TEST_HOOKS)
  std::atomic<bool> fail_next_{false};
  std::atomic<unsigned> poll_count_{0};
#endif
  std::mutex result_mutex_;
  Sample result_;
  std::thread worker_;
};
}  // namespace ocf
