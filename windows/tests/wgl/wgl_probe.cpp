// SPDX-License-Identifier: Apache-2.0
#include "../../runner/eyes_open_wgl_surface.h"

#include <array>
#include <iostream>
#include <vector>

int main() {
  constexpr int kWidth = 256;
  constexpr int kHeight = 144;
  ocf::WindowsEyesOpenWglSurface surface;
  if (!surface.Open(kWidth, kHeight, "square")) {
    if (const auto* unavailable = surface.Unavailable()) {
      std::cout << "WGL_UNAVAILABLE: " << unavailable << '\n';
      return 77;
    }
    std::cerr << "Unexpected WGL/projectM initialization failure\n";
    return 1;
  }
  std::array<float, 1024> pcm{};
  std::vector<uint8_t> frame(kWidth * kHeight * 4), prior;
  bool color_seen = false, changed = false;
  for (size_t i = 0; i < 24; ++i) {
    for (size_t sample = 0; sample < pcm.size(); ++sample) {
      pcm[sample] = (sample + i) % 16 < 8 ? 0.06f : -0.06f;
    }
    if (!surface.Frame(kWidth, kHeight, pcm.data(), 512, frame.data())) {
      std::cerr << "WGL final composite readback failed\n";
      return 2;
    }
    for (size_t j = 0; j < frame.size(); j += 4) {
      if (frame[j] != frame[j + 1] || frame[j + 1] != frame[j + 2]) {
        color_seen = true;
        break;
      }
    }
    changed = changed || (!prior.empty() && prior != frame);
    prior = frame;
    Sleep(33);
  }
  if (!(color_seen && changed)) {
    std::cerr << "Built-in Drifting Squares composite did not visibly animate\n";
    return 3;
  }
  std::cout << "WGL_RENDERED: colored, changing built-in preset composites\n";
  return 0;
}
