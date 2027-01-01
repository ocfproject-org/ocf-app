// SPDX-License-Identifier: Apache-2.0
import Flutter
import UIKit

/// A versioned device-local decision, never inferred from an installed pack,
/// preset history, or backup. No download begins until both Dart disclosure
/// and this persisted decision have been explicitly confirmed.
private struct OcfOriginalMotionChoice {
  let directory: URL
  private var marker: URL { directory.appendingPathComponent("original-motion-v1") }
  func accepted() -> Bool {
    do {
      let parent = try directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
      let item = try marker.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
      guard parent.isDirectory == true && parent.isSymbolicLink == false &&
        item.isRegularFile == true && item.isSymbolicLink == false &&
        item.fileSize == 12 else { return false }
      return try Data(contentsOf: marker) == Data("accepted-v1\n".utf8)
    } catch { return false }
  }
  func accept() -> Bool {
    do {
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let values = try directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
      guard values.isDirectory == true && values.isSymbolicLink == false else { return false }
      var excluded = directory
      var backup = URLResourceValues()
      backup.isExcludedFromBackup = true
      try excluded.setResourceValues(backup)
      try Data("accepted-v1\n".utf8).write(to: marker, options: .atomic)
      return accepted()
    } catch { return false }
  }
}

final class OcfProjectMBridge {
  private final class Session {
    let id: Int64
    let texture: OcfProjectMTexture
    // Native renderer is exclusively accessed on the bridge's serial worker.
    var renderer: OcfProjectMRenderer?
    // Other fields are platform (main) thread only.
    var animate = false, busy = false, selecting = false, failed = false, opening = true
    var acceptedPCMFrames = 0
    // The initial native placeholder is never exposed by the original-pack UI.
    // Only a later actual user/rotation change should blend from an original.
    var presentedOriginal = false
    var firstOriginalSmoothTransition = false
    init(id: Int64, texture: OcfProjectMTexture) {
      self.id = id; self.texture = texture
    }
  }
  private let registry: FlutterTextureRegistry
  private let rendererChannel: FlutterMethodChannel
  private let packChannel: FlutterMethodChannel
  private let consentChannel: FlutterMethodChannel
  private let pack: OcfOriginalPack
  private let consent: OcfOriginalMotionChoice
  private let worker = DispatchQueue(label: "org.ocfproject.visualizer-render", qos: .userInitiated)
  private var active: Session?
  private var closing = 0
  private var foreground = true
  private var proofOpenState = "not-requested"
  private var proofSelectionState = "not-requested"
  private var proofSelectionRequests = 0
  private var proofSelectionOrdinal = -1
  private var proofSelectionSmoothTransition = false
  private var previousIdleTimer: Bool?
  private var observers = [NSObjectProtocol]()

  // Only link-admitted native simulator candidates install these actual
  // channels. Unmarked ordinary packages never advertise the capability.
  static func attach(registrar: FlutterApplicationRegistrar) -> OcfProjectMBridge? {
    guard OcfProjectMRenderer.backendLinked(),
          let directory = FileManager.default.urls(for: .applicationSupportDirectory,
                                                   in: .userDomainMask).first else { return nil }
    return OcfProjectMBridge(registrar: registrar, directory: directory)
  }

