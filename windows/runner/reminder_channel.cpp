// SPDX-License-Identifier: Apache-2.0
#include "reminder_channel.h"
#include "../../native/windows_reminders/reminder_toasts.h"
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <notificationactivationcallback.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <propkey.h>
#include <propvarutil.h>
#include <oleauto.h>
#include <wrl/client.h>
#include <shellapi.h>
#include <atomic>
#include <new>
#include <optional>
#include <utility>

namespace ocf::windows_reminders {
namespace {
using Microsoft::WRL::ComPtr;
using Value = flutter::EncodableValue;
using Map = flutter::EncodableMap;
using Result = flutter::MethodResult<Value>;
constexpr GUID kClsid{0xa592e120, 0x3e69, 0x4078,
    {0xb8, 0x7d, 0x2b, 0xfd, 0x77, 0x3f, 0xea, 0x41}};
constexpr char kMarker[] = R"({"schema":1,"channel":"github-install","platform":"windows","scope":"user","app_id":"OCFProject.OCF.Windows.User"})";
std::atomic<HWND> activation_window{nullptr};

bool Same(std::wstring_view a, std::wstring_view b) {
  return a.size() == b.size() && CompareStringOrdinal(a.data(),
      static_cast<int>(a.size()), b.data(), static_cast<int>(b.size()), TRUE) == CSTR_EQUAL;
}
std::wstring Folder(REFKNOWNFOLDERID id) {
  PWSTR raw = nullptr;
  std::wstring path;
  if (SUCCEEDED(SHGetKnownFolderPath(id, KF_FLAG_DEFAULT, nullptr, &raw))) path = raw;
  CoTaskMemFree(raw);
  return path;
}
std::wstring ExePath() {
  std::wstring path(32768, L'\0');
  const DWORD n = GetModuleFileNameW(nullptr, path.data(), static_cast<DWORD>(path.size()));
  if (!n || n >= path.size()) return {};
  path.resize(n);
  return path;
}
bool ExactRegularFile(const std::wstring& path, bool marker = false) {
  const HANDLE file = CreateFileW(path.c_str(), marker ? GENERIC_READ : FILE_READ_ATTRIBUTES,
      FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr, OPEN_EXISTING,
      FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
  if (file == INVALID_HANDLE_VALUE) return false;
  FILE_ATTRIBUTE_TAG_INFO attr{};
  bool ok = GetFileInformationByHandleEx(file, FileAttributeTagInfo, &attr, static_cast<DWORD>(sizeof(attr))) &&
      !(attr.FileAttributes & (FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_DIRECTORY));
  std::wstring resolved(32768, L'\0');
  const DWORD n = GetFinalPathNameByHandleW(file, resolved.data(),
      static_cast<DWORD>(resolved.size()), FILE_NAME_NORMALIZED | VOLUME_NAME_DOS);
  if (!n || n >= resolved.size()) ok = false;
  else {
    resolved.resize(n);
    ok = ok && Same(resolved, L"\\\\?\\" + path);
  }
  if (marker && ok) {
    char bytes[256]{};
    DWORD count = 0;
    LARGE_INTEGER size{};
    ok = GetFileSizeEx(file, &size) && size.QuadPart == static_cast<LONGLONG>(sizeof(kMarker) - 1) &&
        ReadFile(file, bytes, static_cast<DWORD>(sizeof(bytes)), &count, nullptr) &&
        std::string_view(bytes, count) == kMarker;
  }
  CloseHandle(file);
  return ok;
}
std::wstring RegistryString(const std::wstring& key, const wchar_t* name) {
  wchar_t text[32768]{};
  DWORD bytes = static_cast<DWORD>(sizeof(text));
  const auto code = RegGetValueW(HKEY_CURRENT_USER, key.c_str(), name,
      RRF_RT_REG_SZ | RRF_NOEXPAND, nullptr, text, &bytes);
  if (code != ERROR_SUCCESS || bytes < sizeof(wchar_t) || bytes > sizeof(text) ||
      bytes % sizeof(wchar_t) != 0) return {};
  const size_t count = bytes / sizeof(wchar_t);
  if (text[count - 1] != L'\0' || wcsnlen(text, count) != count - 1) return {};
  return std::wstring(text, count - 1);
}
int ShortcutStatus(const std::wstring& path, const std::wstring& expected) {
  ComPtr<IShellLinkW> link;
  if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
      IID_PPV_ARGS(&link)))) return 31;
  ComPtr<IPersistFile> persist;
  if (FAILED(link.As(&persist)) || FAILED(persist->Load(path.c_str(), STGM_READ))) return 32;
  wchar_t target[32768]{};
  // Microsoft's SLGP_RAWPATH may contain unexpanded environment variables.
  // Use the ordinary pathname (no Resolve/search call); it must still equal
  // the specific installed path and point to the exact regular physical file.
  if (link->GetPath(target, ARRAYSIZE(target), nullptr, 0) != S_OK ||
      !Same(target, expected) || !ExactRegularFile(target)) return 33;
  wchar_t arguments[32768]{};
  if (FAILED(link->GetArguments(arguments, ARRAYSIZE(arguments))) || arguments[0] != L'\0') return 34;
  ComPtr<IPropertyStore> properties;
  if (FAILED(link.As(&properties))) return 35;
  PROPVARIANT value;
  PropVariantInit(&value);
  const HRESULT app_id_hr = properties->GetValue(PKEY_AppUserModel_ID, &value);
  int app_id_status = 0;
  if (FAILED(app_id_hr)) app_id_status = 38;
  else if (value.vt == VT_EMPTY || value.vt == VT_NULL) app_id_status = 39;
  else if (value.vt == VT_LPWSTR && value.pwszVal) {
    // Exact, case-sensitive identity; no coercion from arbitrary values.
    if (std::wstring_view(value.pwszVal) != kAumid) app_id_status = 41;
  } else if (value.vt == VT_BSTR && value.bstrVal) {
    // Some property stores use BSTR. Compare its complete counted string,
    // including any embedded nul, to precisely the same fixed AUMID.
    if (std::wstring_view(value.bstrVal, SysStringLen(value.bstrVal)) != kAumid) app_id_status = 41;
  } else app_id_status = 40;
  PropVariantClear(&value);
  if (app_id_status) return app_id_status;
  PropVariantInit(&value);
  const HRESULT activator_hr = properties->GetValue(PKEY_AppUserModel_ToastActivatorCLSID, &value);
  int activator_status = 0;
  if (FAILED(activator_hr)) activator_status = 42;
  else if (value.vt == VT_EMPTY || value.vt == VT_NULL) activator_status = 43;
  else if (value.vt != VT_CLSID || !value.puuid) activator_status = 44;
  else if (!IsEqualGUID(*value.puuid, kClsid)) activator_status = 45;
  PropVariantClear(&value);
  return activator_status;
}

