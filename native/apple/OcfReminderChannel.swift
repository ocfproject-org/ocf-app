// SPDX-License-Identifier: Apache-2.0
import AVFoundation
import Foundation
import UserNotifications
#if os(iOS)
import Flutter
#elseif os(macOS)
import FlutterMacOS
#endif

/// Local OS-owned practice reminders. No push registration, background mode,
/// microphone permission, network service, or reading of user content.
final class OcfReminderChannel: NSObject, UNUserNotificationCenterDelegate {
  static let shared = OcfReminderChannel()
  private let center = UNUserNotificationCenter.current()
  private let prefix = OcfAppleReminderPlan.prefix
  private let actions = OcfAppleReminderPlan.actions
  private var channel: FlutterMethodChannel?
  private var pendingAction: String?
  private var updating = false
  private var player: AVAudioPlayer?

  func installDelegate() {
    center.delegate = self
  }

  func register(messenger: FlutterBinaryMessenger) {
    let value = FlutterMethodChannel(name: "org.ocfproject.ocf/reminders", binaryMessenger: messenger)
    channel = value
    value.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      self.handle(call, result: result)
    }
  }

  private func enabled(_ settings: UNNotificationSettings) -> Bool {
    // Provisional authorization is allowed, but no implicit permission request.
    let authorized = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    return authorized && (settings.alertSetting == .enabled || settings.notificationCenterSetting == .enabled)
  }

  private func fail(_ result: @escaping FlutterResult) {
    result(FlutterError(code: "reminders_unavailable", message: "Could not update practice reminders.", details: nil))
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "status":
      center.getNotificationSettings { settings in
        self.center.getPendingNotificationRequests { requests in
          DispatchQueue.main.async {
            result(["supported": true, "notificationsEnabled": self.enabled(settings),
                    "exactAlarmAllowed": false, "recurrenceSupported": true,
                    "scheduled": requests.filter { $0.identifier.hasPrefix(self.prefix) }.count])
          }
        }
      }
    case "requestNotifications":
      center.requestAuthorization(options: [.alert, .sound]) { _, _ in
        self.center.getNotificationSettings { settings in
          DispatchQueue.main.async { result(self.enabled(settings)) }
        }
      }
    case "requestExactAlarms":
      // No special entitlement or bypass. System delivery settings apply.
      result(nil)
    case "replaceSchedule":
      guard !updating, let input = call.arguments as? [String: Any],
            let rows = input["requests"] as? [[String: Any]], rows.count <= 60,
            let locale = input["locale"] as? String else { fail(result); return }
      do {
        let requested = try OcfAppleReminderPlan.makeRequests(rows, locale: locale)
        replace(requested, result: result)
      } catch { fail(result) }
    case "cancelAll", "cancelBedtime":
      guard !updating else { fail(result); return }
      let bedtime = call.method == "cancelBedtime"
      updating = true
      center.getPendingNotificationRequests { requests in
        self.center.removePendingNotificationRequests(withIdentifiers: requests.filter {
          self.owned($0, bedtime: bedtime)
        }.map { $0.identifier })
        self.center.getDeliveredNotifications { delivered in
          self.center.removeDeliveredNotifications(withIdentifiers: delivered.filter {
            self.owned($0.request, bedtime: bedtime)
          }.map { $0.request.identifier })
          DispatchQueue.main.async { self.updating = false; result(nil) }
        }
      }
    case "previewGentleTone":
      guard let tone = call.arguments as? String, let name = OcfAppleReminderPlan.soundName(tone),
            let url = Bundle.main.url(forResource: name, withExtension: "wav") else {
        fail(result); return
      }
      do {
        player?.stop()
        let sample = try AVAudioPlayer(contentsOf: url)
        player = sample
        result(sample.play() ? "played" : "interrupted")
      } catch { fail(result) }
    case "bedtimeSoundAvailable":
      // Imported custom sound is not silently selected or scheduled.
      result(false)
    case "clearRestoreReviewReady":
      result(nil)
    case "takeLaunchAction":
      let action = pendingAction
      pendingAction = nil
      result(action)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func owned(_ request: UNNotificationRequest, bedtime: Bool = false) -> Bool {
    return request.identifier.hasPrefix(prefix) &&
      (!bedtime || request.content.userInfo["ocfPracticeAction"] as? String == "bedtime")
  }

  /// Validate everything before replacement. A failed add or missing receipt
  /// restores the old owned pending requests, without touching other alerts.
  private func replace(_ next: [UNNotificationRequest], result: @escaping FlutterResult) {
    updating = true
    center.getNotificationSettings { settings in
      guard self.enabled(settings)
      else { DispatchQueue.main.async { self.updating = false; self.fail(result) }; return }
      self.center.getPendingNotificationRequests { requests in
        let old = requests.filter { self.owned($0) }
        guard requests.count - old.count + next.count <= 60 else {
          DispatchQueue.main.async { self.updating = false; self.fail(result) }
          return
        }
        self.center.removePendingNotificationRequests(withIdentifiers: old.map { $0.identifier })
        self.add(next, index: 0) { success in
          self.center.getPendingNotificationRequests { after in
            let actual = Set(after.filter { self.owned($0) }.map { $0.identifier })
            let desired = Set(next.map { $0.identifier })
            if success && actual == desired {
              // Keep already-delivered notifications for still enabled actions.
              let enabledActions = Set(next.compactMap { $0.content.userInfo["ocfPracticeAction"] as? String })
              self.center.getDeliveredNotifications { delivered in
                self.center.removeDeliveredNotifications(withIdentifiers:
                  delivered.filter { self.owned($0.request) && !enabledActions.contains(
                    $0.request.content.userInfo["ocfPracticeAction"] as? String ?? "")
                  }.map { $0.request.identifier })
                DispatchQueue.main.async {
                  self.updating = false
                  result(["scheduled": actual.count, "exactScheduled": 0,
                    "inexactFallback": 0, "notificationsEnabled": true])
                }
              }
            } else {
              self.center.removePendingNotificationRequests(withIdentifiers: Array(actual.union(desired)))
              let restore = old.filter { ($0.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate() != nil }
              self.add(restore, index: 0) { _ in
                DispatchQueue.main.async { self.updating = false; self.fail(result) }
              }
            }
          }
        }
      }
    }
  }

  private func add(_ values: [UNNotificationRequest], index: Int, done: @escaping (Bool) -> Void) {
    guard index < values.count else { done(true); return }
    center.add(values[index]) { error in
      if error != nil { done(false) }
      else { self.add(values, index: index + 1, done: done) }
    }
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                              withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    completionHandler(owned(notification.request) ? [.banner, .list, .sound] : [])
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                              withCompletionHandler completionHandler: @escaping () -> Void) {
    let request = response.notification.request
    guard response.actionIdentifier == UNNotificationDefaultActionIdentifier, owned(request),
          let action = request.content.userInfo["ocfPracticeAction"] as? String, actions.contains(action)
    else { completionHandler(); return }
    DispatchQueue.main.async {
      self.pendingAction = action
      self.channel?.invokeMethod("openAction", arguments: action) { reply in
        if !(reply is FlutterError), self.pendingAction == action {
          // Missing Dart handlers return FlutterMethodNotImplemented; retain
          // for takeLaunchAction in a cold startup.
          if reply == nil { self.pendingAction = nil }
        }
      }
      completionHandler()
    }
  }

}
