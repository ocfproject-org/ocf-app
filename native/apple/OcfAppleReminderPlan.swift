// SPDX-License-Identifier: Apache-2.0
import Foundation
import UserNotifications

/// Validation and fixed public-only content, shared by both Apple runners.
enum OcfAppleReminderPlan {
  static let prefix = "ocf.practice."
  static let actions: Set<String> = ["affirmations", "morning", "reality", "dream", "bedtime"]

  static func soundName(_ tone: String) -> String? {
    switch tone {
    case "soft-chime": return "ocf_soft_chime"
    case "soft-bell": return "ocf_soft_bell"
    default: return nil
    }
  }

  enum PlanError: Error { case invalidCount, invalidShape, invalidWall, invalidEpoch, noTrigger, missingSound }
  static func makeRequests(_ rows: [[String: Any]], locale: String,
                           soundAvailable: (String) -> Bool = { Bundle.main.url(forResource: $0, withExtension: "wav") != nil }) throws -> [UNNotificationRequest] {
    guard rows.count <= 60 else { throw PlanError.invalidCount }
    var seen = Set<String>()
    let now = Date().timeIntervalSince1970 * 1000
    return try rows.map { row in
      guard row.count == 4, let id = row["id"] as? String,
            let action = row["action"] as? String, actions.contains(action),
            let tone = row["tone"] as? String,
            ["device", "soft-chime", "soft-bell"].contains(tone),
            seen.insert(id).inserted else { throw PlanError.invalidShape }
      let trigger: UNCalendarNotificationTrigger
      if let minute = row["minute"] as? Int {
        guard (0..<1440).contains(minute), action != "dream",
              id == "\(prefix)wall.\(action).\(minute)" else { throw PlanError.invalidWall }
        trigger = UNCalendarNotificationTrigger(
          dateMatching: DateComponents(hour: minute / 60, minute: minute % 60), repeats: true)
      } else if let epoch = row["epochMs"] as? Int64 {
        guard ["dream", "reality"].contains(action), Double(epoch) > now,
              Double(epoch) <= now + 31 * 86400 * 1000,
              id == "\(prefix)once.\(action).\(epoch)" else { throw PlanError.invalidEpoch }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        var components = utc.dateComponents([.year, .month, .day, .hour, .minute, .second],
          from: Date(timeIntervalSince1970: Double(epoch) / 1000))
        components.timeZone = utc.timeZone
        trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
      } else { throw PlanError.invalidShape }
      guard trigger.nextTriggerDate() != nil else { throw PlanError.noTrigger }
      let content = UNMutableNotificationContent()
      content.title = copy(locale, action: action)
      content.body = copy(locale, action: "open")
      // Always use fixed localized public copy. Never embed user scripts,
      // selected custom check text, media names, paths or backup data.
      content.userInfo = ["ocfPracticeAction": action]
      if let name = soundName(tone) {
        guard soundAvailable(name) else { throw PlanError.missingSound }
        content.sound = UNNotificationSound(named: UNNotificationSoundName(rawValue: name + ".wav"))
      } else {
        content.sound = .default
      }
      return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }
  }

  // Fixed built-in copy generated from the corresponding UI labels, plus
  // a generic action. App locale follows the admitted Flutter locale.
  private static func copy(_ locale: String, action: String) -> String {
    let key = ["en", "es", "pt-BR", "fr", "zh-Hans"].contains(locale) ? locale : "en"
    return Self.copyTable[key]?[action] ?? Self.copyTable["en"]![action]!
  }

  private static let copyTable: [String: [String: String]] = [
    "en": [
      "affirmations": "Daily affirmation reminder",
      "morning": "Daily My Morning reminder",
      "reality": "Reality checks",
      "bedtime": "Bedtime cues",
      "dream": "Dream reminder",
      "open": "Open OCF to practice.",
    ],
    "es": [
      "affirmations": "Recordatorio diario de afirmaciones",
      "morning": "Recordatorio diario de Mi mañana",
      "reality": "Pruebas de realidad",
      "bedtime": "Señales nocturnas",
      "dream": "Recordatorio de sueños",
      "open": "Abre OCF para practicar.",
    ],
    "pt-BR": [
      "affirmations": "Lembrete diário de afirmações",
      "morning": "Lembrete diário de Minha manhã",
      "reality": "Testes de realidade",
      "bedtime": "Sinais noturnos",
      "dream": "Lembrete de sonhos",
      "open": "Abra o OCF para praticar.",
    ],
    "fr": [
      "affirmations": "Rappel quotidien d’affirmations",
      "morning": "Rappel quotidien de Ma routine du matin",
      "reality": "Tests de réalité",
      "bedtime": "Signaux du coucher",
      "dream": "Rappel de rêve",
      "open": "Ouvrez OCF pour pratiquer.",
    ],
    "zh-Hans": [
      "affirmations": "每日肯定语提醒",
      "morning": "每日“我的早晨”提醒",
      "reality": "现实检验",
      "dream": "梦境提醒",
      "bedtime": "睡前提示音",
      "open": "打开 OCF 进行练习。",
    ],
  ]
}
