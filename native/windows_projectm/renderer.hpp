// SPDX-License-Identifier: Apache-2.0
#pragma once
#include "pack.hpp"
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace ocf::windows_visualizer {
struct Frame {
  uint32_t width = 0, height = 0;
  uint64_t sequence = 0;
  std::vector<uint8_t> rgba; // top-down immutable Flutter RGBA8888
};
class Renderer final {
 public:
  Renderer();
  ~Renderer();
  Renderer(const Renderer&) = delete;
  Renderer& operator=(const Renderer&) = delete;
  // One actual ANGLE context, owned solely by the caller's render thread.
  bool Open(uint32_t width, uint32_t height, const std::string& preset);
  bool Select(const std::string& preset);
  bool Select(const PresetChoice& choice, bool animate);
  std::shared_ptr<const Frame> Render(const std::vector<float>& stereo);
  static bool VerifiedVersion();
 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};
}  // namespace ocf::windows_visualizer
