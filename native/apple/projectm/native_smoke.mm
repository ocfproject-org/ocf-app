// SPDX-License-Identifier: Apache-2.0
#import "OcfMacProjectMRenderer.h"
#include <array>
#include <cmath>
#include <cstdio>
#include <cstdlib>

// Native proof uses generated synthetic stereo only; actual Flutter and
// physical hardware gates remain independent.
static void require(bool value, const char* reason) {
  if (!value) { std::fprintf(stderr, "%s\n", reason); std::exit(1); }
}

static uint64_t witness(CVPixelBufferRef buffer) {
  require(buffer != nullptr, "missing pixel buffer");
  require(CVPixelBufferGetWidth(buffer) == 256 && CVPixelBufferGetHeight(buffer) == 192,
          "wrong dimensions");
  require(CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_32BGRA, "wrong format");
  require(CVPixelBufferLockBaseAddress(buffer, kCVPixelBufferLock_ReadOnly) == kCVReturnSuccess,
          "pixel lock failed");
  auto* bytes = static_cast<const uint8_t*>(CVPixelBufferGetBaseAddress(buffer));
  auto stride = CVPixelBufferGetBytesPerRow(buffer);
  uint64_t hash = 1469598103934665603ULL;
  size_t differing = 0;
  for (size_t y = 0; y < 192; ++y)
    for (size_t x = 0; x < 256; ++x) {
      auto* pixel = bytes + y*stride + x*4;
      if (pixel[0] != bytes[0] || pixel[1] != bytes[1] || pixel[2] != bytes[2]) ++differing;
      require(pixel[3] == 255, "nonopaque frame");
      for (unsigned c = 0; c < 3; ++c) hash = (hash ^ pixel[c]) * 1099511628211ULL;
    }
  CVPixelBufferUnlockBaseAddress(buffer, kCVPixelBufferLock_ReadOnly);
  require(differing > 100, "non-varying renderer output");
  return hash;
}

int main() {
  @autoreleasepool {
    auto* renderer = [[OcfMacProjectMRenderer alloc] initWithWidth:256 height:192 preset:@"square"];
    require(renderer != nil, "native renderer failed to open");
    require(![renderer selectPreset:@"not-a-preset" animate:NO], "unknown preset accepted");
    std::array<float, 1024> pcm{};
    auto first = [renderer copyPixelBuffer];
    const auto start = witness(first);
    for (int preset = 0; preset < 2; ++preset) {
      require([renderer selectPreset:preset ? @"ribbons" : @"orbit" animate:NO], "preset selection failed");
      for (int i = 0; i < 8; ++i) {
        for (unsigned f = 0; f < 512; ++f) {
          pcm[f*2] = std::sin((f + i*512) * 0.049f);
          pcm[f*2+1] = std::sin((f + i*512) * 0.069f);
        }
        require([renderer renderPCM:[NSData dataWithBytes:pcm.data() length:sizeof(pcm)]] == 1,
                "synthetic stereo render failed");
      }
    }
    auto last = [renderer copyPixelBuffer];
    require(witness(last) != start, "preset output did not change");
    require(witness(first) == start, "retained earlier pixel buffer mutated");
    CVPixelBufferRelease(first);
    CVPixelBufferRelease(last);
    pcm[0] = NAN;
    require([renderer renderPCM:[NSData dataWithBytes:pcm.data() length:sizeof(pcm)]] == -1, "nonfinite audio accepted");
    [renderer close];
    require([renderer copyPixelBuffer] == nullptr, "close retained frame");
    require([renderer renderPCM:nil] == -1, "closed renderer accepted work");
    [renderer close];
  }
  std::puts("mac native ProjectM built-in presets, actual synthetic stereo, immutable frame, close PASS");
}
