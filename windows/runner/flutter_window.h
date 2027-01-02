#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "win32_window.h"
#include "reminder_channel.h"
#include "../../native/guided_desktop/display_awake_claims.h"
#ifdef OCF_DESKTOP_GUIDED_HOST
#include "guided_desktop_host.h"
#endif

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void SyncGuidedDisplay();
  ocf::guided::DisplayAwakeClaims awake_claims_;
  bool awake_applied_ = false;

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::unique_ptr<ocf::windows_reminders::ReminderChannel> reminders_;
#ifdef OCF_DESKTOP_GUIDED_HOST
  std::unique_ptr<ocf::guided::WindowsHost> guided_host_;
#endif
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
