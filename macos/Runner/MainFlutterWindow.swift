import Cocoa
#if OCF_MAIN_PROJECTM_MACOS
import CoreVideo
#endif
import FlutterMacOS
import UniformTypeIdentifiers

class MainFlutterWindow: NSWindow {
  private var audioPickerOpen = false
  private var selectedAudio: URL?
  private var selectedAudioScope = false

  #if OCF_MAIN_PROJECTM_MACOS_WORKER
  private var eyesOpen: EyesOpenMacChannel?

  override func close() {
    eyesOpen?.close()
    super.close()
  }
  #endif
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerAppDataChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerAudioImportChannel(messenger: flutterViewController.engine.binaryMessenger)
    #if OCF_MAIN_PROJECTM_MACOS_WORKER
    eyesOpen = EyesOpenMacChannel(
      registrar: flutterViewController.registrar(forPlugin: "OCFEyesOpenMacOS")
    )
    #endif

    super.awakeFromNib()
  }

  // The system picker grants access only to the file the listener selects.
  // The Dart caller consumes it immediately; no bookmark is saved.
  private func registerAudioImportChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "org.ocfproject.ocf.preview/macos-audio-import", binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterError(code: "picker_unavailable", message: nil, details: nil))
        return
      }
      switch call.method {
      case "pickAudio":
        guard !self.audioPickerOpen, self.selectedAudio == nil else {
          result(FlutterError(code: "picker_busy", message: nil, details: nil))
          return
        }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        panel.allowedContentTypes = ["wav", "flac", "mp3"].compactMap { UTType(filenameExtension: $0) }
        self.audioPickerOpen = true
        panel.beginSheetModal(for: self) { response in
          self.audioPickerOpen = false
          guard response == .OK, let url = panel.url, url.isFileURL else {
            result(nil)
            return
          }
          self.selectedAudio = url
          self.selectedAudioScope = url.startAccessingSecurityScopedResource()
          result(["path": url.path, "name": url.lastPathComponent])
        }
      case "releaseAudio":
        if self.selectedAudioScope {
          self.selectedAudio?.stopAccessingSecurityScopedResource()
        }
        self.selectedAudioScope = false
        self.selectedAudio = nil
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  // Keep this channel aligned with the Android/Dart appData contract. Do not
  // read Downloads, Documents, or any previous installation's data here.
  private func registerAppDataChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "org.ocfproject.ocf.preview/files", binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "appData" else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        guard let bundleID = Bundle.main.bundleIdentifier,
              bundleID.range(of: #"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$"#,
                             options: .regularExpression) != nil else {
          result(FlutterError(code: "app_data_unavailable",
                              message: "Could not locate app-private storage.", details: nil))
          return
        }
        let manager = FileManager.default
        let support = try manager.url(
          for: .applicationSupportDirectory, in: .userDomainMask,
          appropriateFor: nil, create: true
        )
        let root = support.appendingPathComponent(bundleID, isDirectory: true)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        let values = try root.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values.isDirectory == true && values.isSymbolicLink == false else {
          result(FlutterError(code: "app_data_unavailable",
                              message: "App-private storage is not a directory.", details: nil))
          return
        }
        result(root.path)
      } catch {
        result(FlutterError(code: "app_data_unavailable",
                            message: "Could not open app-private storage.", details: nil))
      }
    }
  }
}

#if OCF_MAIN_PROJECTM_MACOS
// Texture boundary for the optional Apple visualizer. No renderer is enabled
// until a native worker can supply verified frames through this boundary.

final class EyesOpenMacTexture: NSObject, FlutterTexture {
  private let pool: CVPixelBufferPool
  private let pixels = NSLock()
  private let width: Int
  private let height: Int
  private var current: CVPixelBuffer?

  init?(width: Int, height: Int) {
    guard (1...1080).contains(width), (1...1080).contains(height) else { return nil }
    let format: [String: Any] = [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: width,
      kCVPixelBufferHeightKey as String: height,
      kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
      kCVPixelBufferMetalCompatibilityKey as String: true,
    ]
    var pool: CVPixelBufferPool?
    guard CVPixelBufferPoolCreate(kCFAllocatorDefault, nil, format as CFDictionary, &pool)
            == kCVReturnSuccess, let pool else { return nil }
    self.pool = pool
    self.width = width
    self.height = height
    super.init()
  }

