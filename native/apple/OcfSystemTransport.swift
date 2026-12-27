// SPDX-License-Identifier: Apache-2.0
import Foundation
import MediaPlayer
#if os(iOS)
import Flutter
#elseif os(macOS)
import FlutterMacOS
#endif

/// Presentation bridge only. The primary native OCF engine remains the sole
/// playback owner. Nothing in this controller configures AVAudioSession,
/// reads files, retains artwork, or creates a player.
final class OcfSystemTransport {
  struct Snapshot {
    let session: Int
    let revision: Int
    let title: String
    let playing: Bool
    let busy: Bool
    let seekable: Bool
    let position: Double?
    let duration: Double?

    init?(_ arguments: Any?) {
      guard let args = arguments as? [String: Any],
            let session = args["session"] as? Int, session > 0,
            let revision = args["revision"] as? Int, revision > 0,
            let title = args["title"] as? String, !title.isEmpty,
            title.utf8.count <= 512,
            title.rangeOfCharacter(from: .controlCharacters) == nil,
            let playing = args["playing"] as? Bool,
            let busy = args["busy"] as? Bool,
            let seekable = args["seekable"] as? Bool else { return nil }
      let position = (args["position"] as? NSNumber)?.doubleValue
      let duration = (args["duration"] as? NSNumber)?.doubleValue
      if position != nil || duration != nil {
        guard let position, let duration, position.isFinite, duration.isFinite,
              duration > 0, position >= 0, position <= duration else { return nil }
      } else if seekable { return nil }
      self.session = session
      self.revision = revision
      self.title = title
      self.playing = playing
      self.busy = busy
      self.seekable = seekable
      self.position = position
      self.duration = duration
    }

    func accepts(_ action: String, position value: Double?) -> Bool {
      guard !busy else { return false }
      if action == "seek" {
        guard seekable, let duration, let value, value.isFinite else { return false }
        return value >= 0 && value <= duration
      }
      guard value == nil else { return false }
      switch action {
      case "play": return !playing
      case "pause": return playing
      case "toggle", "stop": return true
      default: return false
      }
    }
  }

  private let center: MPRemoteCommandCenter
  private let info: MPNowPlayingInfoCenter
  private let lock = NSLock()
  private var snapshot: Snapshot?
  private var lastSession = 0
  private var lastRevision = 0
  private var registrationEpoch = 0
  private var targets: [(MPRemoteCommand, Any)] = []
  private var channel: FlutterMethodChannel?

  // Internal injection for credential-free native contract tests.
  var deliver: (([String: Any]) -> Void)?

  init(center: MPRemoteCommandCenter = .shared(), info: MPNowPlayingInfoCenter = .default()) {
    self.center = center
    self.info = info
  }

