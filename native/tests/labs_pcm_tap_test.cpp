// SPDX-License-Identifier: Apache-2.0
#include "../labs_pcm_tap.hpp"

#include <array>
#include <cassert>

int main() {
  ocf::LabsPcmTap tap;
  const std::array<ocf::Stereo, 3> source{{{.15f, -.27f}, {.3f, .4f}, {-.5f, .8f}}};
  std::array<float, 7> copied{};
  copied.back() = 99;
  tap.publish(source.data(), source.size());
  assert(tap.read(copied.data(), 3) == 0);
  tap.enable(true);
  assert(tap.read(copied.data(), 3) == 0);
  tap.publish(source.data(), source.size());
  assert(tap.read(copied.data(), 2) == 2);
  assert(copied[0] == .3f && copied[1] == .4f);
  assert(copied[2] == -.5f && copied[3] == .8f);
  assert(copied[4] == 0 && copied.back() == 99);
  tap.publish(source.data(), source.size());
  tap.enable(false);
  assert(tap.read(copied.data(), 3) == 0);
  tap.enable(true);
  assert(tap.read(copied.data(), 3) == 0);
  std::array<ocf::Stereo, 8192> overflowing{};
  overflowing.fill({.7f, -.7f});
  tap.publish(overflowing.data(), overflowing.size());
  assert(tap.read(copied.data(), 3) == 3);
  for (int i = 0; i < 6; i += 2) {
    assert(copied[i] == .7f && copied[i + 1] == -.7f);
  }
  assert(copied.back() == 99);
  assert(tap.read(copied.data(), 3) == 0);
}
