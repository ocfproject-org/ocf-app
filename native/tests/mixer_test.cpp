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
  std::cout << "Mixer stereo, headroom, ramp, noise and cutoff passed\n";
}