class Activator final : public INotificationActivationCallback {
 public:
  ULONG STDMETHODCALLTYPE AddRef() override { return ++refs_; }
  ULONG STDMETHODCALLTYPE Release() override { const auto left = --refs_; if (!left) delete this; return left; }
  HRESULT STDMETHODCALLTYPE QueryInterface(REFIID iid, void** out) override {
    if (!out) return E_POINTER;
    *out = nullptr;
    if (iid != IID_IUnknown && iid != __uuidof(INotificationActivationCallback)) return E_NOINTERFACE;
    *out = static_cast<INotificationActivationCallback*>(this);
    AddRef();
    return S_OK;
  }
  HRESULT STDMETHODCALLTYPE Activate(LPCWSTR app_id, LPCWSTR arguments,
      const NOTIFICATION_USER_INPUT_DATA*, ULONG count) override {
    // No user-provided protocol or command line is executed. Only the five
    // fixed app navigation destinations, from our own AUMID, are admitted.
    if (!app_id || !arguments || count || wcsnlen(app_id, 129) > 128 ||
        wcsnlen(arguments, 129) > 128 || !Same(app_id, kAumid)) return E_INVALIDARG;
    const auto action = ActionFromActivation(arguments);
    for (size_t i = 0; i < kActions.size(); ++i) {
      if (action != kActions[i]) continue;
      const HWND target = activation_window.load();
      return target && PostMessageW(target, kActivationMessage, i, 0) ? S_OK : E_FAIL;
    }
    return E_INVALIDARG;
  }
 private:
  std::atomic<ULONG> refs_{1};
};
class Factory final : public IClassFactory {
 public:
  ULONG STDMETHODCALLTYPE AddRef() override { return ++refs_; }
  ULONG STDMETHODCALLTYPE Release() override { const auto left = --refs_; if (!left) delete this; return left; }
  HRESULT STDMETHODCALLTYPE QueryInterface(REFIID iid, void** out) override {
    if (!out) return E_POINTER;
    *out = nullptr;
    if (iid != IID_IUnknown && iid != IID_IClassFactory) return E_NOINTERFACE;
    *out = static_cast<IClassFactory*>(this);
    AddRef();
    return S_OK;
  }
  HRESULT STDMETHODCALLTYPE CreateInstance(IUnknown* outer, REFIID iid, void** out) override {
    if (!out) return E_POINTER;
    *out = nullptr;
    if (outer) return CLASS_E_NOAGGREGATION;
    auto* instance = new (std::nothrow) Activator();
    if (!instance) return E_OUTOFMEMORY;
    const auto hr = instance->QueryInterface(iid, out);
    instance->Release();
    return hr;
  }
  HRESULT STDMETHODCALLTYPE LockServer(BOOL) override { return S_OK; }
 private:
  std::atomic<ULONG> refs_{1};
};
const Value* Find(const Map& map, const char* key) {
  const auto it = map.find(Value(key));
  return it == map.end() ? nullptr : &it->second;
}
const std::string* String(const Map& map, const char* key) {
  const auto* value = Find(map, key);
  return value ? std::get_if<std::string>(value) : nullptr;
}
std::optional<int64_t> Integer(const Map& map, const char* key) {
  const auto* value = Find(map, key);
  if (value) {
    if (const auto* number = std::get_if<int64_t>(value)) return *number;
    if (const auto* number = std::get_if<int32_t>(value)) return *number;
  }
  return {};
}
void Fail(const std::unique_ptr<Result>& result) {
  result->Error("reminders_unavailable", "Could not update practice reminders.");
}
}  // namespace

