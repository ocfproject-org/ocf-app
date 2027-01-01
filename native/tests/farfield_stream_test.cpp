// SPDX-License-Identifier: Apache-2.0
#ifdef NDEBUG
#undef NDEBUG
#endif
#include "../stream.hpp"
#include <cassert>

// Consume faster than the device clock to exercise the actual 20-minute
// boundary without waiting for wall time or storing a full session.
static void check_hold(bool repeat) {
  constexpr std::size_t end = 1200ull * 48000;
  ma_result result{};
  auto stream = ocf::PcmStream::open_farfield("focus-10", repeat, 48000, result);
  assert(stream && result == MA_SUCCESS);
  std::size_t frames = 0;
  ocf::Stereo buf[4096];
  bool audible_after_hold = false;
  while (!stream->drained() && frames < end + 48000) {
    const auto n = stream->read(buf, 4096);
    if (!n) std::this_thread::sleep_for(std::chrono::microseconds(250));
    for (std::size_t i = 0; i < n; ++i) {
      assert(std::abs(buf[i].left) <= .50001f && std::abs(buf[i].right) <= .50001f);
      if (frames + i >= end) audible_after_hold |= std::abs(buf[i].left) > 1e-6f;
    }
    frames += n;
  }
  assert(stream->failure() == MA_SUCCESS);
  if (repeat) {
    assert(audible_after_hold && !stream->drained());
  } else {
    assert(frames == end && stream->drained());
  }
}

int main() {
  constexpr auto id = "focus-10";
  ma_result status{};
  assert(!ocf::PcmStream::open_farfield(id, true, 44100, status));
  assert(status != MA_SUCCESS);
  for (auto key : ocf::farfield_ids) {
    auto stream = ocf::PcmStream::open_farfield(key, false, 48000, status);
    assert(stream && status == MA_SUCCESS);
    ocf::Stereo frames[128];
    assert(stream->read(frames, 128) == 128);
  }
  const auto plan = ocf::farfield_plan(id);
  for (bool repeat : {false, true}) {
    auto stream = ocf::PcmStream::open_farfield(id, repeat, 48000, status);
    assert(stream && status == MA_SUCCESS);
    auto* reference = ff_open_bed(plan.data, plan.size, 0);
    assert(reference);
    std::array<ocf::Stereo, 317> output{};
    std::array<float, 2 * output.size()> raw{};
    std::size_t count = 0;
    bool audible = false;
    // Cross both the prebuffer and a full queue wrap using irregular reads.
    for (int spin = 0; spin < 3000 && count < 48000; ++spin) {
      const auto n = stream->read(output.data(), output.size());
      if (!n) {
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
        continue;
      }
      assert(ff_read_f32(reference, raw.data(), n) == n);
      for (std::size_t i = 0; i < n; ++i) {
        const float l = raw[2*i], r = raw[2*i+1];
        const float div = std::max(5.f, 2 * std::max(std::abs(l), std::abs(r)));
        assert(std::abs(output[i].left - l/div) < 1e-6f);
        assert(std::abs(output[i].right - r/div) < 1e-6f);
        audible |= std::abs(output[i].left) > 1e-6f;
      }
      count += n;
    }
    assert(count >= 48000 && audible && !stream->drained());
    assert(stream->failure() == MA_SUCCESS);
    ff_close(reference);
    stream.reset();
    check_hold(repeat);
  }
}
