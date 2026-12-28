// SPDX-License-Identifier: Apache-2.0
#include "pack.hpp"

#include <windows.h>
#include <bcrypt.h>
#include <shlobj.h>
#include <winhttp.h>
#include <archive.h>
#include <archive_entry.h>

#include <algorithm>
#include <array>
#include <chrono>
#include <climits>
#include <cctype>
#include <functional>
#include <map>
#include <set>
#include <stdexcept>
#include <thread>

namespace ocf::windows_visualizer {
namespace fs = std::filesystem;
namespace {
using Bytes = std::vector<uint8_t>;
using Entries = std::map<std::string, Bytes>;
constexpr size_t kExpanded = 16u << 20;
constexpr char kAccepted[] = "accepted-v1\n";
struct Source {
  const char* repo;
  const char* revision;
  const char* sha;
  const wchar_t* folder;
  const char* utf8_folder;
  size_t bytes, count, max_entry;
  std::set<std::string> extensions;
};
const Source kPresets{"presets-milkdrop-original", "e03b83e3338d8f1ed6cbcf908c719f249ef24288",
  "4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d",
  L"Milkdrop-Original", "Milkdrop-Original", 1422296, 552, 128u << 10, {".milk"}};
const Source kTextures{"presets-milkdrop-texture-pack", "6368812f27bc747b517218fbf89d21d59afce4d9",
  "38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a",
  L"textures", "textures", 3490286, 67, 4u << 20, {".bmp",".dds",".jpg",".jpeg",".png",".tga",".webp"}};
void Require(bool ok, const char* what) { if (!ok) throw std::runtime_error(what); }
bool RotationOk(int seconds) { return seconds == 0 || seconds == 30 || seconds == 60 || seconds == 120; }
struct File {
  HANDLE handle = INVALID_HANDLE_VALUE;
  ~File() { if (handle != INVALID_HANDLE_VALUE) CloseHandle(handle); }
};
struct Internet {
  HINTERNET handle = nullptr;
  ~Internet() { if (handle) WinHttpCloseHandle(handle); }
};
struct Hash {
  BCRYPT_ALG_HANDLE alg = nullptr;
  BCRYPT_HASH_HANDLE hash = nullptr;
  ~Hash() { if (hash) BCryptDestroyHash(hash); if (alg) BCryptCloseAlgorithmProvider(alg, 0); }
};
std::string Digest(const uint8_t* bytes, size_t size) {
  Require(size <= ULONG_MAX, "digest bound");
  Bytes object;
  Hash context;
  Require(BCryptOpenAlgorithmProvider(&context.alg, BCRYPT_SHA256_ALGORITHM, nullptr, 0) >= 0, "SHA provider");
  DWORD object_size = 0, received = 0;
  Require(BCryptGetProperty(context.alg, BCRYPT_OBJECT_LENGTH, reinterpret_cast<PUCHAR>(&object_size),
      sizeof(object_size), &received, 0) >= 0 && object_size > 0 && object_size < 1u << 20, "SHA object");
  object.resize(object_size);
  std::array<uint8_t,32> result{};
  Require(BCryptCreateHash(context.alg, &context.hash, object.data(), object_size, nullptr, 0, 0) >= 0 &&
      BCryptHashData(context.hash, const_cast<PUCHAR>(bytes), static_cast<ULONG>(size), 0) >= 0 &&
      BCryptFinishHash(context.hash, result.data(), static_cast<ULONG>(result.size()), 0) >= 0, "SHA digest");
  // Destroy the hash before its caller-provided object buffer.
  BCryptDestroyHash(context.hash); context.hash = nullptr;
  const char* digits = "0123456789abcdef";
  std::string out;
  for (auto byte : result) { out += digits[byte >> 4]; out += digits[byte & 15]; }
  return out;
}
std::string Digest(const Bytes& bytes) { return Digest(bytes.data(), bytes.size()); }
std::wstring Wide(const std::string& text) {
  Require(!text.empty() && text.find('\0') == std::string::npos && text.size() <= INT_MAX, "UTF-8 bound");
  const int size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(), static_cast<int>(text.size()), nullptr, 0);
  Require(size > 0, "invalid UTF-8");
  std::wstring wide(static_cast<size_t>(size), L'\0');
  Require(MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, text.data(), static_cast<int>(text.size()),
       wide.data(), size) == size, "UTF-8 conversion");
  return wide;
}
std::wstring Fold(const std::string& name) {
  const auto wide = Wide(name);
  const int needed = NormalizeString(NormalizationC, wide.data(), static_cast<int>(wide.size()), nullptr, 0);
  Require(needed > 0, "name normalization");
  std::wstring normalized(static_cast<size_t>(needed), L'\0');
  const int written = NormalizeString(NormalizationC, wide.data(), static_cast<int>(wide.size()), normalized.data(), needed);
  Require(written > 0, "name normalization");
  normalized.resize(static_cast<size_t>(written));
  const int length = LCMapStringEx(LOCALE_NAME_INVARIANT, LCMAP_LOWERCASE, normalized.data(),
      static_cast<int>(normalized.size()), nullptr, 0, nullptr, nullptr, 0);
  Require(length > 0, "name folding");
  std::wstring folded(static_cast<size_t>(length), L'\0');
  Require(LCMapStringEx(LOCALE_NAME_INVARIANT, LCMAP_LOWERCASE, normalized.data(), static_cast<int>(normalized.size()),
      folded.data(), length, nullptr, nullptr, 0) == length, "name folding");
  return folded;
}
std::string Extension(const std::string& name) {
  const auto dot = name.find_last_of('.');
  if (dot == name.npos) return {};
  auto ext = name.substr(dot);
  for (auto& ch : ext) ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
  return ext;
}
bool ValidName(const std::string& name, const Source& source) {
  if (name.empty() || name.size() > 255 || name == "." || name == ".." ||
      name.find_first_of("/\\:") != name.npos || !source.extensions.count(Extension(name))) return false;
  const auto wide = Wide(name);
  std::vector<WORD> types(wide.size());
  if (!GetStringTypeW(CT_CTYPE1, wide.data(), static_cast<int>(wide.size()), types.data()) ||
      std::any_of(types.begin(), types.end(), [](WORD t){ return (t & C1_CNTRL) != 0; })) return false;
  if (&source == &kTextures) {
    // Texture names actually used by shaders cannot be renamed. Refuse an
    // unsafe pinned archive rather than mapping a shader to the wrong asset.
    if (wide.find_first_of(L"<>\"|?*") != wide.npos || wide.back() == L'.' || wide.back() == L' ') return false;
    const auto folded = Fold(name);
    const auto stem = folded.substr(0, folded.find(L'.'));
    if (stem == L"con" || stem == L"prn" || stem == L"aux" || stem == L"nul" ||
        (stem.size() == 4 && (stem.compare(0,3,L"com") == 0 || stem.compare(0,3,L"lpt") == 0) &&
         (std::wstring(L"123456789\u00b9\u00b2\u00b3").find(stem[3]) != std::wstring::npos))) return false;
  }
  return true;
}
fs::path NamePath(const Source& source, const std::string& name) {
  Require(ValidName(name, source), "unsafe cache name");
  // The display names remain exact; Windows reserved/unsupported preset
  // characters never become filesystem components.
  if (&source == &kPresets)
    return Wide(Digest(reinterpret_cast<const uint8_t*>(name.data()), name.size()) + ".milk");
  return Wide(name);
}
fs::path ArchiveName(const Source& source) { return std::wstring(source.folder) + L".zip"; }
DWORD Attributes(const fs::path& path) {
  const DWORD result = GetFileAttributesW(path.c_str());
  if (result == INVALID_FILE_ATTRIBUTES) {
    const DWORD error = GetLastError();
    Require(error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND, "cache attributes");
  }
  return result;
}
bool Exists(const fs::path& path) { return Attributes(path) != INVALID_FILE_ATTRIBUTES; }
void SafeDirectory(const fs::path& path) {
  const auto attrs = Attributes(path);
  Require(attrs != INVALID_FILE_ATTRIBUTES && (attrs & FILE_ATTRIBUTE_DIRECTORY) &&
      !(attrs & FILE_ATTRIBUTE_REPARSE_POINT), "cache directory/reparse");
}
void MakeDirectory(const fs::path& path) {
  if (!CreateDirectoryW(path.c_str(), nullptr)) Require(GetLastError() == ERROR_ALREADY_EXISTS, "cache mkdir");
  SafeDirectory(path);
}
void VerifyRegular(HANDLE handle) {
  BY_HANDLE_FILE_INFORMATION info{};
  Require(GetFileInformationByHandle(handle, &info) && !(info.dwFileAttributes &
      (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)), "unsafe cache file handle");
}
Bytes Read(const fs::path& path, size_t max) {
  File file{CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING,
                        FILE_FLAG_OPEN_REPARSE_POINT, nullptr)};
  Require(file.handle != INVALID_HANDLE_VALUE, "cache file open");
  VerifyRegular(file.handle);
  LARGE_INTEGER length{};
  Require(GetFileSizeEx(file.handle, &length) && length.QuadPart > 0 &&
      static_cast<unsigned long long>(length.QuadPart) <= max, "cache file size");
  Bytes bytes(static_cast<size_t>(length.QuadPart));
  DWORD got = 0;
  Require(ReadFile(file.handle, bytes.data(), static_cast<DWORD>(bytes.size()), &got, nullptr) &&
      got == bytes.size(), "cache file read");
  uint8_t extra = 0;
  Require(ReadFile(file.handle, &extra, 1, &got, nullptr) && got == 0, "cache exact EOF");
  return bytes;
}
void Write(const fs::path& path, const Bytes& bytes) {
  Require(!bytes.empty() && bytes.size() <= 16u << 20, "cache write size");
  File file{CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_NEW,
                         FILE_FLAG_OPEN_REPARSE_POINT, nullptr)};
  Require(file.handle != INVALID_HANDLE_VALUE, "cache file creation");
  VerifyRegular(file.handle);
  DWORD written = 0;
  Require(WriteFile(file.handle, bytes.data(), static_cast<DWORD>(bytes.size()), &written, nullptr) &&
      written == bytes.size() && FlushFileBuffers(file.handle), "cache exact write");
}
void RemoveOwned(const fs::path& path) {
  const auto attrs = Attributes(path);
  if (attrs == INVALID_FILE_ATTRIBUTES) return;
  Require(!(attrs & FILE_ATTRIBUTE_REPARSE_POINT), "refuse reparse removal");
  if (attrs & FILE_ATTRIBUTE_DIRECTORY) {
    for (const auto& child : fs::directory_iterator(path)) RemoveOwned(child.path());
    Require(RemoveDirectoryW(path.c_str()), "cache directory remove");
  } else Require(DeleteFileW(path.c_str()), "cache file remove");
}
fs::path Unique(const fs::path& parent, const wchar_t* prefix) {
  static std::atomic<unsigned> counter{0};
  return parent / (std::wstring(prefix) + std::to_wstring(GetCurrentProcessId()) + L"." +
          std::to_wstring(GetTickCount64()) + L"." + std::to_wstring(++counter));
}
void Move(const fs::path& from, const fs::path& to, bool replace = false) {
  Require(MoveFileExW(from.c_str(), to.c_str(), MOVEFILE_WRITE_THROUGH |
      (replace ? MOVEFILE_REPLACE_EXISTING : 0)), "cache atomic rename");
}
void AtomicWrite(const fs::path& target, const Bytes& bytes) {
  const auto path = Unique(target.parent_path(), L".ocf-pref.");
  try {
    Write(path, bytes);
    if (Exists(target)) {
      File check{CreateFileW(target.c_str(), GENERIC_READ, FILE_SHARE_READ, nullptr,
          OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, nullptr)};
      Require(check.handle != INVALID_HANDLE_VALUE, "preference target");
      VerifyRegular(check.handle);
    }
    Move(path, target, true);
  } catch (...) { try { RemoveOwned(path); } catch (...) {} throw; }
}
fs::path Active(const fs::path& root) { return root / L".milkdrop-active-v1"; }