  // Worker-only; when Flutter retains all buffers, drop the frame rather than
  // blocking or modifying a buffer still being sampled by the raster thread.
  func publish(_ rgba: UnsafeBufferPointer<UInt8>) -> Bool {
    guard let source = rgba.baseAddress else { return false }
    let limit = [kCVPixelBufferPoolAllocationThresholdKey as String: 3]
    var next: CVPixelBuffer?
    guard CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(
      kCFAllocatorDefault, pool, limit as CFDictionary, &next
    ) == kCVReturnSuccess, let next,
       CVPixelBufferLockBaseAddress(next, []) == kCVReturnSuccess else { return false }
    let ok: Bool
    if let destination = CVPixelBufferGetBaseAddress(next)?.assumingMemoryBound(to: UInt8.self) {
      ok = ocf_apple_copy_visual_frame(source, rgba.count, UInt32(width), UInt32(height),
                                       destination, CVPixelBufferGetBytesPerRow(next),
                                       CVPixelBufferGetDataSize(next)) != 0
    } else {
      ok = false
    }
    guard CVPixelBufferUnlockBaseAddress(next, []) == kCVReturnSuccess, ok else { return false }
    pixels.lock()
    current = next
    pixels.unlock()
    return true
  }

  // Flutter's raster thread owns the returned frame independently of the worker.
  func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    pixels.lock()
    defer { pixels.unlock() }
    return current.map { Unmanaged.passRetained($0) }
  }
}

// The Cocoa main/platform thread owns registration and shutdown. The renderer
// publishes on its serial worker. At most one main-thread wake is queued.
final class EyesOpenMacSurface {
  let id: Int64
  private let texture: EyesOpenMacTexture
  private let registry: FlutterTextureRegistry
  private let state = NSLock()
  private var notificationPending = false
  private var closed = false

  init?(registry: FlutterTextureRegistry, width: Int, height: Int) {
    precondition(Thread.isMainThread)
    guard let texture = EyesOpenMacTexture(width: width, height: height) else { return nil }
    let id = registry.register(texture)
    guard id != 0 else { return nil }
    self.id = id
    self.texture = texture
    self.registry = registry
  }

  func publish(_ rgba: UnsafeBufferPointer<UInt8>) -> Bool {
    state.lock()
    let active = !closed
    state.unlock()
    guard active, texture.publish(rgba) else { return false }

    state.lock()
    defer { state.unlock() }
    guard !closed else { return false }
    if !notificationPending {
      notificationPending = true
      DispatchQueue.main.async { [weak self] in self?.signalFrame() }
    }
    return true
  }

  private func signalFrame() {
    state.lock()
    notificationPending = false
    let active = !closed
    state.unlock()
    if active { registry.textureFrameAvailable(id) }
  }

  // The parent channel must call this on close, window teardown, or failure.
  func close() {
    precondition(Thread.isMainThread)
    state.lock()
    let wasClosed = closed
    closed = true
    state.unlock()
    if !wasClosed { registry.unregisterTexture(id) }
  }
}
#endif

#if OCF_MAIN_PROJECTM_MACOS_WORKER
// All CGL work has a serial worker. Flutter channel replies, lifecycle, and
// texture registration remain on Cocoa's main (platform) thread.
private final class EyesOpenMacWorker {
  let surface: EyesOpenMacSurface
  let queue = DispatchQueue(label: "org.ocfproject.ocf.eyes-open.macos", qos: .utility)
  let width: UInt32
  let height: UInt32
  private var renderer: UnsafeMutableRawPointer?
  private var pixels: [UInt8]

  init(surface: EyesOpenMacSurface, width: Int, height: Int) {
    self.surface = surface
    self.width = UInt32(width)
    self.height = UInt32(height)
    pixels = [UInt8](repeating: 0, count: width * height * 4)
  }

  func open(_ preset: String) -> Bool {
    renderer = preset.withCString { ocf_macos_projectm_open(width, height, $0) }
    return renderer != nil && frame([])
  }

  func change(_ preset: String) -> Bool {
    guard let renderer else { return false }
    return preset.withCString { ocf_macos_projectm_select(renderer, $0) } != 0 && frame([])
  }

  func original(_ preset: String, textures: String) -> Bool {
    guard let renderer else { return false }
    let accepted = preset.withCString { presetPath in
      textures.withCString { texturePath in
        ocf_macos_projectm_original(renderer, presetPath, texturePath) != 0
      }
    }
    return accepted && frame([])
  }

  func frame(_ pcm: [Float]) -> Bool {
    guard let renderer else { return false }
    let count = UInt32(pcm.count / 2)
    let ok = pcm.withUnsafeBufferPointer { samples in
      pixels.withUnsafeMutableBufferPointer { output in
        ocf_macos_projectm_frame(renderer, samples.baseAddress, count,
                                 output.baseAddress, output.count) != 0
      }
    }
    if ok {
      // Backpressure is routine. Flutter may retain the pool's three frames.
      _ = pixels.withUnsafeBufferPointer { surface.publish($0) }
    }
    return ok
  }

  func close() {
    surface.close()
    queue.async { [self] in
      if let renderer { ocf_macos_projectm_close(renderer) }
      renderer = nil
    }
  }
}

private final class EyesOpenMacChannel {
  private let channel: FlutterMethodChannel
  private let registry: FlutterTextureRegistry
  private var worker: EyesOpenMacWorker?
  private var animate = false
  private var opening = false
  private var framePending = false

