// SPDX-License-Identifier: Apache-2.0
#include "../timeline.hpp"

#include <cassert>
#include <iostream>

using namespace std::chrono_literals;
using ocf::Stereo;
using Stream = ocf::TimelineStream;
constexpr auto rate = Stream::rate;
constexpr double tau = 6.28318530717958647692;

static void read_exact(Stream& stream, Stereo* output, unsigned size) {
  for (unsigned waits = 0; size;) {
    const auto count = stream.read(output, size);
    assert(stream.error() == MA_SUCCESS);
    if (count) {
      waits = 0;
      output += count;
      size -= count;
    } else {
      assert(!stream.drained() && ++waits < 1000);
      std::this_thread::sleep_for(1ms);
    }
  }
}

int main(int argc, char** argv) {
  assert(argc == 3);
  // Non-zero bed, one voice, and an actual join during the signal.
  constexpr auto start = 2ull*rate + 83;
  constexpr auto word = start + 5*rate + 171;
  constexpr auto end = word + 30*rate;
  constexpr auto total = end + 97;
  constexpr auto split = start + 2*rate + 129;
  const ocf_timeline_voice voice{argv[1], rate + 59, .12f};
  const ocf_timeline_block blocks[]{
    {argv[1], split, &voice, 1, 1, .32f, 0, 0, 0},
    {argv[1], total - split, nullptr, 0, 1, .25f, 0, 0, 0},
  };
  const ocf_timeline_c1 c1{start, word};
  ma_result result{};
  auto baseline = Stream::open(blocks, 2, result);
  auto waking = Stream::open(blocks, 2, result, nullptr, 0, end, &c1);
  assert(baseline && waking);
  std::array<Stereo, 733> plain{}, mixed{};
  std::array<double, 2> sum{};
  constexpr int hz[2][3]{{483, 608, 632}, {467, 592, 568}};
  for (std::uint64_t position = 0; position < total;) {
    const auto count = static_cast<unsigned>(std::min<std::uint64_t>(plain.size(), total - position));
    read_exact(*baseline, plain.data(), count);
    read_exact(*waking, mixed.data(), count);
    for (unsigned i = 0; i < count; ++i) {
      const auto f = position + i;
      if (f <= start || f >= end - 1) {
        assert(mixed[i].left == plain[i].left && mixed[i].right == plain[i].right);
        continue;
      }
      const double phase = f - start;
      const double fade = std::min({1., phase / (4 * rate),
          (end - 1. - f) / (8 * rate)});
      const double env = std::pow(std::sin(tau * fade / 4), 2);
      const double gain = std::pow(10., -34. / 20) * std::sqrt(2. / 3) * env;
      const double diff[2]{mixed[i].left - plain[i].left, mixed[i].right - plain[i].right};
      for (int ch = 0; ch < 2; ++ch) {
        double target = 0.;
        for (auto freq : hz[ch]) target += gain * std::sin((tau * freq / rate) * phase);
        assert(std::abs(diff[ch] - target) < 2e-7);
        if (phase >= 5 * rate && phase < 6 * rate) sum[ch] += diff[ch] * diff[ch];
      }
    }
    position += count;
  }
  for (const auto power : sum)
    assert(std::abs(10 * std::log10(power / rate) + 34) < 0.0001);
  assert(!Stream::open(blocks, 2, result, nullptr, 0, end - 1, &c1));
  const ocf_timeline_c1 reversed{word, start};
  assert(!Stream::open(blocks, 2, result, nullptr, 0, 0, &reversed));
  const ocf_timeline_sweep overlap{argv[2], 0};
  assert(!Stream::open(blocks, 2, result, &overlap, 1, 0, &c1));
  std::cout << "C1 native: exact profile delta including both fades and stereo channels across "
            << total << " frames; -34 dBFS on both channels, unaffected off, exact tail, rejected cutoff and overlap.\n";
}
