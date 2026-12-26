// SPDX-License-Identifier: Apache-2.0
#include "reminder_toasts.h"
#include <chrono>
#ifdef OCF_REMINDER_NATIVE_PROBE
#include <cstdio>
#endif
#include <optional>
#include <map>
#include <windows.h>
#include <roapi.h>
#include <sddl.h>
#include <winrt/Windows.Data.Xml.Dom.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.UI.Notifications.h>

namespace ocf::windows_reminders {
namespace {
using namespace winrt::Windows::UI::Notifications;
using winrt::Windows::Data::Xml::Dom::XmlDocument;
using winrt::Windows::Foundation::DateTime;
// Compile breadcrumbs only into the standalone credential-free test probe,
// never production app logging; names contain no personal data.
void Witness(const char* stage) noexcept {
#ifdef OCF_REMINDER_NATIVE_PROBE
  std::fprintf(stderr, "WINDOWS_REMINDER_NATIVE_STAGE %s\n", stage);
  std::fflush(stderr);
#else
  (void)stage;
#endif
}
thread_local Failure failure{};
void Mark(const char* stage, int32_t code = 0) noexcept { failure = {stage, code}; }
constexpr int64_t kEpochTicks = 116444736000000000LL;
struct Apartment {
  HRESULT status = RoInitialize(RO_INIT_SINGLETHREADED);
  ~Apartment() { if (SUCCEEDED(status)) RoUninitialize(); }
};
// Serialize all operations on the OS-owned queue across OCF processes in
// this user's session, including installer cleanup. No registry, background
// service, task scheduler or machine-global state is created.
class QueueLock {
 public:
  QueueLock() {
    struct Token { HANDLE h = nullptr; ~Token() { if (h) CloseHandle(h); } } token;
    if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token.h)) return;
    DWORD size = 0;
    GetTokenInformation(token.h, TokenUser, nullptr, 0, &size);
    if (!size || size > 4096) return;
    std::vector<BYTE> data(size);
    if (!GetTokenInformation(token.h, TokenUser, data.data(), size, &size)) return;
    struct SidText { LPWSTR p = nullptr; ~SidText() { if (p) LocalFree(p); } } sid;
    if (!ConvertSidToStringSidW(reinterpret_cast<const TOKEN_USER*>(data.data())->User.Sid, &sid.p)) return;
    std::wstring name = L"Local\\OCFProject.OCF.Windows.User.Reminders.Queue.";
    name += sid.p;
    handle_ = CreateMutexW(nullptr, FALSE, name.c_str());
    if (!handle_) return;
    const DWORD result = WaitForSingleObject(handle_, 10000);
    acquired_ = result == WAIT_OBJECT_0 || result == WAIT_ABANDONED;
  }
  ~QueueLock() {
    if (acquired_) ReleaseMutex(handle_);
    if (handle_) CloseHandle(handle_);
  }
  QueueLock(const QueueLock&) = delete;
  QueueLock& operator=(const QueueLock&) = delete;
  explicit operator bool() const noexcept { return acquired_; }
 private:
  HANDLE handle_ = nullptr;
  bool acquired_ = false;
};
int64_t NowMs() {
  return std::chrono::duration_cast<std::chrono::milliseconds>(
      std::chrono::system_clock::now().time_since_epoch()).count();
}
DateTime At(int64_t epoch_ms) {
  return DateTime{winrt::clock::duration{epoch_ms * 10000 + kEpochTicks}};
}
int64_t Epoch(DateTime date) {
  return (date.time_since_epoch().count() - kEpochTicks) / 10000;
}
std::string Narrow(const winrt::hstring& value) { return winrt::to_string(value); }
std::wstring Wide(std::string_view value) { return {value.begin(), value.end()}; }
std::wstring EscapeXml(std::wstring_view value) {
  std::wstring escaped;
  for (wchar_t c : value) {
    switch (c) {
      case L'&': escaped += L"&amp;"; break;
      case L'<': escaped += L"&lt;"; break;
      case L'>': escaped += L"&gt;"; break;
      case L'"': escaped += L"&quot;"; break;
      case L'\'': escaped += L"&apos;"; break;
      default: escaped += c;
    }
  }
  return escaped;
}
XmlDocument Xml(std::string_view locale, std::string_view action) {
  Witness("make-xml");
  const auto copy = LocalizedCopy(locale, action);
  Witness("make-xml-labels");
  XmlDocument doc;
  Witness("make-xml-document");
  // Escape fixed localized labels and use one complete XML document instead
  // of dereferencing projected XML node interfaces that may be null. No
  // user text, arbitrary action, images, script or custom audio are accepted.
  const auto launch = L"ocf.practice.open." + Wide(action);
  Witness("make-xml-launch");
  const auto title = EscapeXml(copy.title);
  Witness("make-xml-title");
  const auto body = EscapeXml(copy.body);
  Witness("make-xml-body");
  const auto xml = L"<toast launch=\"" + launch + L"\"><visual><binding template=\"ToastGeneric\"><text>" +
      title + L"</text><text>" + body + L"</text></binding></visual></toast>";
  Witness("make-load-xml");
  doc.LoadXml(winrt::hstring(xml));
  Witness("make-xml-complete");
  return doc;
}
bool Owned(const ScheduledToastNotification& t, bool bedtime_only = false) {
  return Owns(Narrow(t.Group()), Narrow(t.Tag()), bedtime_only);
}
using Schedule = std::vector<ScheduledToastNotification>;
Schedule Pending(const ToastNotifier& notifier, bool bedtime_only = false) {
  Schedule found;
  for (const auto& t : notifier.GetScheduledToastNotifications()) {
    if (Owned(t, bedtime_only)) found.push_back(t);
  }
  return found;
}
void RemoveHistory(const std::wstring& aumid, bool bedtime_only) {
  auto history = ToastNotificationManager::History();
  for (const auto& t : history.GetHistory(aumid)) {
    if (Owns(Narrow(t.Group()), Narrow(t.Tag()), bedtime_only)) {
      history.Remove(t.Tag(), t.Group(), aumid);
    }
  }
}
// The official CommunityToolkit compatibility implementation primes an
// identity-less app by showing and immediately removing one suppressed toast
// before its first schedule. Do this only during an explicit nonempty
// replacement (never during status/startup/cancel). It is silent, public copy,
// expires in 15s, and has its own exact tag/group, separate from real reminders.
void Prime(const ToastNotifier& notifier, const std::wstring& aumid) {
  Witness("prime-xml");
  XmlDocument doc;
  doc.LoadXml(L"<toast><visual><binding template=\"ToastGeneric\"><text>OCF</text></binding></visual><audio silent=\"true\"/></toast>");
  Witness("prime-toast-constructor");
  ToastNotification toast(doc);
  Witness("prime-suppress");
  toast.SuppressPopup(true);
  Witness("prime-tag");
  toast.Tag(L"ocf-prime");
  Witness("prime-group");
  toast.Group(L"ocf.practice.registration");
  Witness("prime-expiration");
  toast.ExpirationTime(winrt::box_value(At(NowMs() + 15000)).as<winrt::Windows::Foundation::IReference<DateTime>>());
  Witness("prime-show");
  notifier.Show(toast);
  Witness("prime-remove");
  ToastNotificationManager::History().Remove(toast.Tag(), toast.Group(), aumid);
  Witness("prime-complete");
}
ScheduledToastNotification Make(const Request& r, std::string_view locale) {
  const auto doc = Xml(locale, r.action);
  Witness("make-scheduled-toast");
  ScheduledToastNotification t(doc, At(r.epoch_ms));
  Witness("make-tag");
  t.Tag(winrt::hstring(Wide(r.id)));
  Witness("make-group");
  t.Group(winrt::hstring(Wide(Group(r.action))));
  Witness("make-complete");
  return t;
}
std::optional<NotificationSetting> Setting(const ToastNotifier& notifier) {
  Witness("setting-query");
  try { return notifier.Setting(); }
  catch (const winrt::hresult_error& e) {
    // A fresh installed Win32 AUMID is not yet known to the notification
    // platform. This is not equivalent to a registered disabled setting.
    if (e.code().value == HRESULT_FROM_WIN32(ERROR_NOT_FOUND)) return {};
    throw;
  }
}
bool Exact(const Schedule& actual, const std::vector<Request>& rows) {
  if (actual.size() != rows.size()) return false;
  // Cross the WinRT ABI once per field per toast, not once for every pair of
  // rows (a 600-row queue otherwise performs hundreds of thousands of calls).
  std::map<std::string, std::pair<std::string, int64_t>> records;
  for (const auto& t : actual) {
    if (!records.emplace(Narrow(t.Tag()), std::make_pair(Narrow(t.Group()), Epoch(t.DeliveryTime()))).second) return false;
  }
  for (const auto& r : rows) {
    const auto it = records.find(r.id);
    if (it == records.end() || it->second.first != Group(r.action) || it->second.second != r.epoch_ms) return false;
  }
  return true;
}
}  // namespace

