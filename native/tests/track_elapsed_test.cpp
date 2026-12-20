// SPDX-License-Identifier: Apache-2.0
#include "../engine.h"
#include <cassert>
#include <chrono>
#include <iostream>
#include <thread>

using namespace std::chrono_literals;

template<class Predicate>
static bool wait_until(Predicate predicate) {
  for (int iteration = 0; iteration < 300; ++iteration) {
    if (predicate()) return true;
    std::this_thread::sleep_for(10ms);
  }
  return false;
}

int main(int argc, char** argv) {
  assert(argc == 2);
  auto* engine = ocf_engine_new();
  assert(engine && ocf_track_elapsed(engine) < 0 && !ocf_track_completed(engine));
  // Fixture is a 1 sec stereo WAV. The genuine audio callback should start
  // moving this value without a UI clock or a sleep timer.
  assert(ocf_play_file(engine, argv[1], 0, 0, 0) == 0);
  assert(ocf_remaining(engine) < 0);
  assert(wait_until([&] { return ocf_track_elapsed(engine) > .08; }));
  assert(ocf_pause(engine) == 0 && ocf_state(engine) == OCF_PAUSED);
  const auto paused = ocf_track_elapsed(engine);
  std::this_thread::sleep_for(180ms);
  assert(paused > .08 && ocf_track_elapsed(engine) == paused);
  assert(wait_until([&] { return ocf_track_duration(engine) == 1.0; }));
  assert(ocf_track_seek(engine, 2.0) != 0 && ocf_track_elapsed(engine) == paused);
  assert(ocf_track_seek(engine, .517) == 0);
  assert(wait_until([&] { return ocf_track_seek_state(engine) == OCF_SEEK_IDLE; }));
  assert(ocf_track_elapsed(engine) == .517 && ocf_state(engine) == OCF_PAUSED);
  std::this_thread::sleep_for(100ms);
  assert(ocf_track_elapsed(engine) == .517);
  assert(ocf_resume(engine) == 0);
  assert(wait_until([&] { return ocf_track_elapsed(engine) > .55; }));
  assert(ocf_track_seek(engine, .07) == 0);
  assert(wait_until([&] { return ocf_track_seek_state(engine) == OCF_SEEK_IDLE; }));
  assert(ocf_state(engine) == OCF_PLAYING && ocf_track_elapsed(engine) < .5);
  assert(wait_until([&] { return ocf_state(engine) == OCF_IDLE; }));
  assert(wait_until([&] { return ocf_track_elapsed(engine) < 0; }));
  // The UI may poll after the cleanup worker has erased the live counters.
  std::this_thread::sleep_for(120ms);
  assert(ocf_track_duration(engine) < 0 && ocf_track_completed(engine));
  // The rewind to .07 filled the gap left by the forward seek.
  assert(ocf_take_whole_track_receipt(engine));
  assert(!ocf_take_whole_track_receipt(engine));
  assert(ocf_play_file(engine, argv[1], 1, 0, 0) == 0);
  assert(ocf_track_elapsed(engine) < 0 && ocf_track_duration(engine) < 0 &&
         !ocf_track_completed(engine));
  assert(ocf_track_seek(engine, .1) != 0);
  assert(ocf_stop(engine) == 0 && ocf_track_elapsed(engine) < 0 && !ocf_track_completed(engine));
  assert(ocf_play_file(engine, argv[1], 0, .15, 0) == 0);
  assert(wait_until([&] { return ocf_state(engine) == OCF_EXPIRED; }));
  assert(!ocf_track_completed(engine) && !ocf_take_whole_track_receipt(engine));
  assert(ocf_play_file(engine, argv[1], 0, 2, .1) == 0);
  assert(wait_until([&] { return ocf_track_duration(engine) == 1.0; }));
  assert(ocf_pause(engine) == 0);
  const auto timer = ocf_remaining(engine);
  assert(ocf_track_seek(engine, .87) == 0);
  assert(wait_until([&] { return ocf_track_seek_state(engine) == OCF_SEEK_IDLE; }));
  assert(ocf_track_elapsed(engine) == .87 && ocf_remaining(engine) == timer);
  assert(ocf_track_seek(engine, .21) == 0);
  assert(ocf_stop(engine) == 0 && !ocf_track_completed(engine));
  assert(ocf_play_file(engine, argv[1], 1, 0, 0) == 0);
  std::this_thread::sleep_for(100ms);
  assert(ocf_track_elapsed(engine) < 0 && ocf_track_duration(engine) < 0);
  assert(ocf_track_seek_state(engine) == OCF_SEEK_IDLE);
  assert(ocf_stop(engine) == 0);
  assert(ocf_play_noise(engine, 1, 1, 0) == 0);
  assert(ocf_remaining(engine) > 0 && ocf_track_elapsed(engine) < 0);
  assert(ocf_stop(engine) == 0);
#if defined(OCF_TEST_PACED_NULL_AUDIO)
  assert(ocf_play_file(engine, argv[1], 0, 5, 0) == 0);
  assert(wait_until([&] { return ocf_track_elapsed(engine) > .10; }));
  const auto before_duck = ocf_track_elapsed(engine);
  ocf_temporary_duck(engine, true);
  assert(ocf_state(engine) == OCF_PLAYING);
  assert(wait_until([&] { return ocf_track_elapsed(engine) > before_duck; }));
  ocf_temporary_duck(engine, false);
  assert(ocf_state(engine) == OCF_PLAYING);
  assert(ocf_stop(engine) == 0);
#endif
  // Android focus callbacks share the same engine as manual app controls.
  assert(ocf_play_file(engine, argv[1], 0, 5, 0) == 0);
  assert(wait_until([&] { return ocf_track_elapsed(engine) > .10; }));
  assert(ocf_pause_for_audio_focus(engine) == 0 && ocf_state(engine) == OCF_PAUSED);
  assert(ocf_pause_for_audio_focus(engine) == 0); // overlapping transient signals
  const auto interrupted_at = ocf_track_elapsed(engine);
  const auto interrupted_remaining = ocf_remaining(engine);
  std::this_thread::sleep_for(100ms);
  assert(ocf_track_elapsed(engine) == interrupted_at);
  assert(ocf_remaining(engine) == interrupted_remaining);
  assert(ocf_resume_from_audio_focus(engine) == 0 && ocf_state(engine) == OCF_PLAYING);
  assert(wait_until([&] { return ocf_track_elapsed(engine) > interrupted_at; }));
  assert(ocf_pause_for_audio_focus(engine) == 0);
  assert(ocf_pause(engine) == 0); // explicit pause or route loss while interrupted
  assert(ocf_resume_from_audio_focus(engine) == 0 && ocf_state(engine) == OCF_PAUSED);
  assert(ocf_resume(engine) == 0 && ocf_state(engine) == OCF_PLAYING);
  assert(ocf_pause_for_audio_focus(engine) == 0);
  assert(ocf_stop(engine) == 0);
  assert(ocf_resume_from_audio_focus(engine) == 0 && ocf_state(engine) == OCF_IDLE);
  assert(ocf_play_file(engine, argv[1], 0, 5, 0) == 0);
  assert(ocf_pause(engine) == 0);
  assert(ocf_pause_for_audio_focus(engine) == 0);
  assert(ocf_resume_from_audio_focus(engine) == 0 && ocf_state(engine) == OCF_PAUSED);
  assert(ocf_stop(engine) == 0);
  ocf_mix_config wall_mix{};
  wall_mix.noise_color = 1;
  wall_mix.gains[3] = .25f;
  const auto wall_end = std::chrono::duration_cast<std::chrono::milliseconds>(
      std::chrono::system_clock::now().time_since_epoch() + 400ms).count();
  assert(ocf_play_mix_until(engine, &wall_mix, wall_end) == 0);
  assert(ocf_pause_for_audio_focus(engine) == 0);
  assert(wait_until([&] { return ocf_state(engine) == OCF_EXPIRED; }));
  assert(ocf_resume_from_audio_focus(engine) == 0 && ocf_state(engine) == OCF_EXPIRED);
  for (int repetition = 0; repetition < 2; ++repetition) {
    assert(ocf_play_file(engine, argv[1], 0, 0, 0) == 0);
    assert(wait_until([&] { return ocf_track_elapsed(engine) > .10; }));
    assert(!ocf_take_whole_track_receipt(engine));
    assert(ocf_pause(engine) == 0 && ocf_state(engine) == OCF_PAUSED);
    assert(wait_until([&] { return ocf_track_duration(engine) == 1.0; }));
    // Replaying audio already heard does not create a coverage gap.
    assert(ocf_track_seek(engine, .05) == 0);
    assert(wait_until([&] { return ocf_track_seek_state(engine) == OCF_SEEK_IDLE; }));
    assert(ocf_resume(engine) == 0);
    assert(wait_until([&] { return ocf_track_elapsed(engine) < 0; }));
    assert(ocf_track_completed(engine) && ocf_take_whole_track_receipt(engine));
    assert(!ocf_take_whole_track_receipt(engine));
  }
  assert(ocf_play_file(engine, argv[1], 0, 0, 0) == 0);
  assert(wait_until([&] { return ocf_track_duration(engine) == 1.0; }));
  assert(ocf_track_seek(engine, .99) == 0);
  assert(wait_until([&] { return ocf_track_completed(engine); }));
  assert(!ocf_take_whole_track_receipt(engine));
  assert(ocf_stop(engine) == 0 && !ocf_take_whole_track_receipt(engine));
  assert(ocf_play_file_excerpt(engine, argv[1], .8, 1.1) == 0);
  assert(wait_until([&] { return ocf_track_completed(engine); }));
  assert(!ocf_take_whole_track_receipt(engine));
  // Lock-screen/system Stop after natural EOF must not erase earned proof.
  assert(ocf_play_practice_file(engine, argv[1], 41) == 0);
  assert(wait_until([&] { return ocf_track_completed(engine); }));
  assert(ocf_stop(engine) == 0);
  assert(ocf_play_file(engine, argv[1], 0, 0, 0) == 0);
  assert(wait_until([&] { return ocf_track_completed(engine); }));
  assert(ocf_play_practice_file(engine, argv[1], 42) != 0);
  assert(ocf_take_practice_receipt(engine) == 41);
  assert(!ocf_take_practice_receipt(engine));
  assert(ocf_play_practice_file(engine, argv[1], 42) == 0);
  assert(wait_until([&] { return ocf_track_duration(engine) == 1.0; }));
  assert(ocf_track_seek(engine, .99) == 0);
  assert(wait_until([&] { return ocf_track_completed(engine); }));
  assert(!ocf_take_practice_receipt(engine));
  assert(ocf_play_practice_file(engine, argv[1], 43) == 0);
  assert(wait_until([&] { return ocf_track_elapsed(engine) > .08; }));
  assert(ocf_stop(engine) == 0 && !ocf_take_practice_receipt(engine));
  ocf_engine_free(engine);
  std::cout << "Native output advances elapsed, seeks during play and pause, preserves timer, clears at EOF, and rejects stale seek work after Stop. Natural EOF survives cleanup but explicit stop and timers do not count.\n";
}
