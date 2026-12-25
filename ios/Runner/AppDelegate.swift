import AVFAudio
import AVFoundation
import Flutter
import UIKit
import UniformTypeIdentifiers

// Replaced only by the verified payload builder in a disposable source archive.
// Ordinary builds have no locale capability. This is a native build binding,
// not an assertion of a publisher signature.
private let regularLocaleBuild: (revision: String, version: String, build: String, digest: String)? = nil
private let regularProductionLocaleBuild: (revision: String, version: String, build: String, digest: String)? = nil

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var pendingAudioPicker: FlutterResult?
  private var audioImportInProgress = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerAppDataChannel(messenger: engineBridge.applicationRegistrar.messenger())
    registerRegularLocaleChannel(messenger: engineBridge.applicationRegistrar.messenger())
  }

  private func registerRegularLocaleChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "org.ocfproject.ocf/apple-locale", binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "regularLocaleEvidence" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let package = Bundle.main.bundleIdentifier else {
        result(nil)
        return
      }
      let production = package == "org.ocfproject.ocf"
      let preview = package == "org.ocfproject.ocfPreview"
      guard (production && regularLocaleBuild == nil) ||
            (preview && regularProductionLocaleBuild == nil),
            let mark = production ? regularProductionLocaleBuild : regularLocaleBuild,
            (Bundle.main.object(forInfoDictionaryKey: "CFBundlePackageType") as? String) == "APPL",
            (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) == "0.1.0",
            (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String) == mark.build else {
        result(nil)
        return
      }
      result([
        "channel": production ? "apple-ios-production" : "apple-ios-preview",
        "package": package,
        "appRevision": mark.revision,
        "versionName": mark.version,
        "versionCode": mark.build,
        "receiptSha256": mark.digest,
      ])
    }
  }

  // The Files picker grants temporary read access to exactly one selected
  // document. Coordinate and copy it into app-private intake before returning
  // to Dart. No provider path or security-scoped bookmark is retained.
  private func pickAudio(_ result: @escaping FlutterResult) {
    guard pendingAudioPicker == nil, !audioImportInProgress else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil))
      return
    }
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState == .foregroundActive }
      .flatMap { $0.windows }
    guard var presenter = windows.first(where: { $0.isKeyWindow })?.rootViewController else {
      result(FlutterError(code: "picker_unavailable", message: nil, details: nil))
      return
    }
    while let next = presenter.presentedViewController { presenter = next }
    guard !presenter.isBeingDismissed else {
      result(FlutterError(code: "picker_unavailable", message: nil, details: nil))
      return
    }
    let types = ["wav", "flac", "mp3"].compactMap { UTType(filenameExtension: $0) }
    guard types.count == 3 else {
      result(FlutterError(code: "picker_unavailable", message: nil, details: nil))
      return
    }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
    picker.allowsMultipleSelection = false
    picker.delegate = self
    pendingAudioPicker = result
    presenter.present(picker, animated: true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let callback = pendingAudioPicker
    pendingAudioPicker = nil
    callback?(nil)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let callback = pendingAudioPicker else { return }
    pendingAudioPicker = nil
    guard urls.count == 1, let url = urls.first, url.isFileURL else {
      callback(nil)
      return
    }
    audioImportInProgress = true
    DispatchQueue.global(qos: .userInitiated).async {
      let response: Any
      do {
        response = try self.stageSelectedAudio(url)
      } catch {
        response = FlutterError(code: "picker_read_failed", message: nil, details: nil)
      }
      DispatchQueue.main.async {
        self.audioImportInProgress = false
        callback(response)
      }
    }
  }

  private func stageSelectedAudio(_ url: URL) throws -> [String: String] {
    let invalid = CocoaError(.fileReadUnknown)
    let ext = url.pathExtension.lowercased()
    guard ["wav", "flac", "mp3"].contains(ext) else { throw invalid }
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    let manager = FileManager.default
    let intake = try appDataRoot().appendingPathComponent("apple-intake", isDirectory: true)
    if !manager.fileExists(atPath: intake.path) {
      try manager.createDirectory(at: intake, withIntermediateDirectories: false)
    }
    let intakeValues = try intake.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
    guard intakeValues.isDirectory == true && intakeValues.isSymbolicLink == false else { throw invalid }
    let target = intake.appendingPathComponent("ocf-\(UUID().uuidString).\(ext)", isDirectory: false)
    var completed = false
    defer { if !completed { try? manager.removeItem(at: target) } }
    var coordinateError: NSError?
    var copyError: Error?
    var copiedFile = false
    let limit: Int64 = 4 * 1024 * 1024 * 1024
    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinateError) { readable in
      do {
        let values = try readable.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isRegularFile == true && values.isSymbolicLink == false,
              let length = values.fileSize, length > 0, Int64(length) <= limit else { throw invalid }
        guard manager.createFile(atPath: target.path, contents: nil) else { throw invalid }
        let input = try FileHandle(forReadingFrom: readable)
        defer { try? input.close() }
        let output = try FileHandle(forWritingTo: target)
        defer { try? output.close() }
        var copied: Int64 = 0
        while let bytes = try input.read(upToCount: 128 * 1024), !bytes.isEmpty {
          copied += Int64(bytes.count)
          guard copied <= limit else { throw invalid }
          try output.write(contentsOf: bytes)
        }
        guard copied == Int64(length) else { throw invalid }
        try output.synchronize()
        copiedFile = true
      } catch { copyError = error }
    }
    if let error = coordinateError { throw error }
    if let error = copyError { throw error }
    guard copiedFile else { throw invalid }
    completed = true
    return ["path": target.path, "name": url.lastPathComponent]
  }

  private func appDataRoot() throws -> URL {
    guard let bundleID = Bundle.main.bundleIdentifier,
          bundleID.range(of: #"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$"#,
                         options: .regularExpression) != nil else {
      throw CocoaError(.fileReadUnknown)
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
      throw CocoaError(.fileReadUnknown)
    }
    return root
  }

  // Keep this channel aligned with the Android/Dart appData contract. Do not
  // read Downloads, Documents, or any previous installation's data here.
  private func registerAppDataChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "org.ocfproject.ocf.preview/files", binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterError(code: "app_data_unavailable", message: nil, details: nil)); return }
      if call.method == "requestMicrophone" {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: result(true)
        case .notDetermined:
          AVCaptureDevice.requestAccess(for: .audio) { allowed in
            DispatchQueue.main.async { result(allowed) }
          }
        case .denied, .restricted: result(false)
        @unknown default: result(false)
        }
        return
      }
      if call.method == "pickAudio" { self.pickAudio(result); return }
      if call.method == "detectedPlaybackEffects" {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        let spatial = outputs.contains { $0.isSpatialAudioEnabled }
        let mono = UIAccessibility.isMonoAudioEnabled
        if spatial || mono {
          let route = outputs.isEmpty ? "" : String(outputs.map { $0.uid }.sorted().joined(separator: "|").hashValue)
          result(["route": route, "spatial": spatial, "mono": mono])
        } else {
          result(nil)
        }
        return
      }
      guard call.method == "appData" else {
        result(FlutterMethodNotImplemented)
        return
      }
      do {
        result(try self.appDataRoot().path)
      } catch {
        result(FlutterError(code: "app_data_unavailable",
                            message: "Could not open app-private storage.", details: nil))
      }
    }
  }
}