Bytes Acquire(const Source& source, const std::function<void(size_t)>& progress, const std::atomic<bool>& stopping) {
  Internet session{WinHttpOpen(L"OCF ProjectM", WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY,
      WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0)};
  Require(session.handle && WinHttpSetTimeouts(session.handle, 12000, 12000, 12000, 12000), "HTTPS session");
  DWORD protocols = WINHTTP_FLAG_SECURE_PROTOCOL_TLS1_2;
#ifdef WINHTTP_FLAG_SECURE_PROTOCOL_TLS1_3
  protocols |= WINHTTP_FLAG_SECURE_PROTOCOL_TLS1_3;
#endif
  if (!WinHttpSetOption(session.handle, WINHTTP_OPTION_SECURE_PROTOCOLS, &protocols, sizeof(protocols))) {
    protocols = WINHTTP_FLAG_SECURE_PROTOCOL_TLS1_2;
    Require(WinHttpSetOption(session.handle, WINHTTP_OPTION_SECURE_PROTOCOLS, &protocols, sizeof(protocols)), "TLS configuration");
  }
  Internet connection{WinHttpConnect(session.handle, L"codeload.github.com", INTERNET_DEFAULT_HTTPS_PORT, 0)};
  Require(connection.handle != nullptr, "HTTPS connect");
  const auto path = Wide(std::string("/projectM-visualizer/") + source.repo + "/zip/" + source.revision);
  Internet request{WinHttpOpenRequest(connection.handle, L"GET", path.c_str(), nullptr,
      WINHTTP_NO_REFERER, WINHTTP_DEFAULT_ACCEPT_TYPES, WINHTTP_FLAG_SECURE)};
  Require(request.handle != nullptr, "HTTPS request");
  DWORD disabled = WINHTTP_DISABLE_AUTHENTICATION | WINHTTP_DISABLE_COOKIES | WINHTTP_DISABLE_REDIRECTS;
  Require(WinHttpSetOption(request.handle, WINHTTP_OPTION_DISABLE_FEATURE, &disabled, sizeof(disabled)),
      "HTTPS scoped features");
  const auto started = std::chrono::steady_clock::now();
  Require(!stopping && WinHttpSendRequest(request.handle, L"Accept-Encoding: identity\r\n", DWORD(-1),
      WINHTTP_NO_REQUEST_DATA, 0, 0, 0) && WinHttpReceiveResponse(request.handle, nullptr), "HTTPS transfer");
  DWORD code = 0, size = sizeof(code);
  Require(WinHttpQueryHeaders(request.handle, WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER,
      WINHTTP_HEADER_NAME_BY_INDEX, &code, &size, WINHTTP_NO_HEADER_INDEX) && code == 200, "HTTPS status");
  DWORD expected = 0; size = sizeof(expected);
  if (WinHttpQueryHeaders(request.handle, WINHTTP_QUERY_CONTENT_LENGTH | WINHTTP_QUERY_FLAG_NUMBER,
      WINHTTP_HEADER_NAME_BY_INDEX, &expected, &size, WINHTTP_NO_HEADER_INDEX))
    Require(expected == source.bytes, "HTTPS content length");
  else Require(GetLastError() == ERROR_WINHTTP_HEADER_NOT_FOUND, "HTTPS length header");
  Bytes bytes; bytes.reserve(source.bytes);
  std::array<uint8_t,16384> block{};
  for (;;) {
    Require(!stopping && std::chrono::steady_clock::now() - started < std::chrono::seconds(45), "transfer cancelled or timed out");
    DWORD got = 0;
    Require(WinHttpReadData(request.handle, block.data(), static_cast<DWORD>(block.size()), &got), "HTTPS read");
    if (!got) break;
    Require(got <= source.bytes - bytes.size(), "HTTPS byte limit");
    bytes.insert(bytes.end(), block.begin(), block.begin() + got);
    progress(bytes.size());
  }
  Require(bytes.size() == source.bytes && Digest(bytes) == source.sha, "upstream SHA-256/byte mismatch");
  return bytes;
}

