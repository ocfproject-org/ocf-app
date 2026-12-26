// SPDX-License-Identifier: Apache-2.0
#include "../../../native/windows_reminders/reminder_plan.h"
#include <iostream>
int main() {
  using namespace ocf::windows_reminders;
  const int64_t now = 1798243200000;
  const Request morning{Id("morning", now + kDayMs), "morning", now + kDayMs, "device"};
  const Request dream{Id("dream", now + 29*kDayMs), "dream", now + 29*kDayMs, "device"};
  if (!Valid({morning, dream}, now) || Valid({morning, morning}, now)) return 1;
  auto bad = morning; bad.id = "ocf.practice.once.morning.1";
  if (Valid({bad}, now)) return 2;
  bad = morning; bad.tone = "clip-1234567890abcdef12345678";
  if (Valid({bad}, now)) return 3;
  bad = morning; bad.epoch_ms = now; bad.id = Id(bad.action, bad.epoch_ms);
  if (Valid({bad}, now)) return 4;
  bad = morning; bad.epoch_ms = now + 19*kDayMs; bad.id = Id(bad.action, bad.epoch_ms);
  if (Valid({bad}, now)) return 5;
  if (!Owns(Group("morning"), morning.id, false) || Owns(Group("morning"), morning.id, true) ||
      Owns(Group("bedtime"), morning.id, false) || Owns(Group("morning"), morning.id + "x", false) ||
      Owns("foreign", morning.id, false)) return 6;
  if (ActionFromActivation(L"ocf.practice.open.bedtime") != "bedtime" ||
      !ActionFromActivation(L"ocf.practice.open.bedtime;exec").empty()) return 7;
  if (LocalizedCopy("fr", "morning").title != L"Rappel quotidien de Ma routine du matin" ||
      LocalizedCopy("pt-BR", "dream").body != L"Abra o OCF para praticar." ||
      LocalizedCopy("es", "bedtime").title != L"Señales nocturnas") return 8;
  if (Valid(std::vector<Request>(kLimit+1, morning), now)) return 9;
  std::cout << "WINDOWS_REMINDER_PLAN_PASS strict rows, limits, ownership, locale, route allowlist\n";
  return 0;
}
