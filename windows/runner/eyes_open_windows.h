// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <flutter/flutter_engine.h>
#include <memory>

class EyesOpenWindows {
 public:
  explicit EyesOpenWindows(flutter::FlutterEngine* engine);
  ~EyesOpenWindows();

 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};
