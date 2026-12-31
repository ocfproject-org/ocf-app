// SPDX-License-Identifier: Apache-2.0
#include "proof_pixels.h"
#include <cassert>
int main(){
  ocf::guided::ProofPixels p;
  std::vector<uint8_t> rgba(8*8*4);
  p.Observe(0,8,rgba); assert(p.frames==0);
  p.Observe(8,8,rgba); assert(p.samples==4&&p.nonblack==0&&p.varied==0);
  rgba[64]=255;rgba[67]=255;
  p.Observe(8,8,rgba);assert(p.frames==2&&p.changes==1&&p.nonblack==1&&p.varied==1);
  p.Observe(8,8,rgba);assert(p.frames==3&&p.changes==1);
}