Entries Extract(const Source& source, const Bytes& archive_bytes) {
  Require(archive_bytes.size() == source.bytes && Digest(archive_bytes) == source.sha, "unverified ZIP");
  const std::string prefix = std::string(source.repo) + "-" + source.revision + "/" + source.utf8_folder + "/";
  std::unique_ptr<archive, decltype(&archive_read_free)> zip(archive_read_new(), archive_read_free);
  Require(bool(zip) && archive_read_support_format_zip(zip.get()) == ARCHIVE_OK &&
      archive_read_open_memory(zip.get(), archive_bytes.data(), archive_bytes.size()) == ARCHIVE_OK, "ZIP open");
  archive_entry* entry = nullptr;
  std::set<std::wstring> names;
  Entries output;
  size_t expanded = 0, entries = 0;
  for (;;) {
    const int status = archive_read_next_header(zip.get(), &entry);
    if (status == ARCHIVE_EOF) break;
    Require(status == ARCHIVE_OK && ++entries <= source.count + 32, "ZIP directory bounds");
    const char* path = archive_entry_pathname_utf8(entry);
    Require(path != nullptr, "ZIP path encoding");
    const std::string full(path);
    if (archive_entry_filetype(entry) == AE_IFDIR || full.rfind(prefix, 0) != 0) continue;
    const std::string name = full.substr(prefix.size());
    if (!source.extensions.count(Extension(name))) continue;
    Require(ValidName(name, source) && names.insert(Fold(name)).second && names.size() <= source.count &&
        archive_entry_filetype(entry) == AE_IFREG && !archive_entry_symlink(entry) &&
        !archive_entry_hardlink(entry) && !archive_entry_is_encrypted(entry), "ZIP unsafe asset");
    const auto length = archive_entry_size(entry);
    Require(length > 0 && static_cast<size_t>(length) <= source.max_entry &&
        static_cast<size_t>(length) <= kExpanded - expanded, "ZIP expansion bound");
    Bytes bytes(static_cast<size_t>(length) + 1);
    size_t filled = 0;
    while (filled < bytes.size()) {
      const auto got = archive_read_data(zip.get(), bytes.data() + filled, bytes.size() - filled);
      Require(got >= 0, "ZIP decode/CRC");
      if (!got) break;
      filled += static_cast<size_t>(got);
    }
    Require(filled == static_cast<size_t>(length), "ZIP decoded size");
    bytes.resize(filled); expanded += filled;
    Require(output.emplace(name, std::move(bytes)).second, "ZIP duplicate");
  }
  Require(output.size() == source.count, "ZIP catalog incomplete");
  return output;
}
struct Verified {
  std::vector<std::string> names, hashes;
};
Verified Verify(const fs::path& root) {
  SafeDirectory(root);
  const std::set<fs::path> exact{fs::path(kPresets.folder), fs::path(kTextures.folder), ArchiveName(kPresets), ArchiveName(kTextures)};
  std::set<fs::path> found;
  for (const auto& entry : fs::directory_iterator(root)) found.insert(entry.path().filename());
  Require(found == exact, "unexpected cache member");
  Verified result;
  for (const auto* source : {&kPresets, &kTextures}) {
    const auto archive = Read(root / ArchiveName(*source), source->bytes);
    auto expected = Extract(*source, archive);
    const auto folder = root / source->folder;
    SafeDirectory(folder);
    std::set<fs::path> expected_names, present;
    for (const auto& item : expected) {
      const auto file = NamePath(*source, item.first);
      Require(expected_names.insert(file).second, "cache filename collision");
      Require(Read(folder / file, source->max_entry) == item.second, "cache member differs from exact upstream");
      if (source == &kPresets) {
        result.names.push_back(item.first);
        result.hashes.push_back(Digest(item.second));
      }
    }
    for (const auto& entry : fs::directory_iterator(folder)) present.insert(entry.path().filename());
    Require(present == expected_names, "cache catalog mismatch");
  }
  return result;
}
Verified Install(const fs::path& root, const std::function<void(size_t)>& progress, const std::atomic<bool>& stopping) {
  SafeDirectory(root);
  const auto active = Active(root);
  if (Exists(active)) {
    SafeDirectory(active);
    try { return Verify(active); } catch (...) {}
  }
  // Only our own candidate stages; never follow or delete a reparse point.
  for (const auto& item : fs::directory_iterator(root)) {
    const auto name = item.path().filename().wstring();
    if (name.rfind(L".milkdrop-stage.", 0) == 0) RemoveOwned(item.path());
  }
  const auto stage = Unique(root, L".milkdrop-stage.");
  Require(CreateDirectoryW(stage.c_str(), nullptr), "cache stage create");
  try {
    size_t offset = 0;
    for (const auto* source : {&kPresets, &kTextures}) {
      Require(!stopping, "cache cancelled");
      const auto archive = Acquire(*source, [&](size_t bytes){progress(offset + bytes);}, stopping);
      const auto entries = Extract(*source, archive);
      const auto folder = stage / source->folder;
      Require(CreateDirectoryW(folder.c_str(), nullptr), "cache stage folder");
      for (const auto& entry : entries) {
        Require(!stopping, "cache cancelled");
        Write(folder / NamePath(*source, entry.first), entry.second);
      }
      Write(stage / ArchiveName(*source), archive);
      offset += source->bytes;
    }
    auto result = Verify(stage);
    Require(!stopping, "cache cancelled");
    const auto old = Unique(root, L".milkdrop-old.");
    const bool existing = Exists(active);
    if (existing) Move(active, old);
    try { Move(stage, active); } catch (...) { if (existing) Move(old, active); throw; }
    if (existing) { try { RemoveOwned(old); } catch (...) {} }
    return result;
  } catch (...) { try { RemoveOwned(stage); } catch (...) {} throw; }
}
}  // namespace

