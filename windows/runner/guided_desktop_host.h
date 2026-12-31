// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <flutter/flutter_engine.h>
#include <memory>
namespace ocf::guided {
class WindowsHost {
 public:
  WindowsHost();
  ~WindowsHost();
  bool Attach(flutter::FlutterEngine* engine);
 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};
}  // namespace ocf::guided
