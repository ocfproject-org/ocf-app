// SPDX-License-Identifier: Apache-2.0
#include "../labs_analysis_feed.hpp"

#include <array>
#include <atomic>
#include <cassert>
#include <chrono>
#include <cstdio>
#include <cstring>
#include <memory>
#include <thread>

using ocf::LabsAnalysisFeed;
using ocf::Stereo;

int main() {
  // Production owns this approximately 512 KiB queue on the heap. Two
  // simultaneous fixture queues must also avoid the native Windows 1 MiB
  // default executable stack; leave the real queue size/behavior unchanged.
  auto feed_storage = std::make_unique<LabsAnalysisFeed>();
  auto& feed = *feed_storage;
  LabsAnalysisFeed::Block block;
  std::array<Stereo, 480> signal{};
  for (std::size_t i = 0; i < signal.size(); ++i) {
    signal[i] = {static_cast<float>(i) / 1000, -static_cast<float>(i) / 2000};
  }
  const auto original = signal;
  assert(!feed.active());
  assert(!feed.publish(nullptr, 480, 48000, 0, 1)); // no reads while disabled
  assert(!feed.pop(block));
  feed.set_enabled(true);
  assert(feed.active());
  assert(!feed.publish(signal.data(), 0, 48000, 0, 3));
  assert(feed.publish(signal.data(), 480, 48000, 0, 3));
  assert(feed.publish(signal.data(), 480, 48000, 480, 3));
  assert(feed.pop(block));
  assert(std::memcmp(block.samples, signal.data(), sizeof(signal)) == 0);
  auto first = block.stamp;
  assert(feed.pop(block) && LabsAnalysisFeed::contiguous(first, block.stamp));
  assert(std::memcmp(signal.data(), original.data(), sizeof(signal)) == 0);
  auto second = block.stamp;

  // Reported sequence gaps, rate and source changes cannot extend a window.
  assert(feed.publish(signal.data(), 480, 48000, 970, 3));
  assert(feed.pop(block) && !LabsAnalysisFeed::contiguous(second, block.stamp));
  second = block.stamp;
  assert(feed.publish(signal.data(), 480, 44100, 1450, 3));
  assert(feed.pop(block) && !LabsAnalysisFeed::contiguous(second, block.stamp));
  second = block.stamp;
  assert(feed.publish(signal.data(), 480, 44100, 1930, 4));
  assert(feed.pop(block) && !LabsAnalysisFeed::contiguous(second, block.stamp));

  // Seek/resume invalidate held results and old queued source before new sample.
  second = block.stamp;
  assert(feed.publish(signal.data(), 480, 44100, 2410, 4));
  const auto obsolete = feed.publication_token();
  feed.invalidate();
  assert(!feed.publish_current(signal.data(), 480, 44100, 2410, 4, obsolete));
  assert(!feed.current(second) && !feed.pop(block));
  assert(feed.publish(signal.data(), 480, 44100, 0, 5));
  assert(feed.pop(block) && block.stamp.first_frame == 0);
  assert(!LabsAnalysisFeed::contiguous(second, block.stamp));
  second = block.stamp;
  feed.set_enabled(false);
  assert(!feed.current(second) && !feed.pop(block));
  feed.set_enabled(true);
  assert(!feed.current(second));

  // The production producer publishes 128-frame blocks. A 128 ms
  // scheduling/FFT delay must not erase the currently measured window merely
  // because the worker is temporarily busy. Keep real loss detection below.
  constexpr unsigned backlog_packets = 48;
  for (unsigned i = 0; i < backlog_packets; ++i) {
    assert(feed.publish(signal.data(), 128, 48000, i * 128, 6));
  }
  for (unsigned i = 0; i < backlog_packets; ++i) {
    assert(feed.pop(block) && block.stamp.first_frame == i * 128);
    assert(block.stamp.count == 128);
    assert(std::memcmp(block.samples, signal.data(), 128 * sizeof(Stereo)) == 0);
  }
  assert(!feed.pop(block));

  for (unsigned i = 0; i < LabsAnalysisFeed::slots; ++i) {
    assert(feed.publish(signal.data(), 480, 48000, i * 480, 7));
  }
  constexpr auto overflow = LabsAnalysisFeed::slots * 480;
  assert(!feed.publish(signal.data(), 480, 48000, overflow, 7));
  assert(!feed.pop(block));  // overrun invalidates all outstanding candidates
  assert(feed.publish(signal.data(), 480, 48000, overflow + 480, 7));
  assert(feed.pop(block) && block.stamp.first_frame == overflow + 480);
  assert(!feed.publish(signal.data(), LabsAnalysisFeed::max_frames + 1, 48000, overflow + 960, 7));
  assert(!feed.current(block.stamp));

  // Stress concurrent publication/consumption. Gaps under deliberately
  // unpaced producer are tolerated and never corrupt either channel.
  auto threaded_storage = std::make_unique<LabsAnalysisFeed>();
  auto& threaded = *threaded_storage;
  threaded.set_enabled(true);
  assert(threaded.publish(signal.data(), 480, 48000, 0, 7));
  assert(threaded.pop(block));
  std::atomic<bool> done{false};
  std::thread producer([&] {
    for (unsigned i = 1; i <= 20000; ++i) {
      threaded.publish(signal.data(), 480, 48000, i * 480, 7);
      if (i % 32 == 0) std::this_thread::yield();
    }
    done.store(true, std::memory_order_release);
  });
  std::uint64_t last = 0;
  auto inspect = [&] {
    if (!threaded.pop(block)) return;
    assert(block.stamp.first_frame > last && block.stamp.count == 480);
    assert(std::memcmp(block.samples, signal.data(), sizeof(signal)) == 0);
    last = block.stamp.first_frame;
  };
  while (!done.load(std::memory_order_acquire)) inspect();
  for (unsigned i = 0; i < LabsAnalysisFeed::slots; ++i) inspect();
  producer.join();
  assert(std::memcmp(original.data(), signal.data(), sizeof(signal)) == 0);

  // Report disabled-path cost separately, not a timing assertion.
  feed.set_enabled(false);
  const auto start = std::chrono::steady_clock::now();
  for (int i = 0; i < 2000000; ++i) {
    assert(!feed.publish(signal.data(), 480, 48000, 0, 1));
  }
  const auto t = std::chrono::steady_clock::now() - start;
  std::printf("bounded transport passed; disabled 2m calls %.3f ms; last observed frame %llu\n",
              std::chrono::duration<double, std::milli>(t).count(),
              static_cast<unsigned long long>(last));
}
