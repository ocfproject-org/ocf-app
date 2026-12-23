// SPDX-License-Identifier: Apache-2.0
#include "../timeline.hpp"

#include <cassert>
#include <cstdlib>
#include <iostream>
#include <map>
#include <string>

using namespace std::chrono_literals;

static void fixture(const std::string& path, ocf::Stereo frame) {
  ma_encoder enc{};
  const auto config = ma_encoder_config_init(ma_encoding_format_wav, ma_format_f32, 2, 48000);
  assert(ocf::open_encoder(path.c_str(), &config, &enc) == MA_SUCCESS);
  std::array<ocf::Stereo, 4096> buffer;
  buffer.fill(frame);
  ma_uint64 count = 0;
  assert(ma_encoder_write_pcm_frames(&enc, buffer.data(), buffer.size(), &count) == MA_SUCCESS);
  assert(count == buffer.size());
  ma_encoder_uninit(&enc);
}

static void approx(ocf::Stereo actual, ocf::Stereo want) {
  assert(std::abs(actual.left - want.left) < 1e-6f);
  assert(std::abs(actual.right - want.right) < 1e-6f);
}

static void assert_pcm(ocf::TimelineStream& stream, std::uint64_t total,
                       const std::map<std::uint64_t, ocf::Stereo>& points) {
  std::array<ocf::Stereo, 157> chunk{};
  std::uint64_t offset = 0;
  unsigned wait = 0;
  auto next = points.begin();
  while (!stream.drained()) {
    assert(stream.error() == MA_SUCCESS);
    const auto got = stream.read(chunk.data(), chunk.size());
    if (!got) {
      assert(++wait < 1000);
      std::this_thread::sleep_for(1ms);
      continue;
    }
    wait = 0;
    for (; next != points.end() && next->first < offset + got; ++next) {
      assert(next->first >= offset);
      approx(chunk[next->first - offset], next->second);
    }
    offset += got;
  }
  assert(offset == total && next == points.end() && stream.error() == MA_SUCCESS);
}

template <class Check>
static void until(Check check) {
  for (int i = 0; i < 300; ++i) {
    if (check()) return;
    std::this_thread::sleep_for(10ms);
  }
  assert(false);
}

