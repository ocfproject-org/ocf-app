// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <cstring>

namespace ocf::apple::projectm {
constexpr size_t maxDimension = 1080;
constexpr size_t maxStereoFrames = 512;

struct Pcm {
  std::array<float, maxStereoFrames * 2> samples{};
  unsigned frames = 0;
  bool copy(const void* bytes, size_t count) {
    frames = 0;
    if (count > sizeof(samples) || count % (2 * sizeof(float)) ||
        (count && !bytes)) return false;
    if (count) std::memcpy(samples.data(), bytes, count);
    for (size_t i = 0; i < count / sizeof(float); ++i)
      if (!std::isfinite(samples[i])) return false;
    frames = static_cast<unsigned>(count / (2 * sizeof(float)));
    return true;
  }
};

inline bool validDimensions(size_t width, size_t height) {
  return width && height && width <= maxDimension && height <= maxDimension;
}

// GL readback is bottom-up packed RGBA; Flutter's Apple texture is native
// top-down BGRA. Never expose uninitialized row padding or input alpha.
inline bool toBgra(const uint8_t* source, size_t sourceSize,
                   uint8_t* dest, size_t destSize, size_t stride,
                   size_t width, size_t height) {
  if (!source || !dest || !validDimensions(width, height)) return false;
  const auto row = width * 4;
  if (sourceSize != row * height || stride < row ||
      stride > destSize / height) return false;
  for (size_t y = 0; y < height; ++y) {
    const auto* src = source + (height - y - 1) * row;
    auto* out = dest + y * stride;
    for (size_t x = 0; x < width; ++x) {
      out[4*x] = src[4*x+2]; out[4*x+1] = src[4*x+1];
      out[4*x+2] = src[4*x]; out[4*x+3] = 255;
    }
    std::memset(out + row, 0, stride - row);
  }
  return true;
}
}  // namespace ocf::apple::projectm
