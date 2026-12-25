// SPDX-License-Identifier: Apache-2.0
// Exact production timeline producer, render mixer and callback receipt, with
// a self-generated stereo voice fixture. No device, recordings or music.
#include "../engine.cpp"
#include <cassert>
#include <iostream>
#include <string>

int main(int argc, char** argv) {
  assert(argc == 2);
  const auto source = std::string(argv[1]) + "/end-fade.wav";
  constexpr uint64_t frames = 3 * 48000 + 19, fade = 48000 + 7;
  ma_encoder enc{};
  const auto config = ma_encoder_config_init(ma_encoding_format_wav, ma_format_f32, 2, 48000);
  assert(ocf::open_encoder(source.c_str(), &config, &enc) == MA_SUCCESS);
  std::vector<ocf::Stereo> samples(frames, {.37f, -.17f});
  ma_uint64 written = 0;
  assert(ma_encoder_write_pcm_frames(&enc, samples.data(), samples.size(), &written) == MA_SUCCESS);
  assert(written == samples.size());
  ma_encoder_uninit(&enc);
  const ocf_timeline_voice voice[] = {{source.c_str(), 0, .8f}};
  const ocf_timeline_block block{nullptr, frames, voice, 1, 0, 0};
  const ocf::TimelineStream::OptionalMix mix{
    ocf::NoiseKind::pink, ocf::TimelineStream::TransitionCue::none, {}};
  auto collect = [&](const ocf::TimelineStream::OptionalMix& settings, uint64_t end_fade, uint64_t stop, uint64_t timer_fade) {
    std::vector<ocf::Stereo> data;
    auto sink = [&](const ocf::Stereo* src, uint32_t n, uint64_t first, uint64_t total) {
      assert(first == data.size());
      assert(total == (stop ? stop : frames));
      data.insert(data.end(), src, src + n);
      return MA_SUCCESS;
    };
    assert(ocf::render_timeline_pcm(&block, 1, nullptr, 0, stop, timer_fade,
        nullptr, 1.f, sink, [] { return false; }, nullptr, 0, std::nullopt, settings,
        end_fade) == MA_SUCCESS);
    return data;
  };
  const auto baseline = collect(mix, 0, 0, 0);
  const auto faded = collect(mix, fade, 0, 0);
  assert(baseline.size() == frames && faded.size() == frames);
  for (std::size_t n = 0; n < frames; ++n) {
    const auto remaining = frames - 1 - n;
    const auto x = static_cast<float>(std::min(remaining, fade - 1)) / (fade - 1);
    const auto gain = x*x*(3.f-2.f*x);
    assert(std::abs(faded[n].left - baseline[n].left*gain) < 0.000001f);
    assert(std::abs(faded[n].right - baseline[n].right*gain) < 0.000001f);
  }
  assert(faded.back().left == 0.f && faded.back().right == 0.f);
  const auto capped = collect(mix, fade, frames/2, 700);
  const auto original_cap = collect(mix, 0, frames/2, 700);
  assert(capped.size() == original_cap.size());
  for (std::size_t n = 0; n < capped.size(); ++n) {
    assert(capped[n].left == original_cap[n].left);
    assert(capped[n].right == original_cap[n].right);
  }
  ma_result result = MA_SUCCESS;
  auto live = ocf::open_timeline_mix(&block, 1, result, nullptr, 0, 0, nullptr,
      false, nullptr, 0, std::nullopt, mix, fade);
  assert(live && result == MA_SUCCESS && live->length() == frames);
  std::array<ocf::Stereo, 973> chunk{};
  for (uint64_t offset = 0; offset < frames;) {
    const auto n = live->read(chunk.data(), std::min<std::size_t>(chunk.size(), frames-offset));
    assert(live->error() == MA_SUCCESS);
    if (!n) { std::this_thread::sleep_for(std::chrono::milliseconds(1)); continue; }
    for (uint32_t j = 0; j < n; ++j) {
      assert(chunk[j].left == faded[offset+j].left);
      assert(chunk[j].right == faded[offset+j].right);
    }
    offset += n;
  }
  auto seek = ocf::TimelineStream::reopen(live->plan(), frames-fade+1000, result);
  assert(seek && result == MA_SUCCESS);
  // Noise history differs after seek; the final sample of all lanes is
  // nevertheless exactly zero, and the remaining duration is unchanged.
  uint64_t remaining = fade-1000;
  ocf::Stereo last{};
  while (remaining) {
    const auto n = seek->read(chunk.data(), std::min<std::size_t>(chunk.size(), remaining));
    assert(seek->error() == MA_SUCCESS);
    if (!n) { std::this_thread::sleep_for(std::chrono::milliseconds(1)); continue; }
    remaining -= n;
    last = chunk[n-1];
  }
  assert(last.left == 0.f && last.right == 0.f);
  // Verify the combined v7 capability against the production live stream
  // for the sweeping noise and the actual separate field recordings.
  const std::array<ocf::TimelineStream::OptionalMix, 4> cases{{
      {ocf::NoiseKind::sweeping_pink, ocf::TimelineStream::TransitionCue::none, {}},
      {std::nullopt, ocf::TimelineStream::TransitionCue::none, "assets/ambience/rain-field-v1.flac"},
      {std::nullopt, ocf::TimelineStream::TransitionCue::none, "assets/ambience/ocean-field-v1.flac"},
      {std::nullopt, ocf::TimelineStream::TransitionCue::none, "assets/ambience/sea-field-v1.flac"},
  }};
  for (const auto& settings : cases) {
    const auto before = collect(settings, 0, 0, 0);
    const auto after = collect(settings, fade, 0, 0);
    assert(before.size() == frames && after.size() == frames);
    for (uint64_t i = 0; i < frames; ++i) {
      const auto x = static_cast<float>(std::min(frames - 1 - i, fade - 1)) / (fade - 1);
      const auto gain = x*x*(3.f-2.f*x);
      assert(std::abs(after[i].left - before[i].left*gain) < .000001f);
      assert(std::abs(after[i].right - before[i].right*gain) < .000001f);
    }
    auto session = ocf::open_timeline_mix(&block, 1, result, nullptr, 0, 0,
        nullptr, false, nullptr, 0, std::nullopt, settings, fade);
    assert(session && result == MA_SUCCESS && session->length() == frames);
    for (uint64_t offset = 0; offset < frames;) {
      const auto n = session->read(chunk.data(), std::min<uint64_t>(chunk.size(), frames-offset));
      assert(session->error() == MA_SUCCESS);
      if (!n) { std::this_thread::sleep_for(std::chrono::milliseconds(1)); continue; }
      for (uint32_t j = 0; j < n; ++j) {
        assert(chunk[j].left == after[offset+j].left);
        assert(chunk[j].right == after[offset+j].right);
      }
      offset += n;
    }
    assert(after.back().left == 0.f && after.back().right == 0.f);
  }
  const ocf_timeline_c1_window waking{frames-200, frames};
  assert(!ocf::open_timeline_mix(&block, 1, result, nullptr, 0, 0, nullptr,
      false, &waking, 1, std::nullopt, mix, fade));
  assert(result == MA_INVALID_ARGS);
  for (auto bad : {uint64_t(1), frames+1}) {
    assert(!ocf::open_timeline_mix(&block, 1, result, nullptr, 0, 0, nullptr,
        false, nullptr, 0, std::nullopt, mix, bad));
    assert(result == MA_INVALID_ARGS);
  }
  // Real callback accounting: natural completion must still yield a one-use
  // whole-timeline learning receipt and never expire a synthetic timer.
  ocf_engine e;
  ma_device fake{};
  fake.pUserData = &e;
  e.timeline = ocf::open_timeline_mix(&block, 1, result, nullptr, 0, 0, nullptr,
      false, nullptr, 0, std::nullopt, mix, fade);
  assert(e.timeline);
  e.timeline_length = frames;
  e.timeline_frames = 0;
  reset_clock(e, 0, 0);
  e.state = OCF_PLAYING;
  std::array<float, 256*2> output_frames{};
  for (unsigned i=0; e.state == OCF_PLAYING && i < 5000; ++i) {
    output(&fake, output_frames.data(), nullptr, 256);
    std::this_thread::sleep_for(std::chrono::milliseconds(1));
  }
  assert(e.state == OCF_IDLE && e.timeline_frames == frames);
  assert(ocf_take_whole_timeline_receipt(&e) && !ocf_take_whole_timeline_receipt(&e));
  std::cout << "Natural end fade: exact shared stereo PCM, existing capped fade, seek endpoint and completion receipt passed.\n";
}
