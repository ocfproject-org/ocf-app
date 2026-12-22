// SPDX-License-Identifier: Apache-2.0
#include "../labs_analysis_spectrum.hpp"

#include <cassert>
#include <chrono>
#include <cstdio>
#include <random>

namespace {
constexpr double tau = 6.2831853071795864769;
float tone(double time, double hz, double phase = 0, double gain = .2) {
  return static_cast<float>(gain * std::cos(tau * time * hz + phase));
}
using ocf::Stereo;
std::vector<Stereo> pair(unsigned rate, double left = 195.12, double right = 199.87) {
  std::vector<Stereo> x(4 * rate);
  for (unsigned i = 0; i < x.size(); ++i) {
    const auto t = static_cast<double>(i) / rate;
    x[i] = {tone(t, left, .8), tone(t, right, 2.1)};
  }
  return x;
}
}

int main() {
  ocf::LabsSpectrum model;
  for (const unsigned rate : {32000, 44100, 48000}) {
    auto x = pair(rate);
    auto evidence = model.measure(x.data(), x.size(), rate);
    assert(evidence.pair_count == 1 && !evidence.modulation_count && !evidence.ambiguous);
    assert(std::abs(evidence.pairs[0].right_hz - evidence.pairs[0].left_hz - 4.75) < .06);
    for (auto& frame : x) std::swap(frame.left, frame.right);
    evidence = model.measure(x.data(), x.size(), rate);
    assert(evidence.pair_count == 1 &&
        std::abs(evidence.pairs[0].right_hz - evidence.pairs[0].left_hz + 4.75) < .06);
  }

  constexpr unsigned rate = 48000;
  std::vector<Stereo> x(4 * rate);
  auto evidence = model.measure(x.data(), x.size(), rate);
  assert(!evidence.pair_count && !evidence.modulation_count && !evidence.ambiguous);
  std::mt19937 rng(8409);
  std::normal_distribution<float> noise(0, .025f);
  for (auto& frame : x) frame = {noise(rng), noise(rng)};
  evidence = model.measure(x.data(), x.size(), rate);
  assert(!evidence.pair_count && !evidence.modulation_count);

  for (unsigned i = 0; i < x.size(); ++i) {
    const auto t = static_cast<double>(i) / rate;
    x[i] = {tone(t, 223.7), tone(t, 223.7, tau / 2, .13)};
  }
  evidence = model.measure(x.data(), x.size(), rate);
  assert(!evidence.pair_count && !evidence.modulation_count);

  for (unsigned i = 0; i < x.size(); ++i) {
    const auto t = static_cast<double>(i) / rate;
    const auto am = tone(t, 262.12, .9) * (1 + .5 * std::cos(tau * 3.75 * t - 1.7));
    x[i] = {static_cast<float>(am), tone(t, 400.97)};
  }
  evidence = model.measure(x.data(), x.size(), rate);
  assert(evidence.modulation_count == 1);
  const auto am = evidence.modulation[0];
  assert(am.channel == 0 && std::abs(am.carrier_hz - 262.12) < .06);
  assert(std::abs(am.rate_hz - 3.75) < .06 && std::abs(am.depth - .5) < .04);
  for (unsigned i = 0; i < x.size(); ++i) {
    const auto t = static_cast<double>(i) / rate;
    x[i].left = tone(t, 262.12) + tone(t, 258.37, 0, .05f) - tone(t, 265.87, 0, .05f);
  }
  assert(!model.measure(x.data(), x.size(), rate).modulation_count);

  x = pair(rate);
  for (unsigned i = 0; i < x.size(); ++i) {
    const auto t = static_cast<double>(i) / rate;
    x[i].left += tone(t, 312.7);
    x[i].right += tone(t, 321.44);
  }
  assert(model.measure(x.data(), x.size(), rate).pair_count == 2);
  for (unsigned i = 0; i < x.size(); ++i)
    x[i].right += tone(static_cast<double>(i) / rate, 203.12, .4, .13);
  evidence = model.measure(x.data(), x.size(), rate);
  assert(evidence.ambiguous && evidence.pair_count == 1);
  assert(std::abs(evidence.pairs[0].right_hz - evidence.pairs[0].left_hz - 8.74) < .06);
  assert(!model.measure(x.data(), x.size() - 1, rate).pair_count);
  x[3].left = 1;
  assert(model.measure(x.data(), x.size(), rate).ambiguous);
  x[3].left = std::nanf("");
  assert(model.measure(x.data(), x.size(), rate).ambiguous);

  x = pair(rate);
  for (unsigned i = 0; i < x.size(); ++i) {
    const auto t = static_cast<double>(i) / rate;
    x[i].left += static_cast<float>(
        tone(t, 410.2, .6, .32) * (1 + .5 * std::cos(tau * 5.25 * t)));
  }
  std::array<double, 32> times{};
  for (auto& elapsed : times) {
    const auto start = std::chrono::steady_clock::now();
    const auto found = model.measure(x.data(), x.size(), rate);
    elapsed = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count();
    assert(found.pair_count == 1 && found.modulation_count == 1);
  }
  std::sort(times.begin(), times.end());
  std::printf("Native signed offsets, AM, ambiguity and negative controls passed; median %.2f ms / p95 %.2f ms\n",
              (times[15] + times[16]) / 2, times[30]);
}
