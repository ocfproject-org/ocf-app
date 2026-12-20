#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "win32_window.h"
#ifdef OCF_MAIN_PROJECTM_WINDOWS
#include "eyes_open_motion_choice_channel.h"
#include "eyes_open_windows.h"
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
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
#ifdef OCF_MAIN_PROJECTM_WINDOWS
  std::unique_ptr<EyesOpenWindows> eyes_open_;
  std::unique_ptr<EyesOpenMotionChoiceChannel> motion_choice_;
#endif
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
