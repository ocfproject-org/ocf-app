// SPDX-License-Identifier: Apache-2.0
// Build the engine with OCF_TEST_PACED_NULL_AUDIO for this test.
#include "../engine.h"

#ifdef NDEBUG
#undef NDEBUG
#endif
#include <cassert>
#include <chrono>
#include <cstdio>
#include <string>
#include <thread>

using namespace std::chrono_literals;

static void wait_for_seek(ocf_engine* engine) {
  for (int i = 0; i < 500 && ocf_track_seek_state(engine) == OCF_SEEK_PENDING; ++i)
    std::this_thread::sleep_for(5ms);
  assert(ocf_track_seek_state(engine) == OCF_SEEK_IDLE);
  assert(ocf_state(engine) == OCF_PAUSED);
}

static void check_timeline(ocf_engine* engine) {
  constexpr auto source = "ocf-farfield:focus-10";
  constexpr auto finite = "ocf-farfield:focus-12?frames=12000";
  const ocf_timeline_voice voice{finite, 4800, .3f};
  ocf_timeline_block blocks[] = {
      {source, 5400ull * 48000, &voice, 1, 0, .8f},
      {"ocf-farfield:focus-15", 2 * 48000, nullptr, 0, 1, .5f}};
  const ocf_interval_cue cue{0, 60ull * 48000, 3, .1f, finite};
  assert(ocf_play_timeline_effects_v9(engine, blocks, 2, 0, 0, nullptr, 0,
      nullptr, 0, 0, 0, nullptr, 0, nullptr, 0, &cue, 1) == 0);
  assert(ocf_pause(engine) == 0);
  assert(ocf_timeline_duration(engine) == 5402);
  assert(ocf_timeline_seek(engine, 5399.75) == 0);
  wait_for_seek(engine);
  assert(ocf_timeline_elapsed(engine) == 5399.75);
  blocks[1].bed = "ocf-farfield:missing";
  assert(ocf_play_timeline_v2(engine, blocks, 2, 0, 0) != 0);
  assert(ocf_state(engine) == OCF_PAUSED);
  assert(ocf_stop(engine) == 0);

  // A generated bed, narration, and ambience all use the existing visual
  // transport, with gain changes and a seek on the same live plan.
  blocks[0].bed_repeat = 1;
  blocks[0].frames = 48000;
#if defined(OCF_GUIDED_VISUAL_AUDIO)
  const ocf_timeline_voice narration{finite, 0, .2f};
  blocks[0].voices = &narration;
  assert(ocf_play_guided_visual_mix_v1(engine, blocks, "ocf-farfield:focus-15", .1f) == 0);
  assert(ocf_guided_visual_mix_gain_v1(engine, 0, .3f) == 0);
  assert(ocf_pause(engine) == 0);
  assert(ocf_timeline_seek(engine, .5) == 0);
  wait_for_seek(engine);
  assert(ocf_timeline_elapsed(engine) == .5);
  assert(ocf_stop(engine) == 0);
#endif

  // Export a real FLAC and play it back alongside a generated bed.
  constexpr unsigned char png[] = {
    137,80,78,71,13,10,26,10,0,0,0,13,73,72,68,82,0,0,0,1,0,0,0,1,
    8,4,0,0,0,181,28,12,2,0,0,0,11,73,68,65,84,120,218,99,100,248,
    15,0,1,5,1,1,39,24,227,102,0,0,0,0,73,69,78,68,174,66,96,130};
  constexpr auto destination = "farfield-test-export.flac";
  assert(ocf_render_timeline_flac(blocks, 1, nullptr, 0, 0, 0, nullptr, destination,
      "Live bed", png, sizeof(png), nullptr, nullptr) == 0);
  assert(ocf_inspect_file(destination) == 1.);
  ocf_mix_config mix{};
  mix.files[0] = destination;
  mix.files[1] = source;
  mix.files[2] = finite;
  mix.speech_length = .25;
  mix.speech_offset = .125;
  mix.gains[0] = mix.gains[1] = mix.gains[2] = .25f;
  mix.noise_color = -1;
  mix.loop_mask = 3;
  mix.ambience_crossfade = .01;
  assert(ocf_play_mix_ambience(engine, &mix, "ocf-farfield:focus-15") == 0);
  assert(ocf_pause_for_audio_focus(engine) == 0);
  assert(ocf_state(engine) == OCF_PAUSED);
  assert(ocf_resume_from_audio_focus(engine) == 0);
  assert(ocf_state(engine) == OCF_PLAYING);
  assert(ocf_pause_for_audio_focus(engine) == 0);
  assert(ocf_stop(engine) == 0);
  assert(ocf_resume_from_audio_focus(engine) == 0);
  assert(ocf_state(engine) == OCF_IDLE);
  mix.files[0] = source;
  mix.files[1] = destination;
  assert(ocf_play_mix(engine, &mix) == 0);
  assert(ocf_stop(engine) == 0);
  assert(std::remove(destination) == 0);
}

int main() {
  constexpr auto source = "ocf-farfield:focus-10";
  assert(ocf_farfield_available("focus-10"));
  assert(!ocf_farfield_available(nullptr));
  assert(!ocf_farfield_available(""));
  assert(!ocf_farfield_available("../focus-10"));

  for (uint32_t i = 0; i < 43; ++i) {
    assert(ocf_farfield_available(ocf_farfield_preset_id(i)));
    assert(ocf_farfield_preset_title(i) && *ocf_farfield_preset_title(i));
  }
  assert(!ocf_farfield_preset_id(43) && !ocf_farfield_preset_title(43));
  assert(ocf_file_duration(source) == 1200.);
  assert(ocf_inspect_file("ocf-farfield:focus-10?frames=12000") == .25);
  for (auto query : {"?frames=", "?frames=0", "?frames=-1", "?frames=23x",
                     "?frames=4147200001", "?frames=9999999999999999999999999", "?bad=1"})
    assert(ocf_file_duration((std::string(source) + query).c_str()) < 0);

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
  invalid.files[1] = "ocf-farfield:missing";
  invalid.files[0] = nullptr;
  assert(ocf_play_mix(engine, &invalid) != 0);
  assert(ocf_play_file(engine, "ocf-farfield:missing", 1, 0, 0) != 0);
  assert(ocf_state(engine) == OCF_PAUSED);
  assert(ocf_resume(engine) == 0);

  assert(ocf_play_file(engine, source, 0, 7200, 1) == 0);
  assert(ocf_pause(engine) == 0);
  for (int i = 0; i < 500 && ocf_track_duration(engine) < 0; ++i)
    std::this_thread::sleep_for(5ms);
  assert(ocf_track_duration(engine) == 7200);
  assert(ocf_track_seek(engine, 7100) == 0);
  wait_for_seek(engine);
  assert(ocf_track_elapsed(engine) == 7100);
  assert(ocf_play_file_excerpt(engine, source, 1275, 1276) == 0);
  assert(ocf_play_recording(engine, source, 1, 0, 0) == 0);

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
  const ocf_interval_cue generated{0, 60ull * 48000, 3, .1f, "ocf-farfield:focus-10?frames=12000"};
  assert(ocf_play_quick_mix_v2(engine, &mix, 0, 1, &generated) == 0);
  mix.noise_color = -1;
  const auto deadline = std::chrono::duration_cast<std::chrono::milliseconds>(
      std::chrono::system_clock::now().time_since_epoch() + 10s).count();
  assert(ocf_play_mix_until(engine, &mix, deadline) == 0);
  assert(ocf_stop(engine) == 0);
  check_timeline(engine);
  ocf_engine_free(engine);
}
