// SPDX-License-Identifier: Apache-2.0
#if OCF_MAC_PROJECTM_PROOF
import Cocoa
import Darwin
import CoreVideo
import FlutterMacOS
import IOKit.pwr_mgt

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

// Candidate only: register via a disposable macOS Flutter target after its
// native framework and read-only audio exports are linked and tested.
final class OcfMacProjectMBridge {
  private final class Texture: NSObject, FlutterTexture {
    private let lock = NSLock()
    private var latest: CVPixelBuffer?
    private var sequence: UInt64 = 0
    func publish(_ frame: CVPixelBuffer?) {
      lock.lock()
      latest = frame
      if frame != nil { sequence += 1 }
      lock.unlock()
    }
    func proofFrame() -> [String: Any] {
      lock.lock()
      let buffer = latest
      let count = sequence
      lock.unlock()
      guard let buffer, CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else { return [:] }
      defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
      let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
      let stride = CVPixelBufferGetBytesPerRow(buffer)
      guard let base = CVPixelBufferGetBaseAddress(buffer), stride >= width * 4 else { return [:] }
      let bytes = base.assumingMemoryBound(to: UInt8.self)
      var hash: UInt64 = 1469598103934665603
      var lit = 0, varying = 0
      for y in 0..<height {
        for x in 0..<width {
          let pixel = bytes + y * stride + x * 4
          if pixel[0] != 0 || pixel[1] != 0 || pixel[2] != 0 { lit += 1 }
          if pixel[0] != bytes[0] || pixel[1] != bytes[1] || pixel[2] != bytes[2] { varying += 1 }
          for c in 0..<3 { hash = (hash ^ UInt64(pixel[c])) &* 1099511628211 }
        }
      }
      return ["sequence": count, "width": width, "height": height,
              "hash": String(format: "%016llx", hash), "lit": lit, "varying": varying]
    }
    func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
      lock.lock()
      defer { lock.unlock() }
      return latest.map { Unmanaged.passRetained($0) }
    }
  }

  private final class Session {
    let id: Int64
    let texture: Texture
    // Worker-confined.
    var renderer: OcfMacProjectMRenderer?
    // Main-thread confined.
    var opening = true
    var animate = false
    var busy = false
    var failed = false
    var presentedOriginal = false
    var selecting = false
    var acceptedPCMFrames = 0
    var firstOriginalSmoothTransition = false
    init(id: Int64, texture: Texture) { self.id = id; self.texture = texture }
  }

  private let registry: FlutterTextureRegistry
  private let channel: FlutterMethodChannel
  private let packChannel: FlutterMethodChannel
  private let consentChannel: FlutterMethodChannel
  private let pack: OcfOriginalPack
  private let consent: OcfOriginalMotionChoice
  private let worker = DispatchQueue(label: "org.ocfproject.macos.projectm", qos: .userInitiated)
  private var active: Session?
  private var closing = false
  private var foreground = NSApplication.shared.isActive
  private var observers: [NSObjectProtocol] = []
  private var sleepAssertion: IOPMAssertionID?
  private var proofSelectionState = "not-requested"
  private var proofSelectionOrdinal = -1
  private var proofSelectionRequests = 0
  private var proofSelectionSmoothTransition = false
  private var proofOpenState = "not-requested"
  private static let presets = ["square", "orbit", "ribbons"]

  init?(registrar: FlutterPluginRegistrar) {
    guard let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first,
          let bundle = Bundle.main.bundleIdentifier,
          bundle.range(of: #"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$"#, options: .regularExpression) != nil else { return nil }
    // Separate from the ordinary portable library and from all MEGA caches.
    let support = directory.appendingPathComponent(bundle + ".visualizer-private", isDirectory: true)
    pack = OcfOriginalPack(root: support.appendingPathComponent("ocf-visualizer-pack", isDirectory: true))
    consent = OcfOriginalMotionChoice(directory: support.appendingPathComponent("ocf-visualizer-consent", isDirectory: true))
    registry = registrar.textures
    channel = FlutterMethodChannel(name: "org.ocfproject.ocf.labs/visualizer",
                                   binaryMessenger: registrar.messenger)
    packChannel = FlutterMethodChannel(name: "org.ocfproject.ocf.labs/milkdrop", binaryMessenger: registrar.messenger)
    consentChannel = FlutterMethodChannel(name: "org.ocfproject.ocf.labs/original-motion", binaryMessenger: registrar.messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      self.handle(call, result)
    }
    packChannel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      self.handlePack(call, result)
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
    observers.append(center.addObserver(forName: NSApplication.didResignActiveNotification,
                                        object: nil, queue: .main) { [weak self] _ in
      self?.resignActive()
    })
    observers.append(center.addObserver(forName: NSApplication.didBecomeActiveNotification,
                                        object: nil, queue: .main) { [weak self] _ in
      self?.foreground = true
    })
  }

  deinit {
    channel.setMethodCallHandler(nil)
    packChannel.setMethodCallHandler(nil)
    consentChannel.setMethodCallHandler(nil)
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
    close {}
  }

  private func screen(_ requested: Bool) {
    if requested && foreground && active != nil {
      guard sleepAssertion == nil else { return }
      var assertion: IOPMAssertionID = 0
      if IOPMAssertionCreateWithName(kIOPMAssertionTypeNoDisplaySleep as CFString,
                                     IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                     "OCF Visualizer fullscreen" as CFString,
                                     &assertion) == kIOReturnSuccess {
        sleepAssertion = assertion
      }
    } else if let assertion = sleepAssertion {
      IOPMAssertionRelease(assertion)
      sleepAssertion = nil
    }
  }

  private func resignActive() {
    foreground = false
    active?.animate = false
    screen(false)
    // No late native work can survive the app's transition out of foreground.
    worker.sync {}
  }

  private func close(_ completion: @escaping () -> Void) {
    guard let session = active else { screen(false); completion(); return }
    active = nil
    session.animate = false
    screen(false)
    registry.unregisterTexture(session.id)
    closing = true
    worker.async { [weak self] in
      session.renderer?.close()
      session.renderer = nil
      session.texture.publish(nil)
      DispatchQueue.main.async {
        self?.closing = false
        completion()
      }
    }
  }

  private func fail(_ session: Session) {
    guard active === session, !session.failed else { return }
    session.failed = true
    session.animate = false
    screen(false)
    channel.invokeMethod("surfaceFailed", arguments: session.id)
  }

  private func handlePack(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any]
    switch call.method {
    case "status": result(pack.status(canRemove: active == nil && !closing))
    case "downloadOriginal": result(pack.download(accepted: consent.accepted()))
    case "removeOriginal": result(pack.remove(canRemove: active == nil && !closing))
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

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    if call.method == "available" {
      result(OcfMacProjectMRenderer.backendLinked() &&
        ["ocf_labs_visual_enable", "ocf_labs_visual_read", "ocf_labs_analysis_enable",
         "ocf_labs_analysis_latest", "ocf_labs_analysis_spectrum"].allSatisfy { dlsym(UnsafeMutableRawPointer(bitPattern: -2), $0) != nil })
      return
    }
    if call.method == "proofOpenState" {
      result(["state": proofOpenState, "foreground": foreground,
              "consent": consent.accepted(), "hasSession": active != nil]); return
    }
    if call.method == "proofSelectionState" {
      result(["state": proofSelectionState, "ordinal": proofSelectionOrdinal,
              "requests": proofSelectionRequests, "foreground": foreground,
              "smoothTransition": proofSelectionSmoothTransition,
              "firstOriginalAccepted": active?.presentedOriginal ?? false,
              "firstOriginalSmoothTransition": active?.firstOriginalSmoothTransition ?? false,
              "hasSession": active != nil, "selecting": active?.selecting ?? false,
              "failed": active?.failed ?? false]); return
    }
    if call.method == "proofFrame" {
      guard let session = active else { result(nil); return }
      var proof = session.texture.proofFrame()
      proof["textureId"] = session.id
      proof["acceptedPCMFrames"] = session.acceptedPCMFrames
      proof["animate"] = session.animate
      proof["failed"] = session.failed
      result(proof); return
    }
    guard let args = call.arguments as? [String: Any] else {
      error(result, "invalid_visual_arguments"); return
    }
    if call.method == "open" {
      proofOpenState = "requested"
      guard foreground && active == nil && !closing && consent.accepted(),
            let width = args["width"] as? Int, let height = args["height"] as? Int,
            (1...1080).contains(width), (1...1080).contains(height),
            let preset = args["preset"] as? String, Self.presets.contains(preset)
      else { proofOpenState = "precondition-rejected"; error(result, "visualizer_unavailable"); return }
      let texture = Texture()
      let id = registry.register(texture)
      guard id >= 0 else { error(result, "visualizer_unavailable"); return }
      proofOpenState = "texture-registered"
      let session = Session(id: id, texture: texture)
      active = session
      worker.async { [weak self] in
        session.renderer = OcfMacProjectMRenderer(width: UInt(width), height: UInt(height), preset: preset)
        let frame = session.renderer?.copyPixelBuffer()
        texture.publish(frame)
        DispatchQueue.main.async {
          guard let self, self.active === session else {
            result(FlutterError(code: "visualizer_closed", message: nil, details: nil)); return
          }
          session.opening = false
          guard frame != nil else {
            self.proofOpenState = "native-renderer-rejected"
            self.close { self.error(result, "visualizer_unavailable") }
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
    guard let session = active, session.id == (args["id"] ?? args["textureId"]) as? Int64 else {
      if call.method == "close" { result(nil) } else { error(result, "visualizer_closed") }
      return
    }
    if call.method == "close" { close { result(nil) }; return }
    guard !session.opening && !session.failed else {
      error(result, "visualizer_unavailable"); return
    }
    switch call.method {
    case "state":
      session.animate = foreground && args["animate"] as? Bool == true
      screen(args["keepScreenOn"] as? Bool == true)
      result(nil)
    case "pcm":
      guard foreground && session.animate && !session.busy && !session.selecting else { result(nil); return }
      guard let typed = args["samples"] as? FlutterStandardTypedData,
            !typed.data.isEmpty && typed.data.count <= 4096 &&
            typed.data.count.isMultiple(of: 8)
      else { error(result, "invalid_visual_samples"); return }
      let bytes = Data(typed.data)
      session.busy = true
      worker.async { [weak self] in
        let status = session.renderer?.render(pcm: bytes) ?? -1
        if status == 1 { session.texture.publish(session.renderer?.copyPixelBuffer()) }
        DispatchQueue.main.async {
          session.busy = false
          if let self, self.active === session, self.foreground, session.animate {
            if status == 1 {
              session.acceptedPCMFrames += bytes.count / 8
              self.registry.textureFrameAvailable(session.id)
            }
            else if status < 0 { self.fail(session) }
          }
          result(nil)
        }
      }
    case "setPreset", "setPackPreset", "proofSetPackPreset":
      guard foreground && !session.selecting else {
        if isOriginalSelection { proofSelectionState = "selection-unavailable" }
        result(false); return
      }
      let choice: (String, String?)?
      if call.method == "setPreset", let preset = args["preset"] as? String,
         Self.presets.contains(preset) { choice = (preset, nil) }
      else if isOriginalSelection && consent.accepted(),
              let name = args["name"] as? String, let resolved = pack.resolve(name) {
        choice = (resolved.0, resolved.1)
      } else { choice = nil }
      guard let choice else {
        if isOriginalSelection { proofSelectionState = "choice-unresolved" }
        result(false); return
      }
      let smooth = call.method == "setPackPreset" && session.presentedOriginal
      if isOriginalSelection {
        proofSelectionState = "native-selecting"
        proofSelectionSmoothTransition = smooth
      }
      session.selecting = true
      worker.async { [weak self] in
        var accepted = false
        if let renderer = session.renderer {
          accepted = choice.1.map { renderer.select(file: choice.0, textures: $0, animate: smooth) } ??
            renderer.select(preset: choice.0, animate: true)
        }
        var status = accepted ? (session.renderer?.render(pcm: nil) ?? -1) : 0
        for _ in 0..<3 where accepted && status == 0 {
          Thread.sleep(forTimeInterval: 0.016)
          status = session.renderer?.render(pcm: nil) ?? -1
        }
        if status == 1 { session.texture.publish(session.renderer?.copyPixelBuffer()) }
        DispatchQueue.main.async {
          session.selecting = false
          guard let self, self.active === session else { result(false); return }
          if isOriginalSelection {
            self.proofSelectionState = !accepted ? "renderer-rejected" : status != 1 ? "frame-rejected" : "accepted"
          }
          if call.method == "setPackPreset" && accepted && status == 1 && !session.presentedOriginal {
            session.firstOriginalSmoothTransition = smooth
            session.presentedOriginal = true
          }
          if status == 1 && self.foreground { self.registry.textureFrameAvailable(session.id) }
          if status < 0 { self.fail(session) }
          result(accepted && status == 1)
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
#endif