  private init(registrar: FlutterApplicationRegistrar, directory: URL) {
    registry = registrar.textures()
    let messenger = registrar.messenger()
    rendererChannel = FlutterMethodChannel(name: "org.ocfproject.ocf.labs/visualizer", binaryMessenger: messenger)
    packChannel = FlutterMethodChannel(name: "org.ocfproject.ocf.labs/milkdrop", binaryMessenger: messenger)
    consentChannel = FlutterMethodChannel(name: "org.ocfproject.ocf.labs/original-motion", binaryMessenger: messenger)
    pack = OcfOriginalPack(root: directory.appendingPathComponent("ocf-visualizer-pack", isDirectory: true))
    consent = OcfOriginalMotionChoice(directory: directory.appendingPathComponent("ocf-visualizer-consent", isDirectory: true))
    foreground = UIApplication.shared.applicationState != .background
    rendererChannel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      self.handleRenderer(call, result: result)
    }
    packChannel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      self.handlePack(call, result: result)
    }
    consentChannel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      switch call.method {
      case "accepted": result(self.consent.accepted())
      case "accept":
        if self.consent.accept() { result(nil) }
        else { result(FlutterError(code: "motion-choice-not-saved", message: nil, details: nil)) }
      default: result(FlutterMethodNotImplemented)
      }
    }
    let center = NotificationCenter.default
    // Stop accepting new GL work, join all already posted work before
    // backgrounding, and restore only the screen-idle lease we own.
    observers.append(center.addObserver(forName: UIApplication.willResignActiveNotification,
      object: nil, queue: .main) { [weak self] _ in self?.resignActive() })
    observers.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification,
      object: nil, queue: .main) { [weak self] _ in self?.resignActive() })
    observers.append(center.addObserver(forName: UIApplication.didBecomeActiveNotification,
      object: nil, queue: .main) { [weak self] _ in self?.foreground = true })
  }

  deinit {
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
    // AppDelegate owns the bridge on the main/application thread.
    rendererChannel.setMethodCallHandler(nil)
    packChannel.setMethodCallHandler(nil)
    consentChannel.setMethodCallHandler(nil)
    close()
  }

  private func screen(_ requested: Bool) {
    if requested && foreground && active != nil {
      if previousIdleTimer == nil { previousIdleTimer = UIApplication.shared.isIdleTimerDisabled }
      UIApplication.shared.isIdleTimerDisabled = true
    } else if let previous = previousIdleTimer {
      UIApplication.shared.isIdleTimerDisabled = previous
      previousIdleTimer = nil
    }
  }

  private func resignActive() {
    foreground = false
    active?.animate = false
    screen(false)
    worker.sync {}
  }

  private func close(completion: (() -> Void)? = nil) {
    guard let session = active else { screen(false); completion?(); return }
    active = nil
    session.animate = false
    screen(false)
    registry.unregisterTexture(session.id)
    closing += 1
    worker.async { [weak self] in
      session.renderer?.close()
      session.renderer = nil
      session.texture.clear()
      DispatchQueue.main.async {
        self?.closing -= 1
        completion?()
      }
    }
  }

  private func handlePack(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "status": result(pack.status(canRemove: active == nil && closing == 0))
    case "downloadOriginal": result(pack.download(accepted: consent.accepted()))
    case "removeOriginal": result(pack.remove(canRemove: active == nil && closing == 0))
    case "lastOriginal": result(pack.lastOriginal())
    case "originalRotation": result(pack.rotation())
    case "rememberOriginal":
      if let name = args?["name"] as? String { pack.remember(name) }
      result(nil)
    case "rememberOriginalRotation":
      if let seconds = args?["seconds"] as? Int { pack.remember(seconds) }
      result(nil)
    default: result(FlutterMethodNotImplemented)
    }
  }

  private func error(_ result: FlutterResult, _ code: String) {
    result(FlutterError(code: code, message: nil, details: nil))
  }
  private func reportFailure(_ session: Session) {
    guard active === session, !session.failed else { return }
    session.failed = true
    session.animate = false
    screen(false)
    rendererChannel.invokeMethod("surfaceFailed", arguments: session.id)
  }

  private func handleRenderer(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    if call.method == "available" {
      result(OcfProjectMRenderer.backendLinked())
      return
    }
    if call.method == "proofOpenState" {
      let witness: [String: Any] = ["state": proofOpenState, "foreground": foreground,
                                    "consent": consent.accepted(), "hasSession": active != nil]
      result(witness)
      return
    }
    if call.method == "proofSelectionState" {
      let witness: [String: Any] = ["state": proofSelectionState, "requests": proofSelectionRequests,
                                    "ordinal": proofSelectionOrdinal, "smoothTransition": proofSelectionSmoothTransition,
                                    "firstOriginalAccepted": active?.presentedOriginal ?? false,
                                    "firstOriginalSmoothTransition": active?.firstOriginalSmoothTransition ?? false,
                                    "foreground": foreground, "hasSession": active != nil,
                                    "selecting": active?.selecting ?? false, "failed": active?.failed ?? false]
      result(witness)
      return
    }
    if call.method == "proofFrame" {
      guard let session = active else { result(nil); return }
      var proof = session.texture.proofFrame()
      proof["textureId"] = session.id
      proof["acceptedPCMFrames"] = session.acceptedPCMFrames
      proof["animate"] = session.animate
      proof["failed"] = session.failed
      result(proof)
      return
    }
    guard let args = call.arguments as? [String: Any] else { error(result, "invalid_visual_arguments"); return }
    if call.method == "open" {
      proofOpenState = "requested"
      guard foreground, active == nil, consent.accepted(),
            let width = args["width"] as? Int, let height = args["height"] as? Int,
            (1...1080).contains(width), (1...1080).contains(height),
            let preset = args["preset"] as? String, ["square", "orbit", "ribbons"].contains(preset)
      else { proofOpenState = "precondition-rejected"; error(result, "visualizer_unavailable"); return }
      let texture = OcfProjectMTexture()
      let id = registry.register(texture)
      // Flutter 3.50.1 iOS uses nextTextureId++ (initially zero). The first
      // valid registered texture is ID 0; the null session is the sentinel.
      guard id >= 0 else { proofOpenState = "texture-registration-rejected"; error(result, "visualizer_unavailable"); return }
      proofOpenState = "texture-registered"
      let session = Session(id: id, texture: texture)
      active = session
      worker.async { [weak self] in
        session.renderer = OcfProjectMRenderer(width: width, height: height, preset: preset, texture: texture)
        let ready = session.renderer != nil
        DispatchQueue.main.async {
          guard let self else { result(FlutterError(code: "visualizer_closed", message: nil, details: nil)); return }
          guard self.active === session else { self.proofOpenState = "session-closed"; self.error(result, "visualizer_closed"); return }
          session.opening = false
          if !ready {
            self.proofOpenState = "native-renderer-rejected"
            self.close()
            self.error(result, "visualizer_unavailable")
            return
          }
          self.proofOpenState = "ready"
          if self.foreground { self.registry.textureFrameAvailable(id) }
          result(id)
        }
      }
      return
    }
    let isOriginalSelection = call.method == "setPackPreset" || call.method == "proofSetPackPreset"
    if isOriginalSelection {
      proofSelectionRequests += 1
      proofSelectionOrdinal = (args["name"] as? String).flatMap { pack.proofOrdinal($0) } ?? -1
      proofSelectionState = "requested"
    }
    let id = (args["id"] ?? args["textureId"]) as? Int64
    guard let session = active, id == session.id else {
      if isOriginalSelection { proofSelectionState = "session-rejected" }
      if call.method == "close" { result(nil) }
      else { error(result, "visualizer_closed") }
      return
    }
    if call.method == "close" { close { result(nil) }; return }
    guard !session.opening && !session.failed else {
      if isOriginalSelection { proofSelectionState = "session-unavailable" }
      error(result, "visualizer_unavailable"); return
    }
    if call.method == "state" {
      session.animate = foreground && (args["animate"] as? Bool == true)
      screen(args["keepScreenOn"] as? Bool == true)
      result(nil)
      return
    }
    // The held same-instance catalog proof invokes this fixed eight-frame
    // batch instead of eight separate Flutter/Swift round trips. Every step
    // still renders and publishes a real frame with the same native renderer.
    // Ordinary playing/rotation and the separate shard route never use it.
    if call.method == "proofPCMSeries" {
      guard foreground && session.animate && !session.busy && !session.selecting,
            let typed = args["samples"] as? FlutterStandardTypedData,
            typed.data.count == 4096 else { error(result, "invalid_proof_series"); return }
      session.busy = true
      let samples = typed.data
      worker.async { [weak self] in
        var durations = [Int]()
        var status = 0
        for _ in 0..<8 {
          let start = DispatchTime.now().uptimeNanoseconds
          status = session.renderer?.render(pcm: samples) ?? -1
          let end = DispatchTime.now().uptimeNanoseconds
          guard status == 1 else { break }
          durations.append(Int((end - start) / 1000))
        }
        DispatchQueue.main.async {
          session.busy = false
          guard let self, self.active === session, self.foreground, session.animate else {
            result(FlutterError(code: "proof_series_interrupted", message: nil, details: nil)); return
          }
          session.acceptedPCMFrames += durations.count * 512
          if !durations.isEmpty { self.registry.textureFrameAvailable(session.id) }
          if status < 0 { self.reportFailure(session) }
          result(["frames": durations.count, "renderMicros": durations, "complete": durations.count == 8])
        }
      }
      return
    }
    if call.method == "pcm" {
      guard foreground && session.animate && !session.busy && !session.selecting else { result(nil); return }
      guard let typed = args["samples"] as? FlutterStandardTypedData,
            !typed.data.isEmpty && typed.data.count <= 4096 && typed.data.count.isMultiple(of: 8)
      else { error(result, "invalid_visual_samples"); return }
      session.busy = true
      let samples = typed.data
      worker.async { [weak self] in
        let frame = session.renderer?.render(pcm: samples) ?? -1
        DispatchQueue.main.async {
          session.busy = false
          guard let self else { result(nil); return }
          if self.active === session && self.foreground && session.animate {
            if frame == 1 {
              session.acceptedPCMFrames += samples.count / 8
              self.registry.textureFrameAvailable(session.id)
            } else if frame < 0 { self.reportFailure(session) }
          }
          result(nil)
        }
      }
      return
    }
    if call.method == "setPreset" || call.method == "setPackPreset" || call.method == "proofSetPackPreset" {
      guard foreground && !session.selecting else {
        if isOriginalSelection { proofSelectionState = foreground ? "selection-in-flight" : "background-rejected" }
        result(false); return
      }
      let choice: (String, String?)?
      if call.method == "setPreset", let preset = args["preset"] as? String,
         ["square", "orbit", "ribbons"].contains(preset) {
        choice = (preset, nil)
      } else if (call.method == "setPackPreset" || call.method == "proofSetPackPreset"), consent.accepted(),
                let name = args["name"] as? String, let resolved = pack.resolve(name) {
        choice = (resolved.0, resolved.1)
      } else { choice = nil }
      guard let choice else {
        if isOriginalSelection { proofSelectionState = "choice-unresolved" }
        result(false); return
      }
      // Preserve all later genuine original-to-original smooth transitions.
      // A first original is an initial scene, not a transition from the
      // internal initial frame hidden by the preparing UI. This also avoids
      // rendering the hidden placeholder and random transition shader.
      let smoothOriginalTransition = call.method == "setPackPreset" && session.presentedOriginal
      if isOriginalSelection {
        proofSelectionState = "native-selecting"
        proofSelectionSmoothTransition = smoothOriginalTransition
      }
      session.selecting = true
      worker.async { [weak self] in
        var selected = false
        if let renderer = session.renderer {
          selected = choice.1.map { renderer.select(file: choice.0, textures: $0, animate: smoothOriginalTransition) } ??
            renderer.select(preset: choice.0)
        }
        var frame = selected ? (session.renderer?.render(pcm: nil) ?? -1) : 0
        // While paused, still deliver the selected scene, including a bounded
        // retry if the raster thread is momentarily holding all three buffers.
        for _ in 0..<3 where selected && frame == 0 {
          Thread.sleep(forTimeInterval: 0.016)
          frame = session.renderer?.render(pcm: nil) ?? -1
        }
        DispatchQueue.main.async {
          session.selecting = false
          guard let self, self.active === session else { result(false); return }
          if isOriginalSelection {
            self.proofSelectionState = !selected ? "renderer-rejected" : frame < 0 ? "frame-rejected" : "accepted"
          }
          if call.method == "setPackPreset", selected && frame >= 0, !session.presentedOriginal {
            session.firstOriginalSmoothTransition = smoothOriginalTransition
            session.presentedOriginal = true
          }
          if frame == 1 && self.foreground { self.registry.textureFrameAvailable(session.id) }
          if frame < 0 { self.reportFailure(session) }
          result(selected && frame >= 0)
        }
      }
      return
    }
    result(FlutterMethodNotImplemented)
  }
}
