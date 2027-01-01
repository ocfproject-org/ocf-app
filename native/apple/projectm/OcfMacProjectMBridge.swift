// SPDX-License-Identifier: Apache-2.0
#if OCF_MAC_PROJECTM_PROOF
import Cocoa
import Darwin
import CoreVideo
import FlutterMacOS
import IOKit.pwr_mgt

// Candidate only: register via a disposable macOS Flutter target after its
// native framework and read-only audio exports are linked and tested.
final class OcfMacProjectMBridge {
  private final class Texture: NSObject, FlutterTexture {
    private let lock = NSLock()
    private var latest: CVPixelBuffer?
    func publish(_ frame: CVPixelBuffer?) {
      lock.lock()
      latest = frame
      lock.unlock()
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
    init(id: Int64, texture: Texture) { self.id = id; self.texture = texture }
  }

  private let registry: FlutterTextureRegistry
  private let channel: FlutterMethodChannel
  private let worker = DispatchQueue(label: "org.ocfproject.macos.projectm", qos: .userInitiated)
  private var active: Session?
  private var closing = false
  private var foreground = NSApplication.shared.isActive
  private var observers: [NSObjectProtocol] = []
  private var sleepAssertion: IOPMAssertionID?
  private static let presets = ["square", "orbit", "ribbons"]

  init(registrar: FlutterPluginRegistrar) {
    registry = registrar.textures
    channel = FlutterMethodChannel(name: "org.ocfproject.ocf.labs/visualizer",
                                   binaryMessenger: registrar.messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      self.handle(call, result)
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

  private func error(_ result: FlutterResult, _ code: String) {
    result(FlutterError(code: code, message: nil, details: nil))
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    if call.method == "available" {
      result(OcfMacProjectMRenderer.backendLinked() &&
        ["ocf_labs_visual_enable", "ocf_labs_visual_read"].allSatisfy { dlsym(UnsafeMutableRawPointer(bitPattern: -2), $0) != nil })
      return
    }
    guard let args = call.arguments as? [String: Any] else {
      error(result, "invalid_visual_arguments"); return
    }
    if call.method == "open" {
      guard foreground && active == nil && !closing,
            let width = args["width"] as? Int, let height = args["height"] as? Int,
            (1...1080).contains(width), (1...1080).contains(height),
            let preset = args["preset"] as? String, Self.presets.contains(preset)
      else { error(result, "visualizer_unavailable"); return }
      let texture = Texture()
      let id = registry.register(texture)
      guard id >= 0 else { error(result, "visualizer_unavailable"); return }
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
            self.close { self.error(result, "visualizer_unavailable") }
            return
          }
          if self.foreground { self.registry.textureFrameAvailable(id) }
          result(id)
        }
      }
      return
    }
    guard let session = active, session.id == args["id"] as? Int64 else {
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
      guard foreground && session.animate && !session.busy else { result(nil); return }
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
            if status == 1 { self.registry.textureFrameAvailable(session.id) }
            else if status < 0 { self.fail(session) }
          }
          result(nil)
        }
      }
    case "setPreset":
      guard foreground && !session.busy,
            let preset = args["preset"] as? String, Self.presets.contains(preset)
      else { result(false); return }
      session.busy = true
      worker.async { [weak self] in
        let accepted = session.renderer?.select(preset: preset, animate: true) == true
        var status = accepted ? (session.renderer?.render(pcm: nil) ?? -1) : 0
        for _ in 0..<3 where accepted && status == 0 {
          Thread.sleep(forTimeInterval: 0.016)
          status = session.renderer?.render(pcm: nil) ?? -1
        }
        if status == 1 { session.texture.publish(session.renderer?.copyPixelBuffer()) }
        DispatchQueue.main.async {
          session.busy = false
          guard let self, self.active === session else { result(false); return }
          if status == 1 && self.foreground { self.registry.textureFrameAvailable(session.id) }
          if status < 0 { self.fail(session) }
          result(accepted && status == 1)
        }
      }
    case "setPackPreset":
      // Never accept unresolved or arbitrary preset paths from Flutter. Full
      // original pack parity still needs the verified shared pack provider.
      result(false)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
#endif
