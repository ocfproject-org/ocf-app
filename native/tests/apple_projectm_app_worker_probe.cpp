// SPDX-License-Identifier: Apache-2.0
// Uses the same renderer/PCM ABI as the real macOS Runner, not a second GL implementation.
#include "../apple_cgl_projectm.h"
#include "../apple_visual_frame.h"

#include <array>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <set>
#include <thread>

namespace {
void check(bool condition, const char* message) {
  if (!condition) {
    std::fprintf(stderr, "MACOS APP WORKER SMOKE FAILED: %s\n", message);
    std::exit(1);
  }
}
constexpr unsigned width = 160, height = 96;
constexpr std::size_t byteCount = width * height * 4u;
using Pixels = std::array<std::uint8_t, byteCount>;
}  // namespace

int main() {
  check(!ocf_macos_projectm_open(0, height, "square"), "zero width accepted");
  check(!ocf_macos_projectm_open(width, 1081, "square"), "unbounded height accepted");
  void* renderer = nullptr;
  // DispatchQueue may choose a different OS thread for each serial job.
  // Open, paint, and cleanup are each separate threads, never concurrent.
  std::thread opener([&] { renderer = ocf_macos_projectm_open(width, height, "square"); });
  opener.join();
  check(renderer, "real CGL renderer did not open");
  Pixels rgba{}, bgra{};
  std::array<float,1024> pcm{};
  std::set<std::uint64_t> hashes;
  unsigned colors = 0;
  std::thread painter([&] {
    check(!ocf_macos_projectm_select(renderer, "../invalid.milk"), "unknown key accepted");
    check(!ocf_macos_projectm_frame(renderer, nullptr, 512, rgba.data(), byteCount),
          "missing stereo accepted");
    check(!ocf_macos_projectm_frame(renderer, pcm.data(), 513, rgba.data(), byteCount),
          "unbounded stereo accepted");
    check(!ocf_macos_projectm_frame(renderer, nullptr, 0, rgba.data(), byteCount-4),
          "short image destination accepted");
    for (int frame=0; frame<48; ++frame) {
      for (int i=0; i<512; ++i) {
        const auto t = (frame*512+i)*0.037f;
        pcm[i*2]=0.33f*std::sin(t);
        pcm[i*2+1]=0.28f*std::sin(t*1.3f);
      }
      check(ocf_macos_projectm_frame(renderer, pcm.data(), 512, rgba.data(), byteCount),
            "runtime frame rejected after recovery");
      check(ocf_apple_copy_visual_frame(rgba.data(), byteCount, width, height,
                                       bgra.data(), width * 4u, byteCount), "Flutter frame conversion");
      unsigned tinted=0;
      std::uint64_t hash=14695981039346656037ull;
      for (std::size_t j=0; j<bgra.size(); j+=4) {
        tinted += bgra[j]!=bgra[j+1] || bgra[j]!=bgra[j+2];
        check(bgra[j+3]==255,"non-opaque Flutter frame");
        for (int c=0;c<3;++c) hash=(hash^bgra[j+c])*1099511628211ull;
      }
      colors += tinted>=80;
      hashes.insert(hash);
    }
    check(ocf_macos_projectm_select(renderer, "orbit"), "built-in switch failed");
    check(ocf_macos_projectm_frame(renderer, nullptr, 0, rgba.data(), byteCount),
          "paused preset preview failed");
  });
  painter.join();
  std::thread closer([&] { ocf_macos_projectm_close(renderer); });
  closer.join();
  check(colors>=40 && hashes.size()>=30, "expected animated final composite, not blank or intermediate FBO");
  std::printf("MACOS APP WORKER FBO: %u/48 colored, %zu distinct frames; serial thread handoff and close passed\n",
              colors, hashes.size());
}
