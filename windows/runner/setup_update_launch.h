// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <windows.h>
#include <shellapi.h>
#include <atomic>
#include <memory>
#include <string>
#include <thread>

namespace ocf::setup_update {
// One in-flight handoff. Shell extensions and normal trust prompts may wait.
// Never run them on Flutter's platform thread, nor report pending as success.
class SetupLaunch {
 public:
  bool Begin(HWND owner, const std::wstring& path) {
    if (status_ || !owner || !IsWindow(owner) || path.empty()) return false;
    auto status = std::make_shared<std::atomic<int>>(0);
    try {
      std::thread worker([status, owner, path] {
        const HRESULT apartment = CoInitializeEx(
            nullptr, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
        if (FAILED(apartment)) {
          status->store(-1);
          return;
        }
        SHELLEXECUTEINFOW exec{};
        exec.cbSize = sizeof(exec);
        // This one-shot STA has no message loop. Let the shell complete its
        // asynchronous launch work before this thread exits.
        exec.fMask = SEE_MASK_NOASYNC;
        // Keep default OS checks, UI and open verb. No runas, NOZONECHECKS,
        // warning suppression, command line, or alternate process launcher.
        exec.hwnd = owner;
        exec.lpVerb = L"open";
        exec.lpFile = path.c_str();
        exec.nShow = SW_SHOWNORMAL;
        const bool opened = ShellExecuteExW(&exec) != FALSE;
        CoUninitialize();
        status->store(opened ? 1 : -1);
      });
      worker.detach();
    } catch (...) {
      return false;
    }
    status_ = std::move(status);
    return true;
  }

  int Poll() {
    if (!status_) return -1;
    const int value = status_->load();
    if (value != 0) status_.reset();
    return value;
  }

 private:
  // Begin and Poll are serialized by the platform method-channel handler.
  std::shared_ptr<std::atomic<int>> status_;
};
}  // namespace ocf::setup_update
