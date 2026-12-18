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
    assert(result[i].left == Mixer::lane_headroom && result[i].right == 0);
  }
  for (int i = 4; i < 8; ++i) {
    assert(result[i].left == 0 && result[i].right == 0);
  }
  mix.transport().start();
  mix.gain(1, 1, 4);
  mix.render(result.data(), result.size(), {left.data(), right.data(), nullptr});
  for (int i = 0; i < 8; ++i) {
    assert(result[i].left == Mixer::lane_headroom);
    assert(std::fabs(result[i].right - Mixer::lane_headroom *
                     std::min(i + 1, 4) / 4) < 1e-6f);
  }
  mix.gain(2, 1, 0);
  mix.gain(3, 1, 0);
  for (auto kind : {NoiseKind::white, NoiseKind::pink, NoiseKind::brown}) {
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
