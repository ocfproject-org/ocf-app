// SPDX-License-Identifier: Apache-2.0
#include "../session_clock.hpp"

#include <array>
#include <cassert>
#include <cmath>
#include <iostream>

int main() {
  using ocf::SessionClock;
  using ocf::SpeechSchedule;
  SessionClock clock;
  assert(clock.take(128).frames == 0);
  clock.start(10, 4);
  const auto first = clock.take(5);
  assert(first.first == 0 && first.frames == 5 && clock.remaining() == 5);
  clock.pause();
  assert(clock.take(99).frames == 0 && clock.remaining() == 5);
  clock.resume();
  const auto last = clock.take(16);
  assert(last.first == 5 && last.frames == 5);
  const std::array<float, 6> expected{1, .75f, .5f, .25f, 0, 0};
  for (std::uint64_t i = 0; i < expected.size(); ++i) {
    assert(std::fabs(clock.timer_gain(i + 5) - expected[i]) < 1e-6f);
  }
  assert(clock.state() == SessionClock::State::expired && clock.remaining() == 0);
  clock.resume();
  assert(clock.take(128).frames == 0);
  clock.stop();
  clock.start();
  assert(clock.take(64).frames == 64 && clock.timer_gain(63) == 1);
  clock.stop();
  clock.resume();
  assert(clock.take(64).frames == 0);
  clock.start(0);
  assert(clock.take(64).frames == 0);

  // Inject system-clock observations; no sleeping or hardware dependencies.
  constexpr auto rate = 48000u;
  constexpr auto end = 10000;
  assert(ocf::wall_budget_frames(end, end, rate) == 0);
  assert(ocf::wall_budget_frames(end, end - 1, rate) == 48);
  assert(ocf::wall_budget_frames(end, end + 500, rate) == 0);
  assert(ocf::wall_budget_frames(end, end - 100000000, rate) == 86400ull * rate);
  clock.start();
  clock.sync_wall_budget(ocf::wall_budget_frames(end, end - 100, rate), 960);
  assert(clock.take(128).frames == 128 && clock.remaining() == 4672);
  clock.pause();
  clock.sync_wall_budget(ocf::wall_budget_frames(end, end - 10, rate), 960);
  assert(clock.remaining() == 480 && clock.take(128).frames == 0);
  clock.sync_wall_budget(ocf::wall_budget_frames(end, end, rate), 960);
  clock.resume();
  assert(clock.remaining() == 0 && clock.take(128).frames == 0);
  clock.start();
  clock.sync_wall_budget(48, 96);
  assert(clock.timer_gain(0) < 1 && clock.timer_gain(47) == 0);
  assert(clock.take(128).frames == 48 && clock.remaining() == 0);

  clock.start(200);
  clock.sync_wall_budget(1000, 50, 200);
  assert(clock.take(128).frames == 128);
  clock.sync_wall_budget(1000, 50, 200);
  assert(clock.take(128).frames == 72 && clock.remaining() == 0);
  clock.start(200);
  clock.sync_wall_budget(100, 50, 200);
  assert(clock.take(128).frames == 100 && clock.remaining() == 0);

  const SpeechSchedule repeat{3, 4, 2, true};
  const std::array<std::uint64_t, 14> cue{
      repeat.silent, repeat.silent, repeat.silent, 0, 1, 2, 3,
      repeat.silent, repeat.silent, 0, 1, 2, 3, repeat.silent};
  for (std::uint64_t i = 0; i < cue.size(); ++i) assert(repeat.cursor(i) == cue[i]);
  const SpeechSchedule once{3, 4, 2, false};
  assert(once.cursor(9) == once.silent);
  const SpeechSchedule backToBack{3, 4, 0, true};
  assert(backToBack.cursor(7) == 0);
  const SpeechSchedule invalid{0, 2, SpeechSchedule::silent, true};
  assert(!invalid.valid() && invalid.cursor(0) == invalid.silent);

  // Model the host's block boundary: a deadline mid-cue leaves the remaining
  // device frames silent, including the next scheduled repetition.
  clock.start(8);
  std::array<float, 16> stereo_left{};
  const auto slice = clock.take(stereo_left.size());
  for (std::uint32_t i = 0; i < slice.frames; ++i) {
    const auto f = slice.first + i;
    const bool speaking = backToBack.cursor(f) != SpeechSchedule::silent;
    stereo_left[i] = (.125f + (speaking ? .125f : 0.0f)) * clock.timer_gain(f);
  }
  assert(stereo_left[7] == .25f);
  for (std::size_t i = 8; i < stereo_left.size(); ++i) assert(stereo_left[i] == 0);
  std::cout << "Native clock: pause, cutoff, fade and speech schedule passed\n";
}
