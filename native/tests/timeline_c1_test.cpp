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
  // A two-second tail keeps the same smooth overlay inside the last block.
  constexpr auto short_end = split + 2 * rate + 105;
  constexpr auto short_start = short_end - 2 * rate;
  const ocf_timeline_c1_window short_window{short_start, short_end};
  auto dry = Stream::open(blocks, 2, result, nullptr, 0, short_end);
  auto short_waking = Stream::open(blocks, 2, result, nullptr, 0, short_end,
      nullptr, false, false, false, false, &short_window);
  assert(dry && short_waking);
  assert(!Stream::open(blocks, 2, result, nullptr, 0, short_end - 1,
      nullptr, false, false, false, false, &short_window));
  double short_power = 0.;
  for (uint64_t position = 0; position < short_end;) {
    const auto count = static_cast<unsigned>(
        std::min<std::uint64_t>(plain.size(), short_end - position));
    read_exact(*dry, plain.data(), count);
    read_exact(*short_waking, mixed.data(), count);
    for (unsigned i = 0; i < count; ++i) {
      const auto frame = position + i;
      const auto dl = mixed[i].left - plain[i].left;
      const auto dr = mixed[i].right - plain[i].right;
      if (frame <= short_start || frame == short_end - 1) {
        assert(dl == 0 && dr == 0);
      } else {
        const auto phase = frame - short_start;
        const auto fraction = std::min({1., phase / double((2 * rate) / 3),
            (short_end - 1. - frame) / rate});
        const auto gain = std::pow(10., -34. / 20) * std::sqrt(2. / 3) *
            std::pow(std::sin(tau * fraction / 4), 2);
        const double delta[]{dl, dr};
        for (int ch = 0; ch < 2; ++ch) {
          double target = 0.;
          for (auto freq : hz[ch]) target += gain * std::sin((tau * freq / rate) * phase);
          assert(std::abs(delta[ch] - target) < 2e-7);
        }
        short_power += dl * dl + dr * dr;
      }
    }
    position += count;
  }
  assert(short_power > 1);
  // Two independent windows on consecutive blocks. Exact dry audio
  // between windows and after the last one; seeking must not change cue phase.
  const ocf_timeline_c1_window windows[]{{split - 2 * rate, split}, short_window};
  auto multi = Stream::open(blocks, 2, result, nullptr, 0, short_end + rate,
      nullptr, false, false, false, false, windows, 2);
  auto multi_dry = Stream::open(blocks, 2, result, nullptr, 0, short_end + rate);
  assert(multi && multi_dry && multi->length() == short_end + rate);
  auto sought = Stream::reopen(multi->plan(), windows[1].start_frame + rate, result);
  assert(sought);
  Stereo at_seek{};
  read_exact(*sought, &at_seek, 1);
  std::array<double,2> powers{};
  for (uint64_t pos = 0; pos < multi->length();) {
    const auto count = static_cast<unsigned>(std::min<uint64_t>(plain.size(), multi->length() - pos));
    read_exact(*multi_dry, plain.data(), count);
    read_exact(*multi, mixed.data(), count);
    for (unsigned i = 0; i < count; ++i) {
      const auto frame = pos + i;
      const auto dl = mixed[i].left - plain[i].left;
      const auto dr = mixed[i].right - plain[i].right;
      int window_index = -1;
      for (int j = 0; j < 2; ++j)
        if (frame > windows[j].start_frame && frame < windows[j].end_frame - 1)
          window_index = j;
      if (window_index < 0) assert(dl == 0 && dr == 0);
      else powers[window_index] += dl * dl + dr * dr;
      if (frame == windows[1].start_frame + rate) {
        assert(mixed[i].left == at_seek.left && mixed[i].right == at_seek.right);
      }
    }
    pos += count;
  }
  assert(powers[0] > 0.1 && powers[1] > 0.1);
  const ocf_timeline_c1_window overlapping[]{windows[0], {split - 1, short_end}};
  assert(!Stream::open(blocks, 2, result, nullptr, 0, 0, nullptr, false, false,
      false, false, overlapping, 2));
  assert(!Stream::open(blocks, 2, result, nullptr, 0, 0, nullptr, false, false,
      false, false, windows, Stream::block_limit + 2));
  std::cout << "C1 native: two independent windows and seek parity.\n";
  std::cout << "C1 native: two-second custom tail stayed within its bounds and faded to silence.\n";
  std::cout << "C1 native: exact profile delta including both fades and stereo channels across "
            << total << " frames; -34 dBFS on both channels, unaffected off, exact tail, rejected cutoff and overlap.\n";
}
