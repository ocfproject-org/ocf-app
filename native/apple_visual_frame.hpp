// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <cstddef>
#include <cstdint>

namespace ocf::apple {

// GL reads bottom-up RGBA, while Flutter consumes top-down Core Video BGRA.
// The caller must supply separate allocations and hold the CVPixelBuffer lock.
inline bool copyVisualFrame(const std::uint8_t* src, std::size_t srcSize,
                            std::uint32_t width, std::uint32_t height,
                            std::uint8_t* dst, std::size_t dstStride,
                            std::size_t dstSize) noexcept {
  if (!src || !dst || src == dst || width == 0 || height == 0 ||
      width > 1080 || height > 1080) return false;
  const std::size_t row = width * 4u;
  if (srcSize != row * height || dstStride < row || dstSize < row ||
      (height > 1 && dstStride > (dstSize - row) / (height - 1))) return false;
  for (std::size_t y = 0; y < height; ++y) {
    const auto* in = src + (height - y - 1) * row;
    auto* out = dst + y * dstStride;
    for (std::size_t x = 0; x < row; x += 4) {
      out[x] = in[x + 2];
      out[x + 1] = in[x + 1];
      out[x + 2] = in[x];
      out[x + 3] = 255;
    }
  }
  return true;
}

}  // namespace ocf::apple
