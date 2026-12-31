#include "flutter_window.h"

#include <optional>
#include <shellapi.h>
#include <shobjidl.h>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"

#include "setup_update_cleanup.h"
#include "setup_update_launch.h"



FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  reminders_ = std::make_unique<ocf::windows_reminders::ReminderChannel>(GetHandle());
  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
#ifdef OCF_DESKTOP_GUIDED_HOST
  guided_host_=std::make_unique<ocf::guided::WindowsHost>();
  if(!guided_host_->Attach(flutter_controller_->engine()))guided_host_.reset();
#endif
  reminders_->Attach(flutter_controller_->engine()->messenger());
  flutter::MethodChannel<flutter::EncodableValue> awake_channel(
      flutter_controller_->engine()->messenger(), "org.ocfproject.ocf/guided-screen-awake",
      &flutter::StandardMethodCodec::GetInstance());
  awake_channel.SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() != "set") { result->NotImplemented();return; }
    const auto* args = call.arguments() ? std::get_if<flutter::EncodableMap>(call.arguments()) : nullptr;
    if (!args) { result->Error("invalid_claim","Invalid guided screen-awake claim.");return; }
    auto o=args->find(flutter::EncodableValue("owner")), e=args->find(flutter::EncodableValue("enabled"));
    int64_t owner=0;
    if(o!=args->end()) { if(auto n=std::get_if<int32_t>(&o->second)) owner=*n; else if(auto wide_owner=std::get_if<int64_t>(&o->second)) owner=*wide_owner; }
    const auto* enabled=e==args->end()?nullptr:std::get_if<bool>(&e->second);
    if(!enabled || !awake_claims_.Set(owner,*enabled)) { result->Error("invalid_claim","Invalid guided screen-awake claim.");return; }
    awake_claims_.SetForeground(GetActiveWindow()==GetHandle() && !IsIconic(GetHandle()));
    SyncGuidedDisplay();result->Success();
  });
  flutter::MethodChannel<flutter::EncodableValue> locale_channel(
      flutter_controller_->engine()->messenger(), "org.ocfproject.ocf/desktop-locale",
      &flutter::StandardMethodCodec::GetInstance());
  locale_channel.SetMethodCallHandler([](const auto& call, auto result) {
    if (call.method_name() != "regularLocaleEvidence") {
      result->NotImplemented();
      return;
    }
#ifdef OCF_DESKTOP_LOCALE_EVIDENCE
    const flutter::EncodableMap evidence{
      {flutter::EncodableValue("channel"), flutter::EncodableValue(OCF_DESKTOP_LOCALE_CHANNEL)},
      {flutter::EncodableValue("package"), flutter::EncodableValue(OCF_DESKTOP_LOCALE_PACKAGE)},
      {flutter::EncodableValue("appRevision"), flutter::EncodableValue(OCF_DESKTOP_LOCALE_REVISION)},
      {flutter::EncodableValue("versionName"), flutter::EncodableValue(OCF_DESKTOP_LOCALE_VERSION)},
      {flutter::EncodableValue("versionCode"), flutter::EncodableValue(OCF_DESKTOP_LOCALE_BUILD)},
      {flutter::EncodableValue("receiptSha256"), flutter::EncodableValue(OCF_DESKTOP_LOCALE_DIGEST)},
    };
    result->Success(flutter::EncodableValue(evidence));
#else
    result->Success();
#endif
  });
  flutter::MethodChannel<flutter::EncodableValue> setup_channel(
      flutter_controller_->engine()->messenger(), "ocf/windows-setup-update",
      &flutter::StandardMethodCodec::GetInstance());
  setup_channel.SetMethodCallHandler(
      [owner = GetHandle(), launcher = ocf::setup_update::SetupLaunch(),
       checked_path = std::wstring{}](const auto& call, auto result) mutable {
        if (call.method_name() == "pollSetupOpen") {
          result->Success(flutter::EncodableValue(launcher.Poll()));
          return;
        }
        if (call.method_name() == "holdInstallMutex") {
          // Inno Setup checks for this exact session-local object. Keep the
          // handle until process exit, including any shutdown work.
          static HANDLE install_mutex =
              CreateMutexW(nullptr, FALSE, L"Local\\OCFProject.OCF.Windows.User.Update");
          result->Success(flutter::EncodableValue(install_mutex != nullptr));
          return;
        }
        const bool reclaim = call.method_name() == "reclaimCompletedSetup";
        const bool launch = call.method_name() == "beginSetupOpen";
        if (call.method_name() != "attachmentSave" && !reclaim && !launch) {
          result->NotImplemented();
          return;
        }
        const auto* payload = std::get_if<flutter::EncodableMap>(call.arguments());
        if (!payload) {
          result->Success(flutter::EncodableValue(false));
          return;
        }
        auto string_value = [payload](const char* key) {
          const auto it = payload->find(flutter::EncodableValue(key));
          return it == payload->end() ? nullptr :
                 std::get_if<std::string>(&it->second);
        };
        const auto* path = string_value("path");
        const auto* source = string_value("source");
        if (!path || path->find('\0') != std::string::npos ||
            (!reclaim && !launch && (!source || source->find('\0') != std::string::npos))) {
          result->Success(flutter::EncodableValue(false));
          return;
        }
        auto wide = [](const std::string& input) -> std::wstring {
          int length = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS,
                                           input.c_str(), -1, nullptr, 0);
          if (length <= 1) return {};
          std::wstring text(length, L'\0');
          if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, input.c_str(),
                                   -1, text.data(), length)) return {};
          text.pop_back();
          return text;
        };
        const auto local = wide(*path);
        if (reclaim) {
          result->Success(flutter::EncodableValue(ocf::setup_update::ReclaimCompletedSetup(local)));
          return;
        }
        if (launch) {
          const bool admitted = !local.empty() && local == checked_path;
          if (admitted) checked_path.clear();
          result->Success(flutter::EncodableValue(admitted && launcher.Begin(owner, local)));
          return;
        }
        checked_path.clear();
        const auto origin = wide(*source);
        IAttachmentExecute* attachment = nullptr;
        HRESULT hr = CoCreateInstance(CLSID_AttachmentServices, nullptr,
                                      CLSCTX_INPROC_SERVER,
                                      IID_PPV_ARGS(&attachment));
        if (SUCCEEDED(hr)) {
          // Stable, app-specific identifier for Windows attachment policy.
          static const GUID client = {0x20893b86, 0x05ca, 0x4b10,
              {0xa1, 0x24, 0x9e, 0x0f, 0x47, 0x12, 0xd8, 0x91}};
          hr = attachment->SetClientGuid(client);
          if (SUCCEEDED(hr)) hr = attachment->SetLocalPath(local.c_str());
          if (SUCCEEDED(hr)) hr = attachment->SetSource(origin.c_str());
          if (SUCCEEDED(hr)) hr = attachment->Save();
          attachment->Release();
        }
        if (SUCCEEDED(hr)) checked_path = local;
        result->Success(flutter::EncodableValue(SUCCEEDED(hr)));
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::SyncGuidedDisplay() {
  const bool desired=awake_claims_.Desired();
  if (desired==awake_applied_) return;
  // This UI thread owns a temporary display-only request, never system sleep.
  if (SetThreadExecutionState(desired ? ES_CONTINUOUS | ES_DISPLAY_REQUIRED : ES_CONTINUOUS)) awake_applied_=desired;
}

void FlutterWindow::OnDestroy() {
  awake_claims_.Clear();SyncGuidedDisplay();
#ifdef OCF_DESKTOP_GUIDED_HOST
  guided_host_.reset();
#endif
  reminders_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_ACTIVATE || message == WM_SIZE) {
    const bool active = message==WM_ACTIVATE ? LOWORD(wparam)!=WA_INACTIVE : GetActiveWindow()==hwnd;
    awake_claims_.SetForeground(active && !IsIconic(hwnd) && !(message==WM_SIZE && wparam==SIZE_MINIMIZED));
    SyncGuidedDisplay();
  }
  if (message == ocf::windows_reminders::kActivationMessage && reminders_) {
    reminders_->Activate(wparam);
    return 0;
  }
  if (message == ocf::windows_reminders::kReminderResultMessage && reminders_) {
    reminders_->Complete();
    return 0;
  }
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
