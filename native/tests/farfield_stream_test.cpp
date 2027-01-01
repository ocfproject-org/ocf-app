// SPDX-License-Identifier: Apache-2.0
#ifdef NDEBUG
#undef NDEBUG
#endif
#include "../stream.hpp"
#include <cassert>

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
  }
}
