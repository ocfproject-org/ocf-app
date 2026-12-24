// SPDX-License-Identifier: Apache-2.0
// Exercise production output accounting without an OS audio device.
#include "../engine.cpp"

#include <cassert>
#include <string>

int main(int argc, char** argv) {
  assert(argc == 2);
  const auto bed = std::string(argv[1]) + "/receipt.wav";
  ma_encoder enc{};
  const auto config = ma_encoder_config_init(ma_encoding_format_wav, ma_format_f32, 2, 48000);
  assert(ocf::open_encoder(bed.c_str(), &config, &enc) == MA_SUCCESS);
  std::array<ocf::Stereo, 4096> pcm{};
  pcm.fill({.6f, -.2f});
  ma_uint64 written = 0;
  assert(ma_encoder_write_pcm_frames(&enc, pcm.data(), pcm.size(), &written) == MA_SUCCESS);
  assert(written == pcm.size());
  ma_encoder_uninit(&enc);
  const ocf_timeline_block block{bed.c_str(), 4096, nullptr, 0, 0, 1};

  auto run = [&](bool skip, bool stop) {
    ocf_engine e;
    ma_device fake{};
    fake.pUserData = &e;
    ma_result result = MA_SUCCESS;
    e.timeline = ocf::TimelineStream::open(&block, 1, result);
    assert(e.timeline && result == MA_SUCCESS);
    if (skip) {
      e.timeline = ocf::TimelineStream::reopen(e.timeline->plan(), 1024, result);
      assert(e.timeline && result == MA_SUCCESS);
    }
    e.timeline_length = 4096;
    e.timeline_frames = skip ? 1024 : 0;
    reset_clock(e, 0, 0);
    e.state = OCF_PLAYING;
    e.output_drain_ms = 100;
    std::array<float, 128 * 2> out{};
    for (unsigned i = 0; e.state == OCF_PLAYING && i < 1000; ++i) {
      output(&fake, out.data(), nullptr, 128);
      if (stop && e.timeline_frames > 0) {
        assert(!ocf_take_whole_timeline_receipt(&e));
        close_device(e);
        assert(!ocf_take_whole_timeline_receipt(&e));
        return;
      }
      std::this_thread::sleep_for(std::chrono::milliseconds(1));
    }
    assert(!stop && e.state == OCF_IDLE);
    assert(ocf_take_whole_timeline_receipt(&e) == !skip);
    assert(!ocf_take_whole_timeline_receipt(&e));
    const auto drain = e.drain_until_ms.load();
    assert(drain > 0);
    out.fill(1.f);
    output(&fake, out.data(), nullptr, 128);
    assert(std::all_of(out.begin(), out.end(), [](float x) { return x == 0; }));
    assert(e.drain_until_ms == drain && !ocf_take_whole_timeline_receipt(&e));
  };
  run(false, false);
  run(true, false);
  run(false, true);

  // The callback consumes the precise final fade even though the logical
  // state becomes terminal before hardware finishes its queued buffer.
  ma_device descriptor{};
  descriptor.playback.internalSampleRate = 48000;
  descriptor.playback.internalPeriodSizeInFrames = 1200;
  descriptor.playback.internalPeriods = 2;
  assert(drain_budget_ms(descriptor) == 100);
  descriptor.playback.internalPeriodSizeInFrames = 2400;
  assert(drain_budget_ms(descriptor) == 200);
  descriptor.playback.internalPeriodSizeInFrames = 480000;
  assert(drain_budget_ms(descriptor) == 2000);
  descriptor.playback.internalSampleRate = 0;
  assert(drain_budget_ms(descriptor) == 100);

  {
    ocf_engine e;
    ma_device fake{};
    fake.pUserData = &e;
    ma_result result = MA_SUCCESS;
    e.timeline = ocf::TimelineStream::open(&block, 1, result);
    assert(e.timeline && result == MA_SUCCESS);
    e.timeline_length = 4096;
    e.timeline_frames = 0;
    e.output_drain_ms = 100;
    e.master = 1.f;
    constexpr unsigned cutoff = 2048;
    constexpr unsigned fade = 512;
    auto reference = ocf::TimelineStream::open(&block, 1, result);
    assert(reference && result == MA_SUCCESS);
    std::array<ocf::Stereo, cutoff> expected{};
    assert(reference->read(expected.data(), cutoff) == cutoff);
    assert(std::abs(expected[cutoff-2].left) > .01f);
    reset_clock(e, static_cast<double>(cutoff) / rate, static_cast<double>(fade) / rate);
    e.state = OCF_PLAYING;
    std::array<ocf::Stereo, cutoff + 128> out{};
    const auto before = steady_now_ms();
    output(&fake, out.data(), nullptr, out.size());
    assert(e.state == OCF_EXPIRED);
    assert(e.timeline_frames == cutoff && e.remaining == 0);
    assert(!ocf_take_whole_timeline_receipt(&e));
    for (unsigned i = 0; i < cutoff; ++i) {
      const auto master_gain = std::min(1.f, static_cast<float>(i + 1) / ramp);
      const auto timer_gain = std::min(1.f, static_cast<float>(cutoff - i - 1) / fade);
      assert(std::abs(out[i].left - expected[i].left * master_gain * timer_gain) < .0001f);
      assert(std::abs(out[i].right - expected[i].right * master_gain * timer_gain) < .0001f);
    }
    for (unsigned i = cutoff; i < out.size(); ++i)
      assert(out[i].left == 0.f && out[i].right == 0.f);

    const auto drain = e.drain_until_ms.load();
    assert(drain >= before + e.output_drain_ms);
    out.fill({1.f, 1.f});
    output(&fake, out.data(), nullptr, out.size());
    for (const auto& frame : out) assert(frame.left == 0.f && frame.right == 0.f);
    assert(e.timeline_frames == cutoff && e.remaining == 0 && e.state == OCF_EXPIRED);
    assert(e.drain_until_ms == drain && !ocf_take_whole_timeline_receipt(&e));
    assert(ocf_stop(&e) == 0);
    assert(e.drain_until_ms == 0 && e.output_drain_ms == 0 && e.state == OCF_IDLE);
  }
  {
    ocf_engine e;
    ma_device fake{};
    fake.pUserData = &e;
    e.output_drain_ms = 100;
    reset_clock(e, 1., .1);
    e.state = OCF_PLAYING;
    e.wall_deadline_ms = wall_now_ms() - 1;
    std::array<float, 128 * 2> out;
    out.fill(1.f);
    output(&fake, out.data(), nullptr, 128);
    assert(e.state == OCF_EXPIRED && e.drain_until_ms == 0);
    assert(e.remaining == 0 && std::all_of(out.begin(), out.end(),
           [](float x) { return x == 0; }));
  }
}
