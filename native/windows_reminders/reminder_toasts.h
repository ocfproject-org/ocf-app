// SPDX-License-Identifier: Apache-2.0
#ifndef OCF_WINDOWS_REMINDER_TOASTS_H_
#define OCF_WINDOWS_REMINDER_TOASTS_H_
#include "reminder_plan.h"
#include <utility>

namespace ocf::windows_reminders {
struct Failure { const char* stage = "none"; int32_t code = 0; };
// Diagnostic witness is thread-local and contains only fixed operation and HRESULT.
Failure LastFailure() noexcept;
struct Status { bool available = false; bool enabled = false; int scheduled = 0; };
// The caller must establish the per-user Setup identity independently. This
// class binds to precisely one AUMID and never touches registry or permissions.
class ToastQueue {
 public:
  explicit ToastQueue(std::wstring aumid) : aumid_(std::move(aumid)) {}
  Status Read() const noexcept;
  // Only an explicit user request may initialize a fresh OS identity.
  // This is registration, not a permission override.
  Status RegisterIfMissing() const noexcept;
  bool Replace(const std::vector<Request>& rows, std::string_view locale) const noexcept;
  bool Cancel(bool bedtime_only = false) const noexcept;
 private:
  const std::wstring aumid_;
};
}  // namespace ocf::windows_reminders
#endif