  init(registrar: FlutterPluginRegistrar) {
    registry = registrar.textures
    channel = FlutterMethodChannel(name: "org.ocfproject.ocf.labs/visualizer",
                                   binaryMessenger: registrar.messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterMethodNotImplemented); return }
      self.handle(call, result)
    }
  }

  func close() {
    let previous = worker
    worker = nil
    animate = false
    opening = false
    framePending = false
    previous?.close()
  }

  private func error() -> FlutterError {
    FlutterError(code: "eyes_open_unavailable",
                 message: "Could not render the optional Eyes Open visualizer.", details: nil)
  }

  private func originalPaths(_ name: String) -> (String, String)? {
    // Selection receives a catalog key, never a native path. Dart has just
    // reverified the selected digest. Derive paths independently from our
    // actual private Application Support root and enforce durable consent.
    guard !name.isEmpty, name.utf8.count <= 255, name.hasSuffix(".milk"),
          name.rangeOfCharacter(from: .controlCharacters) == nil,
          !name.contains("/"), !name.contains("\\"), !name.contains(":"),
          let bundleID = Bundle.main.bundleIdentifier,
          bundleID.range(of: #"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$"#,
                         options: .regularExpression) != nil,
          let support = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: false
          )
    else { return nil }
    let appData = support.appendingPathComponent(bundleID, isDirectory: true)
    let gallery = appData.appendingPathComponent(".eyes-open-macos", isDirectory: true)
    for folder in [appData, gallery] {
      guard let values = try? folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
            values.isDirectory == true, values.isSymbolicLink == false
      else { return nil }
    }
    let approval = gallery.appendingPathComponent(".original-motion-consent-v1")
    guard let values = try? approval.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
          values.isRegularFile == true, values.isSymbolicLink == false, values.fileSize == 4,
          (try? Data(contentsOf: approval)) == Data("yes\n".utf8)
    else { return nil }
    let pack = gallery.appendingPathComponent(".milkdrop-ocf-original-v1", isDirectory: true)
    return (
      pack.appendingPathComponent("Milkdrop-Original", isDirectory: true)
        .appendingPathComponent(name).path,
      pack.appendingPathComponent("textures", isDirectory: true).path
    )
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    if call.method == "open" {
      guard worker == nil,
            let width = args["width"] as? Int, (1...1080).contains(width),
            let height = args["height"] as? Int, (1...1080).contains(height),
            let preset = args["preset"] as? String,
            ["square", "orbit", "ribbons"].contains(preset),
            let surface = EyesOpenMacSurface(registry: registry, width: width, height: height)
      else { result(error()); return }
      let next = EyesOpenMacWorker(surface: surface, width: width, height: height)
      worker = next
      opening = true
      next.queue.async { [weak self] in
        let ok = next.open(preset)
        DispatchQueue.main.async {
          guard let self, self.worker === next else {
            result(FlutterError(code: "eyes_open_closed", message: nil, details: nil))
            return
          }
          self.opening = false
          if ok { result(next.surface.id) }
          else { self.close(); result(self.error()) }
        }
      }
      return
    }
    guard ["state", "pcm", "setPreset", "setPackPreset", "close"].contains(call.method) else {
      result(FlutterMethodNotImplemented); return
    }
    guard let active = worker, !opening,
          let id = (args["id"] ?? args["textureId"]) as? Int64,
          id == active.surface.id
    else { result(nil); return }
    switch call.method {
    case "state":
      animate = args["animate"] as? Bool == true
      result(nil)
    case "close":
      close()
      result(nil)
    case "setPreset":
      guard let preset = args["preset"] as? String,
            ["square", "orbit", "ribbons"].contains(preset)
      else { result(false); return }
      active.queue.async { [weak self] in
        let changed = active.change(preset)
        DispatchQueue.main.async { result(self?.worker === active && changed) }
      }
    case "setPackPreset":
      guard let name = args["name"] as? String, let (preset, textures) = originalPaths(name)
      else { result(false); return }
      active.queue.async { [weak self] in
        let changed = active.original(preset, textures: textures)
        DispatchQueue.main.async { result(self?.worker === active && changed) }
      }
    case "pcm":
      guard animate, !framePending,
            let values = args["samples"] as? FlutterStandardTypedData,
            !values.data.isEmpty, values.data.count <= 4096,
            values.data.count.isMultiple(of: MemoryLayout<Float>.size * 2)
      else { result(nil); return }
      var samples = [Float](repeating: 0, count: values.data.count / MemoryLayout<Float>.size)
      _ = samples.withUnsafeMutableBytes { values.data.copyBytes(to: $0) }
      let packet = samples
      framePending = true
      active.queue.async { [weak self] in
        let ok = active.frame(packet)
        DispatchQueue.main.async {
          guard let self, self.worker === active else { result(nil); return }
          self.framePending = false
          if ok { result(nil) }
          else { self.close(); result(self.error()) }
        }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
#endif
