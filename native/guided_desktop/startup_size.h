// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <algorithm>
#include <cstdint>
#include <utility>
namespace ocf::guided {
// Bootstrap at the already qualified renderer size. Preserve aspect ratio,
// then use the full requested native size once the document reports ready.
inline std::pair<uint32_t,uint32_t> StartupSize(uint32_t w,uint32_t h) {
  if(w<=640&&h<=360)return {w,h};
  if(uint64_t(w)*360>=uint64_t(h)*640)
    return {640,std::max(2u,uint32_t((uint64_t(h)*640+w/2)/w))};
  return {std::max(2u,uint32_t((uint64_t(w)*360+h/2)/h)),360};
}
}
