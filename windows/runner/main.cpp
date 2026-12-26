#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <shobjidl.h>
#include <roapi.h>

#include <filesystem>
#include <string>

#include "flutter_window.h"
#include "reminder_channel.h"
#include "../../native/windows_reminders/reminder_plan.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  // Keep one WinRT apartment alive until application shutdown. The reminder
  // backend's nested scopes must not tear down UI-thread activation factories.
  struct WinRtScope {
    HRESULT hr = RoInitialize(RO_INIT_SINGLETHREADED);
    ~WinRtScope() { if (SUCCEEDED(hr)) RoUninitialize(); }
  } winrt_scope;

  const auto arguments = GetCommandLineArguments();
  if (arguments.size() == 1 && arguments[0] == "--ocf-reminders-uninstall") {
    const int status = ocf::windows_reminders::CancelBeforeUninstall();
    ::CoUninitialize();
    return status;
  }
  if (ocf::windows_reminders::InstalledIdentity()) {
    ::SetCurrentProcessExplicitAppUserModelID(ocf::windows_reminders::kAumid.data());
  }

  // Open correctly from Explorer or a shortcut with a different working directory.
  std::wstring exe_path(32768, L'\0');
  const DWORD path_length = ::GetModuleFileNameW(
      nullptr, exe_path.data(), static_cast<DWORD>(exe_path.size()));
  if (!path_length || path_length >= exe_path.size()) {
    ::CoUninitialize();
    return EXIT_FAILURE;
  }
  exe_path.resize(path_length);
  flutter::DartProject project(
      (std::filesystem::path(exe_path).parent_path() / L"data").wstring());

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"OCF Preview", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
