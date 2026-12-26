// SPDX-License-Identifier: Apache-2.0
#include "../mixer.hpp"

#include <cassert>
#include <cmath>
#include <iostream>
#include <limits>

int main() {
  using namespace ocf;
  Mixer mix;
  std::array<Stereo, 8> result{}, left{}, right{}, speech{};
  left.fill({1, 0});
  right.fill({0, 1});
  speech.fill({1, 1});
  mix.master(1, 0);
  mix.gain(0, 1, 0);
  mix.transport().start(4);
  mix.render(result.data(), result.size(), {left.data(), right.data(), nullptr});
  for (int i = 0; i < 4; ++i) {
    assert(result[i].left == 1.f && result[i].right == 0);
  }
  for (int i = 4; i < 8; ++i) {
    assert(result[i].left == 0 && result[i].right == 0);
  }
  mix.transport().start();
  mix.gain(1, 1, 4);
  mix.render(result.data(), result.size(), {left.data(), right.data(), nullptr});
  for (int i = 0; i < 8; ++i) {
    const auto g = std::min(i + 1, 4) / 4.f;
    assert(std::fabs(result[i].left - 1.f / (1.f + g)) < 1e-6f);
    assert(std::fabs(result[i].right - g / (1.f + g)) < 1e-6f);
  }
  mix.gain(2, 1, 0);
  mix.gain(3, 1, 0);
  for (auto kind : {NoiseKind::white, NoiseKind::pink, NoiseKind::brown, NoiseKind::sweeping_pink}) {
    mix.noise(true, kind);
    bool varying = false;
    for (int block = 0; block < 100; ++block) {
      mix.render(result.data(), result.size(), {left.data(), right.data(), speech.data()});
      for (const auto frame : result) {
        assert(std::isfinite(frame.left) && std::isfinite(frame.right));
        assert(std::fabs(frame.left) < 1 && std::fabs(frame.right) < 1);
        varying |= frame.left != frame.right;
      }
    }
    assert(varying);
  }
  mix.transport().pause();
  mix.render(result.data(), result.size(), {left.data(), right.data(), speech.data()});
  for (const auto frame : result) assert(frame.left == 0 && frame.right == 0);
  // All lanes, including generated noise and a looping background, share
  // the absolute timer's callback budget, even if a block spans its end.
  mix.transport().start();
  mix.transport().sync_wall_budget(4, 2);
  mix.render(result.data(), result.size(), {left.data(), right.data(), speech.data()});
  assert(result[0].left != 0 || result[0].right != 0);
  for (int i = 3; i < 8; ++i)
    assert(result[i].left == 0 && result[i].right == 0);
  mix.transport().start();
  mix.transport().pause();
  mix.transport().sync_wall_budget(0, 0);
  mix.transport().resume();
  mix.render(result.data(), result.size(), {left.data(), right.data(), speech.data()});
  for (const auto frame : result) assert(frame.left == 0 && frame.right == 0);

  // Quick Play without a background has the same unity gain; a second
  // active source reserves headroom but keeps the selected stereo ratio.
  Mixer quick;
  quick.master(1.f, 0);
  quick.gain(0, 1.f, 0);
  left.fill({.99f, -.73f});
  right.fill({.99f, -.73f});
  quick.transport().start();
  quick.render(result.data(), result.size(), {left.data(), nullptr, nullptr});
  for (const auto frame : result)
    assert(frame.left == .99f && frame.right == -.73f);
  quick.gain(0, .4f, 0);
  quick.gain(1, .2f, 0);
  quick.render(result.data(), result.size(), {left.data(), right.data(), nullptr});
  for (const auto frame : result) {
    assert(std::fabs(frame.left - .99f * .6f) < 1e-6f);
    assert(std::fabs(frame.right + .73f * .6f) < 1e-6f);
  }
  quick.gain(0, 1.f, 0);
  quick.gain(1, 1.f, 0);
  quick.render(result.data(), result.size(), {left.data(), right.data(), nullptr});
  for (const auto frame : result)
    assert(frame.left == .99f && frame.right == -.73f);

  // Mixed Quick Play reserves the same headroom at every source level.
  // Compare exact deterministic stereo streams: the background cancels
  // independently when subtracting the reduced source output.
  for (const auto kind : {NoiseKind::white, NoiseKind::pink, NoiseKind::brown,
                          NoiseKind::sweeping_pink}) {
    Mixer prior, full, reduced, muted;
    for (auto* m : {&prior, &full, &reduced, &muted}) {
      m->master(1.f, 0);
      m->gain(0, 1.f, 0);
      m->gain(3, .8f, 0);
      m->noise(true, kind);
      m->transport().start();
    }
    full.reserve_quick_primary(true);
    reduced.reserve_quick_primary(true);
    muted.reserve_quick_primary(true);
    reduced.gain(0, .25f, 0);
    muted.gain(0, 0.f, 0);
    left.fill({.73f, -.41f});
    std::array<Stereo, 8> before{}, after{}, only_noise{};
    for (int block = 0; block < 500; ++block) {
      prior.render(before.data(), before.size(), {left.data(), nullptr, nullptr});
      full.render(result.data(), result.size(), {left.data(), nullptr, nullptr});
      reduced.render(after.data(), after.size(), {left.data(), nullptr, nullptr});
      muted.render(only_noise.data(), only_noise.size(), {left.data(), nullptr, nullptr});
      for (std::size_t i = 0; i < result.size(); ++i) {
        assert(before[i].left == result[i].left && before[i].right == result[i].right);
        assert(std::abs(after[i].left - only_noise[i].left - .25f * .73f / 1.8f) < 2e-7f);
        assert(std::abs(after[i].right - only_noise[i].right + .25f * .41f / 1.8f) < 2e-7f);
        assert(std::abs(result[i].left - only_noise[i].left - .73f / 1.8f) < 2e-7f);
        assert(std::abs(result[i].right - only_noise[i].right + .41f / 1.8f) < 2e-7f);
      }
    }
  }
  // A natural background file follows the very same independent semantics,
  // retaining the old initial mix and the master multiplier. A paused
  // clock stays paused while the source gain is retargeted.
  Mixer fixed;
  fixed.reserve_quick_primary(true);
  fixed.master(.5f, 0);
  fixed.gain(0, 1.f, 0);
  fixed.gain(1, .8f, 0);
  left.fill({.73f, -.41f});
  right.fill({.18f, .24f});
  fixed.transport().start();
  fixed.render(result.data(), result.size(), {left.data(), right.data(), nullptr});
  const auto frames_before = fixed.transport().frame();
  fixed.transport().pause();
  fixed.gain(0, .2f, 0);
  fixed.render(result.data(), result.size(), {left.data(), right.data(), nullptr});
  assert(fixed.transport().frame() == frames_before);
  for (const auto frame : result) assert(frame.left == 0.f && frame.right == 0.f);
  fixed.transport().resume();
  fixed.render(result.data(), result.size(), {left.data(), right.data(), nullptr});
  for (const auto frame : result) {
    assert(std::abs(frame.left - (.73f*.2f + .18f*.8f)*.5f/1.8f) < 1e-7f);
    assert(std::abs(frame.right - (-.41f*.2f + .24f*.8f)*.5f/1.8f) < 1e-7f);
  }

  // Natural ambience occupies lane 3 without sacrificing the three file
  // lanes; its independent gain and stereo balance remain intact.
  Mixer ambient;
  ambient.master(1.f, 0);
  ambient.gain(0, .2f, 0);
  ambient.gain(1, .2f, 0);
  ambient.gain(2, .2f, 0);
  ambient.gain(3, .5f, 0);
  left.fill({.5f, 0.f}); right.fill({0.f, .5f}); speech.fill({.1f, .1f});
  std::array<Stereo, 8> rain; rain.fill({.2f, -.1f});
  ambient.transport().start();
  ambient.render(result.data(), result.size(), {left.data(), right.data(), speech.data()}, rain.data());
  for (const auto frame : result) {
    assert(std::abs(frame.left - .22f) < 1e-6f);
    assert(std::abs(frame.right - .07f) < 1e-6f);
  }
  ambient.gain(3, 0.f, 0);
  ambient.render(result.data(), result.size(), {left.data(), right.data(), speech.data()}, rain.data());
  for (const auto frame : result)
    assert(std::abs(frame.left - .12f) < 1e-6f && std::abs(frame.right - .12f) < 1e-6f);
  // Sweep is exactly the existing independently seeded pink filters followed
  // by slow, complementary gains on the noise lane only. An asymmetric
  // simultaneous bed must retain its stereo values, and a paused callback
  // must not advance either the pink filter or pan phase.
  Mixer sweeping;
  sweeping.master(1.f, 0);
  sweeping.gain(0, .4f, 0);
  sweeping.gain(3, .35f, 0);
  sweeping.noise(true, NoiseKind::sweeping_pink);
  sweeping.transport().start();
  Noise pink_left(0xd8372309), pink_right(0x74a2bf19);
  left.fill({.7f, -.45f});
  constexpr std::uint64_t period = 960000;
  std::array<double, 2> power_left{}, power_right{};
  for (std::uint64_t frame = 0; frame < period; frame += result.size()) {
    if (frame == 7 * 48000) {
      sweeping.transport().pause();
      for (int i = 0; i < 9; ++i) {
        sweeping.render(result.data(), result.size(), {left.data(), nullptr, nullptr});
        for (const auto f : result) assert(f.left == 0 && f.right == 0);
      }
      assert(sweeping.transport().frame() == frame);
      sweeping.transport().resume();
    }
    sweeping.render(result.data(), result.size(), {left.data(), nullptr, nullptr});
    for (std::size_t i = 0; i < result.size(); ++i) {
      const auto pos = frame + i;
      const auto phase = 6.2831853071795864769 * static_cast<double>(pos) / period;
      const auto p = .84 * std::sin(phase);
      const auto nl = pink_left.sample(NoiseKind::pink) * std::sqrt((1-p)/2) * .35;
      const auto nr = pink_right.sample(NoiseKind::pink) * std::sqrt((1+p)/2) * .35;
      const auto f = result[i];
      assert(std::abs(f.left - (.7f * .4f + nl)) < 2e-7);
      assert(std::abs(f.right - (-.45f * .4f + nr)) < 2e-7);
      assert(std::abs(f.left) < 1.f && std::abs(f.right) < 1.f);
      const auto slot = pos >= 4*48000 && pos < 6*48000 ? 0 :
                        pos >= 14*48000 && pos < 16*48000 ? 1 : -1;
      if (slot != -1) {
        power_left[slot] += nl * nl;
        power_right[slot] += nr * nr;
      }
    }
  }
  assert(power_right[0] > 4 * power_left[0]);
  assert(power_left[1] > 4 * power_right[1]);
  assert(sweeping.transport().frame() == period);
  // Full recordings should retain decoded samples at 100%, including
  // asymmetric channels and nearly full-scale peaks.
  Mixer original;
  left.fill({.99f, -.73f});
  original.master(1, 0);
  original.transport().start();
  original.render_recording(result.data(), result.size(), left.data());
  for (const auto frame : result)
    assert(frame.left == .99f && frame.right == -.73f);
  original.master(.4f, 0);
  original.render_recording(result.data(), result.size(), left.data());
  for (const auto frame : result)
    assert(frame.left == .99f * .4f && frame.right == -.73f * .4f);
  original.master(0, 0);
  original.render_recording(result.data(), result.size(), left.data());
  for (const auto frame : result) assert(frame.left == 0 && frame.right == 0);
  original.master(1, 4);
  original.transport().start(6, 2);
  original.render_recording(result.data(), result.size(), left.data());
  assert(result[0].left > 0 && result[0].left < result[1].left);
  assert(result[3].left == .99f);
  assert(result[4].left > result[5].left && result[5].left >= 0);
  for (int i = 6; i < 8; ++i)
    assert(result[i].left == 0 && result[i].right == 0);
  original.transport().start();
  left.fill({2, std::numeric_limits<float>::quiet_NaN()});
  original.render_recording(result.data(), result.size(), left.data());
  for (const auto frame : result) assert(frame.left == 1 && frame.right == 0);
  original.render_recording(result.data(), result.size(), nullptr);
  for (const auto frame : result) assert(frame.left == 0 && frame.right == 0);

  std::cout << "Mixer stereo, headroom, ramp, noise and cutoff passed\n";
}
