// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <windows.h>

#include <string>
#include <utility>

namespace ocf {

// One versioned HKCU DWORD, independent of downloaded presets and rotation.
// The registry updates a single value atomically. No extra file, registry
// subtree backup, pack metadata, or user-controlled channel path is consulted.
class EyesOpenMotionChoiceStore final {
 public:
  explicit EyesOpenMotionChoiceStore(
      std::wstring subkey = L"Software\\OCF Project\\OCF Preview\\EyesOpen")
      : subkey_(std::move(subkey)) {}

  bool Accepted() const {
    DWORD value = 0;
    DWORD size = sizeof(value);
    return RegGetValueW(HKEY_CURRENT_USER, subkey_.c_str(), kValue,
                        RRF_RT_REG_DWORD | RRF_ZEROONFAILURE, nullptr,
                        &value, &size) == ERROR_SUCCESS
           && size == sizeof(value) && value == kAccepted;
  }

  bool Accept() const {
    if (Accepted()) return true;
    const DWORD value = kAccepted;
    const LSTATUS result = RegSetKeyValueW(HKEY_CURRENT_USER, subkey_.c_str(),
                                           kValue, REG_DWORD, &value, sizeof(value));
    // Do not grant an acknowledgement on any write or validation failure.
    return result == ERROR_SUCCESS && Accepted();
  }

 private:
  static constexpr wchar_t kValue[] = L"OriginalMotionAcknowledgedV1";
  static constexpr DWORD kAccepted = 1;
  const std::wstring subkey_;
};

}  // namespace ocf