  func register(messenger: FlutterBinaryMessenger) {
    precondition(Thread.isMainThread)
    invalidate()
    let channel = FlutterMethodChannel(name: "org.ocfproject.ocf/apple-system-transport",
                                       binaryMessenger: messenger)
    self.channel = channel
    deliver = { [weak channel] arguments in channel?.invokeMethod("command", arguments: arguments) }
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(nil); return }
      // Flutter invokes method handlers on the platform thread.
      switch call.method {
      case "publish":
        guard let snapshot = Snapshot(call.arguments) else {
          result(FlutterError(code: "invalid_transport", message: nil, details: nil)); return
        }
        self.publish(snapshot)
        result(nil)
      case "clear":
        guard let args = call.arguments as? [String: Any],
              let session = args["session"] as? Int, session > 0,
              let revision = args["revision"] as? Int, revision > 0 else {
          result(FlutterError(code: "invalid_transport", message: nil, details: nil)); return
        }
        self.clear(session: session, revision: revision)
        result(nil)
      #if DEBUG && targetEnvironment(simulator)
      // Credential-free Simulator proof only. Not present in any device or
      // release binary. Exercise exactly the production callback dispatcher.
      case "proofCommand":
        guard let args = call.arguments as? [String: Any],
              let action = args["action"] as? String else {
          result(false); return
        }
        let position = (args["position"] as? NSNumber)?.doubleValue
        result(self.enqueue(action, position: position) == .success)
      case "proofInspect":
        result(self.proofInspection())
      #endif
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  func publish(_ value: Snapshot) {
    precondition(Thread.isMainThread)
    lock.lock()
    guard value.session > lastSession ||
            (value.session == lastSession && (value.revision > lastRevision ||
              (value.revision == lastRevision && snapshot != nil))) else {
      lock.unlock(); return
    }
    lastSession = value.session
    lastRevision = value.revision
    snapshot = value
    lock.unlock()
    installTargets()
    var fields: [String: Any] = [
      MPMediaItemPropertyTitle: value.title,
      MPNowPlayingInfoPropertyPlaybackRate: value.playing ? 1.0 : 0.0,
      MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
      MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
    ]
    if let duration = value.duration, let position = value.position {
      fields[MPMediaItemPropertyPlaybackDuration] = duration
      fields[MPNowPlayingInfoPropertyElapsedPlaybackTime] = position
    }
    info.nowPlayingInfo = fields
    #if os(macOS)
    info.playbackState = value.playing ? .playing : .paused
    #endif
    center.playCommand.isEnabled = value.accepts("play", position: nil)
    center.pauseCommand.isEnabled = value.accepts("pause", position: nil)
    center.togglePlayPauseCommand.isEnabled = value.accepts("toggle", position: nil)
    center.stopCommand.isEnabled = value.accepts("stop", position: nil)
    center.changePlaybackPositionCommand.isEnabled = !value.busy && value.seekable
  }

  func clear(session: Int, revision: Int) {
    precondition(Thread.isMainThread)
    lock.lock()
    guard session > lastSession ||
            (session == lastSession && revision >= lastRevision) else {
      lock.unlock(); return
    }
    lastSession = session
    lastRevision = revision
    snapshot = nil
    lock.unlock()
    clearPresentation()
  }

  #if DEBUG && targetEnvironment(simulator)
  private func proofInspection() -> [String: Any] {
    guard let fields = info.nowPlayingInfo, !targets.isEmpty else {
      return ["active": false]
    }
    return ["active": true,
            "title": fields[MPMediaItemPropertyTitle] ?? "",
            "rate": fields[MPNowPlayingInfoPropertyPlaybackRate] ?? -1,
            "position": fields[MPNowPlayingInfoPropertyElapsedPlaybackTime] ?? -1,
            "duration": fields[MPMediaItemPropertyPlaybackDuration] ?? -1,
            "play": center.playCommand.isEnabled,
            "pause": center.pauseCommand.isEnabled,
            "seek": center.changePlaybackPositionCommand.isEnabled,
            "stop": center.stopCommand.isEnabled]
  }
  #endif

  private func clearPresentation() {
    guard !targets.isEmpty else { return }
    for (command, token) in targets {
      command.removeTarget(token)
      command.isEnabled = false
    }
    targets.removeAll()
    info.nowPlayingInfo = nil
    #if os(macOS)
    info.playbackState = .stopped
    #endif
  }

  func invalidate() {
    precondition(Thread.isMainThread)
    lock.lock()
    snapshot = nil
    lastSession = 0
    lastRevision = 0
    registrationEpoch += 1
    lock.unlock()
    clearPresentation()
    channel?.setMethodCallHandler(nil)
    channel = nil
    deliver = nil
  }

  private func installTargets() {
    guard targets.isEmpty else { return }
    let commands: [(MPRemoteCommand, String)] = [(center.playCommand, "play"),
                              (center.pauseCommand, "pause"),
                              (center.togglePlayPauseCommand, "toggle"),
                              (center.stopCommand, "stop"),
                              (center.changePlaybackPositionCommand, "seek")]
    for (command, action) in commands {
      let target = command.addTarget { [weak self] event in
        let position = (event as? MPChangePlaybackPositionCommandEvent)?.positionTime
        return self?.enqueue(action, position: position) ?? .noActionableNowPlayingItem
      }
      targets.append((command, target))
    }
  }

  /// Remote callbacks may arrive off main. Capture the exact presentation
  /// gate under lock and recheck on main before sending to Flutter. Dart
  /// independently checks the current native engine state and seek bounds.
  func enqueue(_ action: String, position: Double? = nil) -> MPRemoteCommandHandlerStatus {
    lock.lock()
    let captured = snapshot
    let epoch = registrationEpoch
    lock.unlock()
    guard let captured, captured.accepts(action, position: position) else {
      return .noActionableNowPlayingItem
    }
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      self.lock.lock()
      let current = self.snapshot
      let sameRegistration = self.registrationEpoch == epoch
      self.lock.unlock()
      guard sameRegistration, let current, current.session == captured.session,
            current.revision == captured.revision,
            current.accepts(action, position: position) else { return }
      var args: [String: Any] = ["session": current.session, "revision": current.revision,
                                 "action": action]
      if let position { args["position"] = position }
      self.deliver?(args)
    }
    return .success
  }
}
