// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <windows.h>
#include <flutter/flutter_engine.h>
#include <memory>

namespace ocf::windows_visualizer {
class Bridge final {
 public:
  static constexpr UINT kRenderMessage = WM_APP + 0x321;
  static std::unique_ptr<Bridge> Attach(HWND window, flutter::FlutterEngine* engine) noexcept;
  ~Bridge();
  Bridge(const Bridge&) = delete;
  Bridge& operator=(const Bridge&) = delete;
  // Called only on the actual Flutter platform/window thread.
  void Drain(WPARAM generation) noexcept;
  void WindowState(UINT message, WPARAM value) noexcept;
 private:
  struct Impl;
  explicit Bridge(std::unique_ptr<Impl>);
  std::unique_ptr<Impl> impl_;
};
}  // namespace ocf::windows_visualizer
