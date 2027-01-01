// SPDX-License-Identifier: Apache-2.0
// Build the engine with OCF_TEST_PACED_NULL_AUDIO for this test.
#include "../engine.h"

#ifdef NDEBUG
#undef NDEBUG
#endif
#include <cassert>
#include <chrono>
#include <thread>

using namespace std::chrono_literals;

int main() {
  constexpr auto source = "ocf-farfield:focus-10";
  assert(ocf_farfield_available("focus-10"));
  assert(!ocf_farfield_available(nullptr));
  assert(!ocf_farfield_available(""));
  assert(!ocf_farfield_available("../focus-10"));

  auto* engine = ocf_engine_new();
  assert(engine);
  ocf_mix_config mix{};
  mix.files[0] = source;
  mix.gains[0] = .8f;
  mix.noise_color = -1;
  mix.loop_mask = 1;
  assert(ocf_play_mix(engine, &mix) == 0);
  assert(ocf_remaining(engine) < 0 && ocf_track_elapsed(engine) < 0);
  assert(ocf_pause(engine) == 0);

  // Invalid replacements must leave the existing paused session intact.
  auto invalid = mix;
  invalid.files[0] = "ocf-farfield:unknown";
  assert(ocf_play_mix(engine, &invalid) != 0);
  invalid.files[1] = source;
  invalid.files[0] = nullptr;
  assert(ocf_play_mix(engine, &invalid) != 0);
  assert(ocf_play_file(engine, source, 1, 0, 0) != 0);
  assert(ocf_state(engine) == OCF_PAUSED);
  assert(ocf_resume(engine) == 0);

  mix.loop_mask = 0;
  mix.noise_color = 1;
  mix.gains[3] = .1f;
  mix.stop_after = .5;
  mix.fade = .05;
  assert(ocf_play_quick_mix(engine, &mix, 0) == 0);
  ocf_gain(engine, 0, .4f);
  assert(ocf_pause(engine) == 0);
  const auto left = ocf_remaining(engine);
  std::this_thread::sleep_for(100ms);
  assert(left > 0 && left <= .5 && ocf_remaining(engine) == left);
  assert(ocf_resume(engine) == 0);
  for (int i = 0; i < 300 && ocf_state(engine) == OCF_PLAYING; ++i)
    std::this_thread::sleep_for(10ms);
  assert(ocf_state(engine) == OCF_EXPIRED);

  const ocf_interval_cue cue{0, 60ull * 48000, 1, .1f, nullptr};
  assert(ocf_play_quick_mix_v2(engine, &mix, 0, 1, &cue) == 0);
  mix.noise_color = -1;
  const auto deadline = std::chrono::duration_cast<std::chrono::milliseconds>(
      std::chrono::system_clock::now().time_since_epoch() + 10s).count();
  assert(ocf_play_mix_until(engine, &mix, deadline) == 0);
  assert(ocf_stop(engine) == 0);
  ocf_engine_free(engine);
}
