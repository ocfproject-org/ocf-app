// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <windows.h>
#include <shellapi.h>
#include <atomic>
#include <memory>
#include <string>
#include <thread>
#ifdef OCF_SETUP_REHEARSAL_TRACE
#include <cstdio>
#endif

namespace ocf::setup_update {
// One in-flight handoff. Shell extensions and normal trust prompts may wait.
// Never run them on Flutter's platform thread, nor report pending as success.
#ifdef OCF_SETUP_REHEARSAL_TRACE
// Test-only evidence from the actual worker. No shell/policy changes; no
// paths, account identities, filenames or user data in the trace.
inline void TraceSetupLaunch(const char* stage, unsigned long value = 0) {
  wchar_t fixture[2]{};
  if (GetEnvironmentVariableW(L"OCF_WINDOWS_SETUP_FIXTURE_ROOT", fixture, 2) == 0)
    return;
  wchar_t local[MAX_PATH]{};
  const DWORD length = GetEnvironmentVariableW(L"LOCALAPPDATA", local, MAX_PATH);
  if (!length || length >= MAX_PATH) return;
  const std::wstring file = std::wstring(local) + L"\\ocf-fixture-native-setup.log";
  HANDLE out = CreateFileW(file.c_str(), FILE_APPEND_DATA,
      FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_ALWAYS,
      FILE_ATTRIBUTE_NORMAL, nullptr);
  if (out == INVALID_HANDLE_VALUE) return;
  char line[160]{};
  const int count = snprintf(line, sizeof(line), "%s tick=%llu thread=%lu value=%lu\r\n",
      stage, static_cast<unsigned long long>(GetTickCount64()),
      static_cast<unsigned long>(GetCurrentThreadId()), value);
  DWORD written = 0;
  if (count > 0 && static_cast<size_t>(count) < sizeof(line))
    WriteFile(out, line, static_cast<DWORD>(count), &written, nullptr);
  CloseHandle(out);
}
#endif
class SetupLaunch {
 public:
  bool Begin(HWND owner, const std::wstring& path) {
#ifdef OCF_SETUP_REHEARSAL_TRACE
    TraceSetupLaunch("Begin");
#endif
    if (status_ || !owner || !IsWindow(owner) || path.empty()) return false;
    auto status = std::make_shared<std::atomic<int>>(0);
    try {
      std::thread worker([status, owner, path] {
#ifdef OCF_SETUP_REHEARSAL_TRACE
        TraceSetupLaunch("WorkerEntered");
#endif
        const HRESULT apartment = CoInitializeEx(
            nullptr, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
#ifdef OCF_SETUP_REHEARSAL_TRACE
        TraceSetupLaunch("CoInitializeEx", static_cast<unsigned long>(apartment));
#endif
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
#ifdef OCF_SETUP_REHEARSAL_TRACE
        TraceSetupLaunch("ShellExecuteExEnter");
#endif
        const bool opened = ShellExecuteExW(&exec) != FALSE;
#ifdef OCF_SETUP_REHEARSAL_TRACE
        const DWORD error = opened ? ERROR_SUCCESS : GetLastError();
        TraceSetupLaunch(opened ? "ShellExecuteExOpened" : "ShellExecuteExFailed", error);
        TraceSetupLaunch("CoUninitializeEnter");
#endif
        CoUninitialize();
        status->store(opened ? 1 : -1);
#ifdef OCF_SETUP_REHEARSAL_TRACE
        TraceSetupLaunch("WorkerFinished", opened ? 1 : 0);
#endif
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
    if (value != 0) {
#ifdef OCF_SETUP_REHEARSAL_TRACE
      TraceSetupLaunch("PollFinished", static_cast<unsigned long>(value));
#endif
      status_.reset();
    }
    return value;
  }

 private:
  // Begin and Poll are serialized by the platform method-channel handler.
  std::shared_ptr<std::atomic<int>> status_;
};
}  // namespace ocf::setup_update