// Stable, fixed reason codes for the installer cleanup-only exit status.
// Do not emit machine paths, registry contents, profile names or user data.
int InstalledIdentityStatus() noexcept {
  try {
    const auto local = Folder(FOLDERID_LocalAppData);
    const auto programs = Folder(FOLDERID_Programs);
    if (local.empty() || programs.empty()) return 20;
    const auto root = local + L"\\Programs\\OCF";
    const auto exe = root + L"\\ocf_preview.exe";
    const auto shortcut = programs + L"\\OCF Preview.lnk";
    const auto com = L"Software\\Classes\\CLSID\\" + std::wstring(kActivator) + L"\\LocalServer32";
    const auto app = L"Software\\Classes\\AppUserModelId\\" + std::wstring(kAumid);
    if (!Same(ExePath(), exe)) return 21;
    if (!ExactRegularFile(exe)) return 22;
    if (!ExactRegularFile(root + L"\\ocf-install-channel.json", true)) return 23;
    if (!ExactRegularFile(shortcut)) return 24;
    if (const int shortcut_status = ShortcutStatus(shortcut, exe)) return shortcut_status;
    if (!Same(RegistryString(com, nullptr), L"\"" + exe + L"\" " + std::wstring(kActivated))) return 26;
    if (!Same(RegistryString(app, L"CustomActivator"), kActivator)) return 27;
    return 0;
  } catch (...) { return 28; }
}
bool InstalledIdentity() noexcept { return InstalledIdentityStatus() == 0; }
int CancelBeforeUninstall() noexcept {
  const int status = InstalledIdentityStatus();
  if (status) return status;
  return ToastQueue(std::wstring(kAumid)).Cancel() ? 0 : 29;
}

