import Cocoa
#if OCF_MAIN_PROJECTM_MACOS
import CoreVideo
#endif
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerAppDataChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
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