int main(int argc, char** argv) {
  assert(argc == 2 || argc == 3);
  const std::string root = argv[1];
  const auto a = root + "/timeline-a.wav", b = root + "/timeline-b.wav";
  const auto x = root + "/timeline-x.wav", y = root + "/timeline-y.wav";
  fixture(a, {.25f, -.25f});
  fixture(b, {-.15f, .15f});
  fixture(x, {.1f, .1f});
  fixture(y, {-.05f, .05f});
  const ocf_timeline_voice speech[] = {{x.c_str(), 1231, 1}, {y.c_str(), 2017, 1}};
  const ocf_timeline_block basic[] = {
      {a.c_str(), 2017, nullptr, 0, 0, 1},
      {b.c_str(), 8191, speech, 2, 1, 1},
      {a.c_str(), 2017, nullptr, 0, 0, 1}};
  constexpr float h = ocf::Mixer::lane_headroom;
  ma_result code = MA_SUCCESS;
  auto stream = ocf::TimelineStream::open(basic, 3, code);
  assert(stream && code == MA_SUCCESS);
  assert_pcm(*stream, 2017 + 8191 + 2017, {
    {0, {}}, {621, {.25f*h, -.25f*h}}, {2016, {}}, {2017, {}},
    {2017+621, {-.15f*h, .15f*h}},
    {2017+1800, {-.05f*h, .25f*h}},
    {2017+2600, {-.1f*h, .30f*h}},
    {2017+4700, {-.1f*h, .30f*h}},  // repeating bed following its join
    {2017+6900, {-.15f*h, .15f*h}}, {2017+8191-1, {}},
    {2017+8191+621, {.25f*h, -.25f*h}},
  });
  const ocf_timeline_block timed_hold[] = {
      basic[0], {nullptr, 2051, nullptr, 0, 0, 1}, basic[2]};
  auto hold = ocf::TimelineStream::open(timed_hold, 3, code);
  assert(hold && code == MA_SUCCESS);
  assert_pcm(*hold, 2017 + 2051 + 2017, {
    {621, {.25f*h, -.25f*h}}, {2017, {}}, {2017+1100, {}},
    {2017+2050, {}}, {2017+2051+621, {.25f*h, -.25f*h}},
  });
  // A frame-indexed optional lane covers both sides of a timed empty block.
  using TS = ocf::TimelineStream;
  const ocf_timeline_block empty_holds[] = {
      {nullptr, 12000, nullptr, 0, 0, 1}, {nullptr, 24000, nullptr, 0, 0, 1}};
  auto noise = TS::open(empty_holds, 2, code, nullptr, 0, 0, nullptr,
      false, false, true, false, nullptr, 1, std::nullopt,
      {ocf::NoiseKind::white, TS::TransitionCue::none});
  assert(noise);
  ocf::Noise nl(0xd8372309), nr(0x74a2bf19);
  std::map<std::uint64_t, ocf::Stereo> wanted;
  for (std::uint64_t frame = 0; frame < 12004; ++frame) {
    const auto left = nl.sample(ocf::NoiseKind::white);
    const auto right = nr.sample(ocf::NoiseKind::white);
    if (frame >= 11998) wanted[frame] = {.055f*left, .055f*right};
  }
  assert_pcm(*noise, 36000, wanted);
  auto after_seek = TS::reopen(noise->plan(), 12000, code);
  assert(after_seek);
  assert_pcm(*after_seek, 24000, {{0, wanted.at(12000)}, {1, wanted.at(12001)}});
  for (const auto color : {ocf::NoiseKind::pink, ocf::NoiseKind::brown}) {
    auto colored = TS::open(empty_holds, 2, code, nullptr, 0, 0, nullptr,
        false, false, true, false, nullptr, 1, std::nullopt,
        {color, TS::TransitionCue::none});
    assert(colored);
    auto seek = TS::reopen(colored->plan(), 21000, code);
    assert(seek);
    ocf::Noise reference_l(0xd8372309), reference_r(0x74a2bf19);
    std::map<std::uint64_t, ocf::Stereo> expected;
    for (std::uint64_t i = 0; i <= 21020; ++i) {
      const auto l = reference_l.sample(color);
      const auto r = reference_r.sample(color);
      if (i >= 21000) expected[i - 21000] = {.055f*l, .055f*r};
    }
    assert_pcm(*seek, 15000, expected);
  }
  auto tone = TS::open(empty_holds, 2, code, nullptr, 0, 0, nullptr,
      false, false, true, false, nullptr, 1, std::nullopt,
      {std::nullopt, TS::TransitionCue::chime});
  assert(tone);
  auto inside_cue = TS::reopen(tone->plan(), 12012, code);
  assert(inside_cue);
  assert_pcm(*inside_cue, 23988, {{0, {}}, {61, {}}, {1000, {}}});
  constexpr float tau = 6.28318530718f;
  const float t = 12.f / 48000.f;
  const float sample = .055f * (std::sin(tau * 523.25f * t) +
      .25f * std::sin(tau * 1046.5f * t)) *
      (t / .016f) * (1.f - 12.f/(.38f*48000.f)) * std::exp(-7.f*t);
  assert_pcm(*tone, 36000, {{0, {}}, {11999, {}}, {12000, {}},
                           {12012, {sample, sample}}, {35999, {}}});
  const ocf_timeline_block hard_join[] = {
      {a.c_str(), 4096, nullptr, 0, 0, 1},
      {b.c_str(), 4096, nullptr, 0, 0, 1},
  };
  auto early_cue = TS::open(hard_join, 2, code, nullptr, 0, 0, nullptr,
      true, false, true, false, nullptr, 1, std::nullopt,
      {std::nullopt, TS::TransitionCue::gong});
  assert(early_cue && early_cue->transition_starts().size() == 1);
  const auto onset = early_cue->transition_starts().front();
  assert(onset > 0 && onset < 4096 && early_cue->length() == 8192);
  auto invalid = basic[1];
  invalid.frames = 2017;
  assert(!ocf::TimelineStream::open(&invalid, 1, code));
  const auto absent = root + "/absent.wav";
  auto bad = basic[2];
  bad.bed = absent.c_str();
  const ocf_timeline_block invalid_path[] = {basic[0], bad};
  assert(!ocf::TimelineStream::open(invalid_path, 2, code));

  // Exercise the entire 10-minute source-clock timeline without wall-clock
  // playback, holding the same bounded decoder and output queue capacity.
  if (std::getenv("OCF_TEST_LONG_TIMELINE")) {
    constexpr std::uint64_t ten = 600ull * 48000;
    const ocf_timeline_block long_case[] = {
        {a.c_str(), ten, nullptr, 0, 1, 1}, basic[1], basic[0]};
    auto long_stream = ocf::TimelineStream::open(long_case, 3, code);
    assert(long_stream);
    assert_pcm(*long_stream, ten + 8191 + 2017, {
      {700, {.25f*h, -.25f*h}}, {ten-1, {}}, {ten, {}},
      {ten+2600, {-.1f*h, .30f*h}}, {ten+8191+621, {.25f*h, -.25f*h}},
    });
  }
  std::cout << "Timeline stereo PCM, exact boundary and length, overlapping voice offsets, "
               "bed loop, repeated block, missing paths and overlong voice verified.\n";

  if (argc != 3) return 0;
  auto* engine = ocf_engine_new();
  assert(engine);
  const ocf_timeline_block device_case[] = {
      {a.c_str(), 24117, nullptr, 0, 1, 1}, basic[1],
      {a.c_str(), 94117, nullptr, 0, 1, 1}};
  assert(ocf_play_timeline_v2(engine, device_case, 3, .95, .05) == MA_SUCCESS);
  until([&]{ return ocf_timeline_elapsed(engine) > .08; });
  assert(ocf_pause(engine) == MA_SUCCESS && ocf_state(engine) == OCF_PAUSED);
  const auto paused = ocf_timeline_elapsed(engine);
  const auto remaining = ocf_remaining(engine);
  std::this_thread::sleep_for(160ms);
  assert(ocf_timeline_elapsed(engine) == paused && ocf_remaining(engine) == remaining);
  assert(ocf_track_elapsed(engine) < 0 && ocf_track_duration(engine) < 0);
  assert(ocf_play_timeline_v2(engine, invalid_path, 2, 0, 0) != MA_SUCCESS);
  assert(ocf_state(engine) == OCF_PAUSED && ocf_timeline_elapsed(engine) == paused);
  assert(ocf_resume(engine) == MA_SUCCESS);
  until([&]{ return ocf_timeline_elapsed(engine) > .65; });
  until([&]{ return ocf_state(engine) == OCF_EXPIRED; });
  until([&]{ return ocf_timeline_elapsed(engine) < 0; });
  assert(ocf_play_timeline_v2(engine, device_case, 3, 0, 0) == MA_SUCCESS);
  until([&]{ return ocf_timeline_elapsed(engine) > .08; });
  assert(ocf_stop(engine) == MA_SUCCESS && ocf_state(engine) == OCF_IDLE);
  assert(ocf_timeline_elapsed(engine) < 0);
  ocf_engine_free(engine);
  std::cout << "Audio device pause, resume, invalid-play rollback, timer cutoff and stop verified.\n";
}
