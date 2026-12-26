// SPDX-License-Identifier: Apache-2.0
#ifndef RUNNER_REMINDER_CHANNEL_H_
#define RUNNER_REMINDER_CHANNEL_H_
#include <windows.h>
#include <flutter/binary_messenger.h>
#include <memory>

namespace ocf::windows_reminders {
inline constexpr UINT kActivationMessage = WM_APP + 37;
inline constexpr UINT kReminderResultMessage = WM_APP + 38;
// Validate the fixed per-user Setup path, exact marker, shortcut properties
// and registration. Never create any of them from a portable execution.
bool InstalledIdentity() noexcept;
// Only the installed uninstaller invokes this, before deleting registration.
int CancelBeforeUninstall() noexcept;
class ReminderChannel {
 public:
  explicit ReminderChannel(HWND window);
  ~ReminderChannel();
  ReminderChannel(const ReminderChannel&) = delete;
  ReminderChannel& operator=(const ReminderChannel&) = delete;
  void Attach(flutter::BinaryMessenger* messenger);
  void Activate(WPARAM action_index) noexcept;
  void Complete() noexcept;
 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};
}  // namespace ocf::windows_reminders
#endif
