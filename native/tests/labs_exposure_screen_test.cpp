// SPDX-License-Identifier: Apache-2.0
#include "labs_exposure_screen.h"
#include <cassert>
#include <cstdint>

int main() {
  using Check = ocf::labs::exposure::Screen<4,4>;
  auto tint = [](unsigned r, unsigned g, unsigned b, unsigned lit) {
    Check::Frame frame{};
    for (unsigned i=0; i < lit; ++i) {
      frame[4*i] = r;
      frame[4*i+1] = g;
      frame[4*i+2] = b;
    }
    return frame;
  };
  Check steady;
  for (int i=0; i<90; ++i) steady.push(tint(255,0,0,16));
  assert(steady.summary.redStep == 0 && steady.summary.redFour == 0);
  Check white;
  for (int i=0; i<90; ++i) white.push(i/3%2 ? tint(255,255,255,8) : tint(0,0,0,16));
  assert(white.summary.generalStep == .5 && white.summary.generalFour == .5);
  assert(white.summary.redStep == 0 && white.summary.redFour == 0);
  Check red;
  for (int i=0; i<90; ++i) red.push(i/3%2 ? tint(255,0,0,16) : tint(0,0,255,16));
  assert(red.summary.redStep == 1 && red.summary.redFour == 1);
  Check slow;
  for (int i=0; i<180; ++i) slow.push(i/15%2 ? tint(255,255,255,16) : tint(0,0,0,16));
  assert(slow.summary.generalStep == 1 && slow.summary.generalFour == 0);
}
