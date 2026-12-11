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
  };
  run(false, false);
  run(true, false);
  run(false, true);
}