struct ReminderChannel::Impl {
  HWND window;
  DWORD cookie = 0;
  ToastQueue queue{std::wstring(kAumid)};
  std::unique_ptr<flutter::MethodChannel<Value>> channel;
  std::string pending;
  bool dart_ready = false;
  explicit Impl(HWND owner) : window(owner) {
    if (!InstalledIdentity()) return;
    auto* factory = new (std::nothrow) Factory();
    if (!factory) return;
    activation_window.store(window);
    const auto hr = CoRegisterClassObject(kClsid, factory, CLSCTX_LOCAL_SERVER,
        REGCLS_MULTIPLEUSE, &cookie);
    factory->Release();
    if (FAILED(hr)) { cookie = 0; activation_window.store(nullptr); }
  }
  ~Impl() {
    activation_window.store(nullptr);
    if (cookie) CoRevokeClassObject(cookie);
    if (channel) channel->SetMethodCallHandler(nullptr);
  }
  bool Ready() const { return cookie && InstalledIdentity(); }
  void Handle(const flutter::MethodCall<Value>& call, std::unique_ptr<Result> result) {
    const auto method = call.method_name();
    if (method == "takeLaunchAction") {
      dart_ready = true;
      if (pending.empty()) result->Success();
      else { result->Success(Value(pending)); pending.clear(); }
      return;
    }
    if (method == "status") {
      const auto s = Ready() ? queue.Read() : Status{};
      result->Success(Value(Map{{Value("supported"), Value(s.available)},
          {Value("notificationsEnabled"), Value(s.enabled)},
          {Value("exactAlarmAllowed"), Value(false)}, // no Windows exact alarm permission
          {Value("recurrenceSupported"), Value(false)},
          {Value("scheduled"), Value(s.scheduled)}}));
      return;
    }
    if (method == "bedtimeSoundAvailable") { result->Success(Value(false)); return; }
    if (method == "requestExactAlarms" || method == "clearRestoreReviewReady") {
      result->Success(); return;
    }
    if (method == "requestNotifications") {
      const auto s = Ready() ? queue.RegisterIfMissing() : Status{};
      // Windows has a settings page, not an Android-style permission prompt.
      // Do not modify the user's settings or infer permission from opening it.
      if (s.available && !s.enabled) ShellExecuteW(window, L"open", L"ms-settings:notifications", nullptr, nullptr, SW_SHOWNORMAL);
      result->Success(Value(s.enabled)); return;
    }
    if (method == "previewGentleTone") {
      // The OS controls the notification sound; do not claim a sampled OCF
      // tone or actual audible delivery. The Windows UI uses explicit copy.
      result->Success(Value("interrupted")); return;
    }
    if (method == "cancelAll" || method == "cancelBedtime") {
      if (!Ready() || !queue.Cancel(method == "cancelBedtime")) Fail(result);
      else result->Success();
      return;
    }
    if (method != "replaceSchedule") { result->NotImplemented(); return; }
    if (!Ready()) { Fail(result); return; }
    const auto* input = call.arguments() ? std::get_if<Map>(call.arguments()) : nullptr;
    const auto* raw = input ? Find(*input, "requests") : nullptr;
    const auto* rows = raw ? std::get_if<flutter::EncodableList>(raw) : nullptr;
    const auto* locale = input ? String(*input, "locale") : nullptr;
    if (!input || input->size() != 2 || !rows || rows->size() > kLimit || !locale || locale->size() > 32) {
      Fail(result); return;
    }
    std::vector<Request> requested;
    for (const auto& value : *rows) {
      const auto* row = std::get_if<Map>(&value);
      if (!row || row->size() != 4) { Fail(result); return; }
      const auto* id = String(*row, "id");
      const auto* action = String(*row, "action");
      const auto* tone = String(*row, "tone");
      const auto epoch = Integer(*row, "epochMs");
      if (!id || !action || !tone || !epoch || id->size() > 64 || action->size() > 16 || tone->size() > 16) {
        Fail(result); return;
      }
      requested.push_back({*id, *action, *epoch, *tone});
    }
    if (!queue.Replace(requested, *locale)) { Fail(result); return; }
    result->Success(Value(Map{{Value("notificationsEnabled"), Value(true)},
        {Value("scheduled"), Value(static_cast<int>(requested.size()))},
        {Value("exactScheduled"), Value(0)}, {Value("inexactFallback"), Value(0)}}));
  }
};
ReminderChannel::ReminderChannel(HWND window) : impl_(std::make_unique<Impl>(window)) {}
ReminderChannel::~ReminderChannel() = default;
void ReminderChannel::Attach(flutter::BinaryMessenger* messenger) {
  impl_->channel = std::make_unique<flutter::MethodChannel<Value>>(messenger,
      "org.ocfproject.ocf/reminders", &flutter::StandardMethodCodec::GetInstance());
  impl_->channel->SetMethodCallHandler([this](const auto& call, auto result) {
    impl_->Handle(call, std::move(result));
  });
}
void ReminderChannel::Activate(WPARAM index) noexcept {
  if (index >= kActions.size() || !impl_->Ready()) return;
  try {
    impl_->pending = kActions[index];
    ShowWindow(impl_->window, SW_RESTORE);
    SetForegroundWindow(impl_->window);
    if (impl_->dart_ready && impl_->channel) {
      impl_->channel->InvokeMethod("openAction", std::make_unique<Value>(impl_->pending));
      impl_->pending.clear();
    }
  } catch (...) {}
}
}  // namespace ocf::windows_reminders
