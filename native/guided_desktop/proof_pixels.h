// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <cstdint>
#include <cstddef>
#include <vector>
namespace ocf::guided {
// Bounded synthetic proof evidence, no image bytes leave the renderer.
struct ProofPixels {
  int64_t frames=0, changes=0, nonblack=0, samples=0, varied=0;
  uint32_t width=0,height=0;
  uint64_t fingerprint=0;
  void Observe(uint32_t w,uint32_t h,const std::vector<uint8_t>& rgba) {
    if(rgba.size()!=static_cast<std::size_t>(w)*h*4||!w||!h)return;
    uint64_t f=14695981039346656037ull;int64_t lit=0,n=0,v=0;
    uint32_t first=0;bool have=false;
    for(std::size_t i=0;i+3<rgba.size();i+=4){
      for(std::size_t j=0;j<4;j++){f^=rgba[i+j];f*=1099511628211ull;}
      if(i%64)continue;
      uint32_t rgb=(uint32_t(rgba[i])<<16)|(uint32_t(rgba[i+1])<<8)|rgba[i+2];
      if(!have){first=rgb;have=true;}
      n++;if(rgb!=first)v++;
      if(rgba[i+3]&&(rgba[i]>8||rgba[i+1]>8||rgba[i+2]>8))lit++;
    }
    if(frames&&f!=fingerprint)changes++;
    frames++;width=w;height=h;fingerprint=f;nonblack=lit;samples=n;varied=v;
  }
};
}