Failure LastFailure() noexcept { return failure; }

Status ToastQueue::Read() const noexcept {
  Witness("read-start");
  try {
    QueueLock lock;
    if (!lock) return {};
    Apartment apartment;
    if (FAILED(apartment.status)) return {};
    auto notifier = ToastNotificationManager::CreateToastNotifier(aumid_);
    const auto pending = Pending(notifier);
    return {true, Setting(notifier) == NotificationSetting::Enabled,
        static_cast<int>(pending.size())};
  } catch (...) { return {}; }
}
Status ToastQueue::RegisterIfMissing() const noexcept {
  Witness("register-start");
  Mark("none");
  const char* stage = "registration-queue-lock";
  try {
    QueueLock lock;
    if (!lock) { Mark(stage, HRESULT_FROM_WIN32(ERROR_BUSY)); return {}; }
    stage = "registration-apartment";
    Apartment apartment;
    if (FAILED(apartment.status)) { Mark(stage, apartment.status); return {}; }
    stage = "registration-notifier";
    auto notifier = ToastNotificationManager::CreateToastNotifier(aumid_);
    stage = "registration-setting";
    auto setting = Setting(notifier);
    if (!setting) {
      stage = "registration-prime";
      Prime(notifier, aumid_);
      stage = "registration-setting-after-prime";
      setting = Setting(notifier);
      if (!setting) { Mark(stage, HRESULT_FROM_WIN32(ERROR_NOT_FOUND)); return {}; }
    }
    stage = "registration-pending";
    return {true, setting == NotificationSetting::Enabled,
        static_cast<int>(Pending(notifier).size())};
  } catch (const winrt::hresult_error& e) { Mark(stage, e.code().value); return {}; }
  catch (...) { Mark(stage, E_FAIL); return {}; }
}
bool ToastQueue::Replace(const std::vector<Request>& rows, std::string_view locale) const noexcept {
  Witness("replace-start");
  const char* stage = "queue-lock";
  Mark("none");
  try {
    QueueLock lock;
    if (!lock) { Mark(stage, HRESULT_FROM_WIN32(ERROR_BUSY)); return false; }
    stage = "apartment";
    Apartment apartment;
    if (FAILED(apartment.status)) { Mark(stage, apartment.status); return false; }
    stage = "validation";
    if (!Valid(rows, NowMs())) { Mark(stage, E_INVALIDARG); return false; }
    stage = "notifier";
    auto notifier = ToastNotificationManager::CreateToastNotifier(aumid_);
    stage = "setting";
    // The explicit replacement may initialize an unregistered Win32 AUMID,
    // but must never prime a known disabled setting or an empty schedule.
    auto setting = Setting(notifier);
    bool primed = false;
    if (!setting && !rows.empty()) {
      stage = "unregistered-prime";
      Prime(notifier, aumid_);
      primed = true;
      stage = "setting-after-prime";
      setting = Setting(notifier);
    }
    if (!setting) { Mark(stage, HRESULT_FROM_WIN32(ERROR_NOT_FOUND)); return false; }
    if (*setting != NotificationSetting::Enabled) { Mark(stage, static_cast<int32_t>(*setting)); return false; }
    stage = "pending";
    Witness(stage);
    const auto old = Pending(notifier);
    // Build all immutable requests before any mutation; guard OS quota (4096).
    stage = "quota";
    Witness(stage);
    if (notifier.GetScheduledToastNotifications().Size() - old.size() + rows.size() > 4096) { Mark(stage); return false; }
    stage = "build";
    Witness(stage);
    Schedule next;
    for (const auto& r : rows) next.push_back(Make(r, locale));
    stage = "prime";
    if (!primed && old.empty() && !next.empty()) Prime(notifier, aumid_);
    try {
      stage = "remove-old";
      Witness(stage);
      for (const auto& t : old) notifier.RemoveFromSchedule(t);
      stage = "add-to-schedule";
      Witness(stage);
      for (const auto& t : next) notifier.AddToSchedule(t);
      stage = "readback";
      Witness(stage);
      if (!Exact(Pending(notifier), rows)) throw std::runtime_error("Schedule receipt mismatch");
      // Clear only delivered reminders whose action is no longer enabled.
      stage = "history";
      Witness(stage);
      auto history = ToastNotificationManager::History();
      for (const auto& t : history.GetHistory(aumid_)) {
        const auto group = Narrow(t.Group());
        if (!Owns(group, Narrow(t.Tag()), false)) continue;
        bool enabled = false;
        for (const auto& row : rows) if (group == Group(row.action)) enabled = true;
        if (!enabled) history.Remove(t.Tag(), t.Group(), aumid_);
      }
      return true;
    } catch (...) {
      // Best effort rollback of only owned future records; never announce
      // success if OS rejects a request or readback doesn't match.
      int32_t code = E_FAIL;
      try { throw; } catch (const winrt::hresult_error& e) { code = e.code().value; } catch (...) {}
      Mark(stage, code);
      try {
        for (const auto& t : Pending(notifier)) notifier.RemoveFromSchedule(t);
        for (const auto& t : old) if (Epoch(t.DeliveryTime()) > NowMs()) notifier.AddToSchedule(t);
      } catch (...) {}
      return false;
    }
  } catch (const winrt::hresult_error& e) { Mark(stage, e.code().value); return false; }
  catch (...) { Mark(stage, E_FAIL); return false; }
}
bool ToastQueue::Cancel(bool bedtime_only) const noexcept {
  try {
    QueueLock lock;
    if (!lock) return false;
    Apartment apartment;
    if (FAILED(apartment.status)) return false;
    auto notifier = ToastNotificationManager::CreateToastNotifier(aumid_);
    for (const auto& t : Pending(notifier, bedtime_only)) notifier.RemoveFromSchedule(t);
    RemoveHistory(aumid_, bedtime_only);
    return Pending(notifier, bedtime_only).empty();
  } catch (...) { return false; }
}
}  // namespace ocf::windows_reminders
