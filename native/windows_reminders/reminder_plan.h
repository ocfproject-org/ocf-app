// SPDX-License-Identifier: Apache-2.0
#ifndef OCF_WINDOWS_REMINDER_PLAN_H_
#define OCF_WINDOWS_REMINDER_PLAN_H_

#include <array>
#include <cstdint>
#include <set>
#include <stdexcept>
#include <string>
#include <string_view>
#include <vector>

namespace ocf::windows_reminders {
inline constexpr size_t kLimit = 600;
inline constexpr int64_t kDayMs = 86400000;
inline constexpr std::wstring_view kAumid = L"OCFProject.OCF.Windows.User.Reminders";
inline constexpr std::wstring_view kActivator = L"{A592E120-3E69-4078-B87D-2BFD773FEA41}";
inline constexpr std::wstring_view kActivated = L"--ocf-reminder-activated";
inline constexpr std::array<std::string_view, 5> kActions{
    "affirmations", "morning", "reality", "dream", "bedtime"};

struct Request {
  std::string id;
  std::string action;
  int64_t epoch_ms;
  std::string tone;
};
inline bool IsAction(std::string_view action) {
  for (auto value : kActions) if (action == value) return true;
  return false;
}
inline std::string Id(std::string_view action, int64_t epoch) {
  return "ocf.practice.once." + std::string(action) + "." + std::to_string(epoch);
}
inline std::string Group(std::string_view action) {
  return "ocf.practice." + std::string(action);
}
inline bool Owns(std::string_view group, std::string_view tag, bool bedtime_only) {
  for (auto action : kActions) {
    if ((bedtime_only && action != "bedtime") || group != Group(action)) continue;
    const auto prefix = "ocf.practice.once." + std::string(action) + ".";
    if (tag.size() <= prefix.size() || tag.size() > 64 ||
        tag.substr(0, prefix.size()) != prefix) return false;
    for (char c : tag.substr(prefix.size())) if (c < '0' || c > '9') return false;
    return true;
  }
  return false;
}
inline std::string ActionFromActivation(std::wstring_view arguments) {
  for (auto action : kActions) {
    const std::wstring candidate = L"ocf.practice.open." +
        std::wstring(action.begin(), action.end());
    if (arguments == candidate) return std::string(action);
  }
  return {};
}
inline bool Valid(const std::vector<Request>& rows, int64_t now) {
  if (rows.size() > kLimit) return false;
  std::set<std::string> seen;
  for (const auto& row : rows) {
    if (!IsAction(row.action) || row.tone != "device" || row.epoch_ms <= now ||
        row.epoch_ms > now + (row.action == "dream" ? 30 : 18) * kDayMs ||
        row.id != Id(row.action, row.epoch_ms) || row.id.size() > 64 ||
        !seen.insert(row.id).second) return false;
  }
  return true;
}
struct Copy { std::wstring_view title; std::wstring_view body; };
// Fixed public UI labels, matching Apple. No custom checks, file paths,
// private script text, backups or private affirmations enter OS notifications.
inline Copy LocalizedCopy(std::string_view locale, std::string_view action) {
  static constexpr std::array<std::array<std::wstring_view, 6>, 5> labels{{
    {{L"Daily affirmation reminder", L"Daily My Morning reminder", L"Reality checks", L"Dream reminder", L"Bedtime cues", L"Open OCF to practice."}},
    {{L"Recordatorio diario de afirmaciones", L"Recordatorio diario de Mi mañana", L"Pruebas de realidad", L"Recordatorio de sueños", L"Señales nocturnas", L"Abre OCF para practicar."}},
    {{L"Lembrete diário de afirmações", L"Lembrete diário de Minha manhã", L"Testes de realidade", L"Lembrete de sonhos", L"Sinais noturnos", L"Abra o OCF para praticar."}},
    {{L"Rappel quotidien d’affirmations", L"Rappel quotidien de Ma routine du matin", L"Tests de réalité", L"Rappel de rêve", L"Signaux du coucher", L"Ouvrez OCF pour pratiquer."}},
    {{L"每日肯定语提醒", L"每日“我的早晨”提醒", L"现实检验", L"梦境提醒", L"睡前提示音", L"打开 OCF 进行练习。"}},
  }};
  const size_t language = locale == "es" ? 1 : locale == "pt-BR" ? 2 : locale == "fr" ? 3 : locale == "zh-Hans" ? 4 : 0;
  for (size_t i = 0; i < kActions.size(); ++i) {
    if (action == kActions[i]) return {labels[language][i], labels[language][5]};
  }
  throw std::invalid_argument("Unknown reminder action");
}
}  // namespace ocf::windows_reminders
#endif
