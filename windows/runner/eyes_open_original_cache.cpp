// SPDX-License-Identifier: Apache-2.0
#include "eyes_open_original_cache.h"

#include <bcrypt.h>

#include <memory>
#include <vector>

namespace ocf::windows_original {
namespace fs = std::filesystem;
namespace {

// Retain each opened directory without write/delete sharing while opening its
// descendants. OPEN_REPARSE_POINT plus the handle's own attributes reject
// junctions/mount points/symlinks instead of following them. No canonicalize.
class CloseHandleDeleter {
 public:
  void operator()(void* handle) const { CloseHandle(handle); }
};
using Handle = std::unique_ptr<void, CloseHandleDeleter>;

Handle Open(const fs::path& path, bool directory) {
  const DWORD access = directory ? FILE_READ_ATTRIBUTES : GENERIC_READ;
  const DWORD options = FILE_FLAG_OPEN_REPARSE_POINT |
                        (directory ? FILE_FLAG_BACKUP_SEMANTICS : 0);
  auto found = CreateFileW(path.c_str(), access, FILE_SHARE_READ, nullptr, OPEN_EXISTING,
                           options, nullptr);
  if (found == INVALID_HANDLE_VALUE) return {};
  Handle handle(found);
  BY_HANDLE_FILE_INFORMATION info{};
  if (!GetFileInformationByHandle(handle.get(), &info) ||
      GetFileType(handle.get()) != FILE_TYPE_DISK ||
      (info.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) ||
      ((info.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) != directory ||
      (!directory && info.nNumberOfLinks != 1)) return {};
  return handle;
}

bool LocalVolume(const fs::path& root) {
  const auto volume = root.root_name().native();
  return root.is_absolute() && (volume.size() == 2 && volume[1] == L':' &&
      ((volume[0] >= L'A' && volume[0] <= L'Z') ||
       (volume[0] >= L'a' && volume[0] <= L'z'))) &&
      GetDriveTypeW(root.root_path().c_str()) == DRIVE_FIXED;
}

bool SafeDirectoryComponent(std::wstring_view name) {
  if (name.empty() || name == L"." || name == L".." ||
      name.back() == L' ' || name.back() == L'.' ||
      name.find_first_of(L"<>:\"/\\|?*") != name.npos) return false;
  for (wchar_t c : name) {
    if (c < 32) return false;
  }
  return true;
}

bool MatchesDigest(std::string& bytes, const PresetDigest& expected) {
  BCRYPT_ALG_HANDLE algorithm = nullptr;
  if (BCryptOpenAlgorithmProvider(&algorithm, BCRYPT_SHA256_ALGORITHM,
                                  nullptr, 0) != 0) return false;
  PresetDigest digest{};
  const auto result = BCryptHash(algorithm, nullptr, 0,
      reinterpret_cast<PUCHAR>(bytes.data()), static_cast<ULONG>(bytes.size()),
      digest.data(), static_cast<ULONG>(digest.size()));
  BCryptCloseAlgorithmProvider(algorithm, 0);
  return result == 0 && digest == expected;
}

std::optional<std::string> ReadLocked(
    const fs::path& root, std::string_view name, std::size_t length,
    const PresetDigest& expected) {
  if (!LocalVolume(root) || !root.has_relative_path()) return {};
  // Use extended-length syntax to avoid MAX_PATH and Win32 trimming aliases.
  fs::path path(LR"(\\?\)" + root.root_path().native());
  std::vector<Handle> directories;
  directories.push_back(Open(path, true));
  if (!directories.back()) return {};
  for (const auto& part : root.relative_path() / "Milkdrop-Original") {
    if (!SafeDirectoryComponent(part.native())) return {};
    path /= part;
    directories.push_back(Open(path, true));
    if (!directories.back()) return {};
  }

  const fs::path target = path / std::wstring(name.begin(), name.end());
  const auto file = Open(target, false);
  LARGE_INTEGER size{};
  if (!file || !GetFileSizeEx(file.get(), &size) ||
      size.QuadPart != static_cast<LONGLONG>(length)) return {};
  std::string bytes(length, '\0');
  DWORD got = 0;
  if (!ReadFile(file.get(), bytes.data(), static_cast<DWORD>(length), &got,
                nullptr) || got != length ||
      bytes.find('\0') != std::string::npos || !MatchesDigest(bytes, expected)) {
    return {};
  }
  return bytes;
}

}  // namespace

std::optional<std::string> ReadOriginalPreset(
    const EyesOpenMotionChoiceStore& motion_choice, const fs::path& root,
    std::string_view name, std::size_t length, const PresetDigest& expected) {
  return AuthorizedPresetRead(
      [&] { return motion_choice.Accepted(); },
      [&]() -> std::optional<std::string> {
        try { return ReadLocked(root, name, length, expected); }
        catch (...) { return {}; }
      }, name, length);
}

}  // namespace ocf::windows_original
