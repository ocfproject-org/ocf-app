// SPDX-License-Identifier: Apache-2.0
import Foundation
import UserNotifications

@main
struct Probe {
  static func main() throws {
    let base: [String: Any] = [
      "id": "ocf.practice.wall.morning.450", "action": "morning",
      "minute": 450, "tone": "device",
    ]
    let epoch = Int64(Date().addingTimeInterval(7200).timeIntervalSince1970) * 1000
    let one: [String: Any] = [
      "id": "ocf.practice.once.dream.\(epoch)", "action": "dream",
      "epochMs": epoch, "tone": "soft-bell",
    ]
    // Isolate where a platform guard fails. The command-line executable runs
    // inside a synthetic application bundle so UserNotifications can resolve
    // the application identifier. This is still not a permission/delivery test.
    let rows = [base, one]
    let fr: [UNNotificationRequest]
    do {
      _ = try OcfAppleReminderPlan.makeRequests([base], locale: "fr")
      print("OCF_APPLE_REMINDER_WALL_TRIGGER_PASS")
      _ = try OcfAppleReminderPlan.makeRequests([one], locale: "fr", soundAvailable: { $0 == "ocf_soft_bell" })
      print("OCF_APPLE_REMINDER_UTC_TRIGGER_PASS")
      fr = try OcfAppleReminderPlan.makeRequests(rows, locale: "fr", soundAvailable: { $0 == "ocf_soft_bell" })
    } catch {
      print("OCF_APPLE_REMINDER_NATIVE_PLAN_FAILED \(error)")
      throw error
    }
    precondition(fr.count == 2 && fr[0].content.title == "Rappel quotidien de Ma routine du matin")
    // Exact public locale body, strictly one stable route field (never user text).
    precondition(fr[0].content.body == "Ouvrez OCF pour pratiquer.")
    precondition(fr[0].content.userInfo.count == 1 && fr[0].content.userInfo["ocfPracticeAction"] as? String == "morning")
    let repeatTrigger = fr[0].trigger as! UNCalendarNotificationTrigger
    precondition(repeatTrigger.repeats && repeatTrigger.dateComponents.hour == 7
      && repeatTrigger.dateComponents.minute == 30 && repeatTrigger.dateComponents.timeZone == nil)
    // Boundary hours (the input is total minutes since local midnight).
    for (total, hour, minute) in [(0, 0, 0), (59, 0, 59), (60, 1, 0), (1439, 23, 59)] {
      let row: [String: Any] = ["id": "ocf.practice.wall.morning.\(total)",
        "action": "morning", "minute": total, "tone": "device"]
      let request = try OcfAppleReminderPlan.makeRequests([row], locale: "en")[0]
      let trigger = request.trigger as! UNCalendarNotificationTrigger
      precondition(trigger.dateComponents.hour == hour && trigger.dateComponents.minute == minute)
    }
    let instant = fr[1].trigger as! UNCalendarNotificationTrigger
    precondition(!instant.repeats && instant.dateComponents.timeZone?.secondsFromGMT() == 0)
    precondition(abs(instant.nextTriggerDate()!.timeIntervalSince1970 - Double(epoch) / 1000) < 1)
    for (locale, body) in [
      ("en", "Open OCF to practice."), ("es", "Abre OCF para practicar."),
      ("pt-BR", "Abra o OCF para praticar."), ("fr", "Ouvrez OCF pour pratiquer."),
      ("pt-PT", "Open OCF to practice."),
    ] {
      let request = try OcfAppleReminderPlan.makeRequests([base], locale: locale)
      precondition(request[0].content.body == body)
    }
    func rejects(_ input: [[String: Any]]) {
      do { _ = try OcfAppleReminderPlan.makeRequests(input, locale: "en")
        fatalError("Invalid plan was accepted")
      } catch {}
    }
    rejects([base, base])
    rejects(Array(repeating: base, count: 61))
    var invalid = base
    invalid["id"] = "other.app.notification"; rejects([invalid])
    invalid = base; invalid["minute"] = 1440; rejects([invalid])
    invalid = base; invalid["private"] = "never expose"; rejects([invalid])
    invalid = base; invalid["tone"] = "../../private"; rejects([invalid])
    rejects([one]) // bundled sound must be present, command-line probe lacks it.
    print("OCF_APPLE_NATIVE_REMINDER_PLAN_PASS")
  }
}