std::string Utf8(const fs::path& path) { return path.u8string(); }
std::optional<std::string> ReadVerifiedPreset(const PresetChoice& choice) {
  try {
    const auto bytes = Read(choice.file, kPresets.max_entry);
    if (Digest(bytes) != choice.expected_sha ||
        std::find(bytes.begin(), bytes.end(), uint8_t{0}) != bytes.end()) return std::nullopt;
    return std::string(bytes.begin(), bytes.end());
  } catch (...) { return std::nullopt; }
}
fs::path PrivateVisualizerRoot() {
  PWSTR local = nullptr;
  const HRESULT hr = SHGetKnownFolderPath(FOLDERID_LocalAppData, KF_FLAG_DEFAULT, nullptr, &local);
  if (FAILED(hr) || !local) { if (local) CoTaskMemFree(local); throw std::runtime_error("Local AppData unavailable"); }
  std::wstring path(local);
  CoTaskMemFree(local);
  // Extended absolute path retains redirected UNC and long Unicode profile
  // names; app-owned cache descendants are checked against reparse points.
  if (path.rfind(L"\\\\?\\", 0) != 0) {
    if (path.rfind(L"\\\\", 0) == 0) path = L"\\\\?\\UNC\\" + path.substr(2);
    else path = L"\\\\?\\" + path;
  }
  return fs::path(path) / L"OCF Preview Visualizer";
}
bool OriginalMotionAccepted() {
  try {
    const auto folder = PrivateVisualizerRoot().parent_path() / L"OCF Preview Visualizer Consent";
    SafeDirectory(folder);
    const auto bytes = Read(folder / L"original-motion-v1", sizeof(kAccepted) - 1);
    return bytes == Bytes(kAccepted, kAccepted + sizeof(kAccepted) - 1);
  } catch (...) { return false; }
}
bool RememberOriginalMotion() {
  try {
    const auto folder = PrivateVisualizerRoot().parent_path() / L"OCF Preview Visualizer Consent";
    MakeDirectory(folder);
    AtomicWrite(folder / L"original-motion-v1", Bytes(kAccepted, kAccepted + sizeof(kAccepted) - 1));
    return OriginalMotionAccepted();
  } catch (...) { return false; }
}
OriginalPack::OriginalPack(fs::path root) : root_(std::move(root)) {}
OriginalPack::~OriginalPack() { Stop(); if (lock_) CloseHandle(static_cast<HANDLE>(lock_)); }
std::shared_ptr<OriginalPack> OriginalPack::Open() {
  auto store = std::shared_ptr<OriginalPack>(new OriginalPack(PrivateVisualizerRoot()));
  MakeDirectory(store->root_);
  File lock{CreateFileW((store->root_ / L".milkdrop.lock").c_str(), GENERIC_READ | GENERIC_WRITE,
      0, nullptr, OPEN_ALWAYS, FILE_FLAG_OPEN_REPARSE_POINT, nullptr)};
  Require(lock.handle != INVALID_HANDLE_VALUE, "cache lease busy");
  VerifyRegular(lock.handle);
  store->lock_ = lock.handle; lock.handle = INVALID_HANDLE_VALUE;
  store->Restore();
  return store;
}
void OriginalPack::Stop() noexcept { stopping_ = true; }
void OriginalPack::Restore() {
  auto self = shared_from_this();
  std::thread([self] {
    try {
      try {
        const auto bytes = Read(self->root_ / L"visualizer-state", 1024);
        std::string value(bytes.begin(), bytes.end());
        const auto line = value.find('\n');
        if (line != value.npos) {
          std::lock_guard guard(self->mutex_);
          self->last_ = value.substr(0, line);
          const auto seconds = value.substr(line + 1);
          if (seconds == "0" || seconds == "30" || seconds == "60" || seconds == "120")
            self->rotation_ = std::stoi(seconds);
        }
      } catch (...) {}
      const auto active = Active(self->root_);
      auto verified = Exists(active) ? Verify(active) : Verified{};
      self->Finish(std::move(verified.names), std::move(verified.hashes));
    } catch (...) { self->Fail(); }
  }).detach();
}
void OriginalPack::Finish(std::vector<std::string> names, std::vector<std::string> hashes) {
  std::lock_guard guard(mutex_);
  status_.names = std::move(names); hashes_ = std::move(hashes);
  status_.state = status_.names.empty() ? "missing" : "ready";
  status_.completed = status_.names.empty() ? 0 : status_.total;
}
void OriginalPack::Fail() {
  std::lock_guard guard(mutex_);
  status_.state = "error"; status_.names.clear(); hashes_.clear(); status_.completed = 0;
}
PackStatus OriginalPack::Status() const { std::lock_guard guard(mutex_); return status_; }
bool OriginalPack::Download(bool accepted) {
  {
    std::lock_guard guard(mutex_);
    if (!accepted || stopping_ || status_.state == "working" || status_.state == "ready") return false;
    status_.state = "working"; status_.completed = 0; ++status_.downloads;
  }
  auto self = shared_from_this();
  try {
    std::thread([self] {
      try {
        auto verified = Install(self->root_, [&](size_t n) {
          std::lock_guard guard(self->mutex_); self->status_.completed = n;
        }, self->stopping_);
        self->Finish(std::move(verified.names), std::move(verified.hashes));
      } catch (...) { self->Fail(); }
    }).detach();
  } catch (...) { Fail(); return false; }
  return true;
}
bool OriginalPack::Remove() {
  {
    std::lock_guard guard(mutex_);
    if (stopping_ || status_.state == "working") return false;
    status_.state = "working"; status_.names.clear(); hashes_.clear(); status_.completed = 0;
  }
  auto self = shared_from_this();
  try {
    std::thread([self] {
      try { RemoveOwned(Active(self->root_)); self->Finish({}, {}); }
      catch (...) { self->Fail(); }
    }).detach();
  } catch (...) { Fail(); return false; }
  return true;
}
std::optional<PresetChoice> OriginalPack::Resolve(const std::string& name) const {
  std::lock_guard guard(mutex_);
  if (status_.state != "ready") return std::nullopt;
  const auto found = std::lower_bound(status_.names.begin(), status_.names.end(), name);
  if (found == status_.names.end() || *found != name) return std::nullopt;
  const auto index = static_cast<size_t>(found - status_.names.begin());
  const auto active = Active(root_);
  try { return PresetChoice{active / kPresets.folder / NamePath(kPresets, name),
      active / kTextures.folder, hashes_.at(index)}; } catch (...) { return std::nullopt; }
}
std::optional<std::string> OriginalPack::LastOriginal() const {
  std::lock_guard guard(mutex_);
  return std::binary_search(status_.names.begin(), status_.names.end(), last_) ? std::optional<std::string>(last_) : std::nullopt;
}
std::optional<int> OriginalPack::Rotation() const {
  std::lock_guard guard(mutex_); return RotationOk(rotation_) ? std::optional<int>(rotation_) : std::nullopt;
}
void OriginalPack::Remember(const std::string& name) {
  std::lock_guard guard(mutex_);
  if (std::binary_search(status_.names.begin(), status_.names.end(), name)) { last_ = name; PersistLocked(); }
}
void OriginalPack::Remember(int seconds) {
  std::lock_guard guard(mutex_);
  if (RotationOk(seconds)) { rotation_ = seconds; PersistLocked(); }
}
void OriginalPack::PersistLocked() {
  try {
    auto value = last_ + "\n" + std::to_string(rotation_);
    AtomicWrite(root_ / L"visualizer-state", Bytes(value.begin(), value.end()));
  } catch (...) {}
}
}  // namespace ocf::windows_visualizer
