// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <windows.h>
#include <string>

namespace ocf::setup_update {
inline bool ReclaimCompletedSetup(const std::wstring& path) {
  wchar_t env[MAX_PATH + 1]{};
  const DWORD len = GetEnvironmentVariableW(L"LOCALAPPDATA", env, MAX_PATH + 1);
  if (len == 0 || len > MAX_PATH) return false;
  const std::wstring root = std::wstring(env, len) + L"\\OCF Setup Staging";
  const auto slot_end = path.rfind(L'\\');
  if (slot_end == std::wstring::npos) return false;
  const auto slot = path.substr(0, slot_end);
  if (slot != root + L"\\slot-1" && slot != root + L"\\slot-2") return false;
  const auto filename = path.substr(slot_end + 1);
  const std::wstring prefix = L"ocf-preview_0.1.0-alpha.";
  const std::wstring suffix = L"_windows-x64-setup.exe";
  if (filename.size() <= prefix.size() + suffix.size() ||
      filename.compare(0, prefix.size(), prefix) != 0 ||
      filename.compare(filename.size() - suffix.size(), suffix.size(), suffix) != 0) return false;
  const auto build = filename.substr(prefix.size(), filename.size() - prefix.size() - suffix.size());
  if (build.find_first_not_of(L"0123456789") != std::wstring::npos) return false;
  for (const auto& dir : {root, slot}) {
    const DWORD attrs = GetFileAttributesW(dir.c_str());
    if (attrs == INVALID_FILE_ATTRIBUTES || !(attrs & FILE_ATTRIBUTE_DIRECTORY) ||
        (attrs & FILE_ATTRIBUTE_REPARSE_POINT)) return false;
  }
  // Creating this named object closes the gap for Inno Setup starting
  // between the activity check and the removal attempt.
  SetLastError(ERROR_SUCCESS);
  const HANDLE mutex = CreateMutexW(nullptr, FALSE,
      L"Local\\OCFProject.OCF.Windows.User.SetupActive");
  const DWORD mutex_error = GetLastError();
  if (!mutex) return false;
  bool deleted = false;
  if (mutex_error == ERROR_SUCCESS) {
    const HANDLE file = CreateFileW(path.c_str(), DELETE | FILE_READ_ATTRIBUTES,
        0, nullptr, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
    if (file != INVALID_HANDLE_VALUE) {
      BY_HANDLE_FILE_INFORMATION info{};
      wchar_t actual[32768]{};
      const DWORD actual_len = GetFinalPathNameByHandleW(
          file, actual, ARRAYSIZE(actual), FILE_NAME_NORMALIZED | VOLUME_NAME_DOS);
      if (actual_len > 0 && actual_len < ARRAYSIZE(actual) &&
          CompareStringOrdinal(actual, -1, (L"\\\\?\\" + path).c_str(), -1, TRUE) == CSTR_EQUAL &&
          GetFileType(file) == FILE_TYPE_DISK &&
          GetFileInformationByHandle(file, &info) &&
          !(info.dwFileAttributes & (FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_DIRECTORY)) &&
          info.nNumberOfLinks == 1) {
        FILE_DISPOSITION_INFO disposition{TRUE};
        deleted = SetFileInformationByHandle(
            file, FileDispositionInfo, &disposition, sizeof(disposition)) != FALSE;
      }
      CloseHandle(file);
    }
  }
  CloseHandle(mutex);
  return deleted;
}
}  // namespace
