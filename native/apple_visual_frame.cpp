// SPDX-License-Identifier: Apache-2.0
#include "apple_visual_frame.h"
#include "apple_visual_frame.hpp"

extern "C" int ocf_apple_copy_visual_frame(
    const std::uint8_t* src, std::size_t srcSize, std::uint32_t width,
    std::uint32_t height, std::uint8_t* dst, std::size_t dstStride,
    std::size_t dstSize) {
  return ocf::apple::copyVisualFrame(src, srcSize, width, height, dst, dstStride,
                                     dstSize) ? 1 : 0;
}
