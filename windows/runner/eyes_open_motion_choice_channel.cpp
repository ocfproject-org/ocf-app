// SPDX-License-Identifier: Apache-2.0
#include "eyes_open_motion_choice_channel.h"

#include <flutter/standard_method_codec.h>

EyesOpenMotionChoiceChannel::EyesOpenMotionChoiceChannel(
    flutter::BinaryMessenger* messenger)
    : channel_(messenger, "org.ocfproject.ocf.labs/original-motion",
               &flutter::StandardMethodCodec::GetInstance()) {
  channel_.SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() == "accepted") {
      result->Success(flutter::EncodableValue(store_.Accepted()));
    } else if (call.method_name() == "accept") {
      if (store_.Accept()) {
        result->Success();
      } else {
        result->Error("motion_choice_not_saved");
      }
    } else {
      result->NotImplemented();
    }
  });
}

EyesOpenMotionChoiceChannel::~EyesOpenMotionChoiceChannel() {
  channel_.SetMethodCallHandler(nullptr);
}
