// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <flutter/method_channel.h>

#include "eyes_open_motion_choice_store.h"

class EyesOpenMotionChoiceChannel final {
 public:
  explicit EyesOpenMotionChoiceChannel(flutter::BinaryMessenger* messenger);
  ~EyesOpenMotionChoiceChannel();

 private:
  ocf::EyesOpenMotionChoiceStore store_;
  flutter::MethodChannel<flutter::EncodableValue> channel_;
};
