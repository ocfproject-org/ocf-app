import AVFAudio
import AVFoundation
import Flutter
import UIKit
import UniformTypeIdentifiers

// Replaced only by the verified payload builder in a disposable source archive.
// Ordinary builds have no locale capability. This is a native build binding,
// not an assertion of a publisher signature.
private let regularLocaleBuild: (revision: String, version: String, build: String, digest: String, marketing: String)? = nil
private let regularProductionLocaleBuild: (revision: String, version: String, build: String, digest: String, marketing: String)? = nil

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var pendingAudioPicker: FlutterResult?
  private lazy var guidedVisuals = GuidedAppleRegistration(presenter: { [weak self] in self?.activePresenter() })
  private var portableKind: ApplePortableKind?
  private var pendingPortableExport: FlutterResult?
  private lazy var backupBridge = AppleBackupChannel(root: { [weak self] in
    guard let self else { throw AppleBackupError.unavailable }
    return try self.appDataRoot()
  })
  private var backupOperation = false
  private var pendingBackupOpen: (FlutterResult, Bool)?
  private var pendingBackupSave: (FlutterResult, URL?, Int64, String)?
  private var pendingOfficialExport: (FlutterResult, URL, [AppleOfficialExportItem])?

  private var audioImportInProgress = false
  private var pendingRecipe: FlutterResult?
  private var appleSources: AppleSourceChannels?
  private var recipeLimit = 0
  private var recipeExtensions = ["json"]
  private var recipeExportDirectory: URL?


  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    OcfReminderChannel.shared.installDelegate()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let guidedRegistrar = engineBridge.applicationRegistrar
    appleSources = AppleSourceChannels.attach(messenger: guidedRegistrar.messenger())
    guidedVisuals.register(messenger: guidedRegistrar.messenger(), root: { [weak self] in
      guard let self = self else { throw CocoaError(.fileReadUnknown) }
      return try self.appDataRoot()
    }) { factory, type in guidedRegistrar.register(factory, withId: type) }
    registerAppDataChannel(messenger: engineBridge.applicationRegistrar.messenger())
    registerRegularLocaleChannel(messenger: engineBridge.applicationRegistrar.messenger())
    clearStaleRecipeExports()
    if let root = try? appDataRoot() { AppleOfficialExport.recoverIOSStage(root: root) }
    registerRecipeChannel(messenger: engineBridge.applicationRegistrar.messenger())
    OcfReminderChannel.shared.register(messenger: engineBridge.applicationRegistrar.messenger())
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
            (production ? ["0.1.0", "1.0"].contains(mark.marketing) : mark.marketing == "0.1.0"),
            (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) == mark.marketing,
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
  private func pickAudio(_ result: @escaping FlutterResult, kind: ApplePortableKind? = nil) {
    guard pendingAudioPicker == nil, pendingRecipe == nil, pendingPortableExport == nil, !backupOperation, !backupBridge.busy, !audioImportInProgress else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil))
      return
    }
    guard let presenter = activePresenter() else {
      result(FlutterError(code: "picker_unavailable", message: nil, details: nil))
      return
    }
    let extensions = kind?.extensions ?? ["wav", "flac", "mp3", "m4a"]
    let types = extensions.compactMap { UTType(filenameExtension: $0) }
    guard types.count == extensions.count else {
      result(FlutterError(code: "picker_unavailable", message: nil, details: nil))
      return
    }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
    picker.allowsMultipleSelection = false
    picker.delegate = self
    portableKind = kind
    pendingAudioPicker = result
    presenter.present(picker, animated: true)
  }

  private func activePresenter() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState == .foregroundActive }
      .flatMap { $0.windows }
    guard var presenter = windows.first(where: { $0.isKeyWindow })?.rootViewController else { return nil }
    while let next = presenter.presentedViewController { presenter = next }
    return presenter.isBeingDismissed ? nil : presenter
  }

  private func registerRecipeChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "org.ocfproject.ocf/apple-recipes", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterError(code: "picker_unavailable", message: nil, details: nil)); return }
      guard call.method == "pickRecipeJson" || call.method == "saveRecipeJson" else {
        result(FlutterMethodNotImplemented); return
      }
      guard self.pendingAudioPicker == nil, self.pendingRecipe == nil, self.pendingPortableExport == nil, !self.backupOperation, !self.backupBridge.busy,
            !self.audioImportInProgress, let presenter = self.activePresenter(),
            let args = call.arguments as? [String: Any] else {
        result(FlutterError(code: "picker_unavailable", message: nil, details: nil)); return
      }
      let picker: UIDocumentPickerViewController
      if call.method == "pickRecipeJson" {
        guard let limit = args["limit"] as? Int, (1...262144).contains(limit) else {
          result(FlutterError(code: "invalid_recipe", message: nil, details: nil)); return
        }
        self.recipeLimit = limit
        self.recipeExtensions = ["json"]
        picker = UIDocumentPickerViewController(forOpeningContentTypes: [.json], asCopy: false)
      } else {
        guard let name = args["name"] as? String,
              name.hasSuffix(".json"), !name.hasPrefix("."), name.utf8.count <= 185,
              name.rangeOfCharacter(from: CharacterSet(charactersIn: "/\\:").union(.controlCharacters)) == nil,
              let typed = args["bytes"] as? FlutterStandardTypedData,
              (1...262144).contains(typed.data.count) else {
          result(FlutterError(code: "invalid_recipe", message: nil, details: nil)); return
        }
        let directory = FileManager.default.temporaryDirectory
          .appendingPathComponent("ocf-recipe-export-\(UUID().uuidString)", isDirectory: true)
        do {
          try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
          let document = directory.appendingPathComponent(name)
          try typed.data.write(to: document, options: .atomic)
          self.recipeExportDirectory = directory
          picker = UIDocumentPickerViewController(forExporting: [document], asCopy: true)
        } catch {
          try? FileManager.default.removeItem(at: directory)
          result(FlutterError(code: "recipe_write_failed", message: nil, details: nil)); return
        }
      }
      picker.allowsMultipleSelection = false
      picker.delegate = self
      self.pendingRecipe = result
      presenter.present(picker, animated: true)
    }
  }

  private func clearStaleRecipeExports() {
    let manager = FileManager.default
    let temp = manager.temporaryDirectory
    guard let entries = try? manager.contentsOfDirectory(at: temp, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else { return }
    for entry in entries where entry.lastPathComponent.hasPrefix("ocf-recipe-export-") {
      let suffix = String(entry.lastPathComponent.dropFirst("ocf-recipe-export-".count))
      guard UUID(uuidString: suffix) != nil,
            let values = try? entry.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
            values.isDirectory == true, values.isSymbolicLink == false else { continue }
      try? manager.removeItem(at: entry)
    }
  }

  private func clearRecipeExport() {
    if let directory = recipeExportDirectory { try? FileManager.default.removeItem(at: directory) }
    recipeExportDirectory = nil
  }

  private func pickSmallDocument(_ result: @escaping FlutterResult, screenshot: Bool) {
    guard pendingAudioPicker == nil, pendingRecipe == nil, pendingPortableExport == nil, !backupOperation, !backupBridge.busy,
          !audioImportInProgress, let presenter = activePresenter() else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil)); return
    }
    // Keep these exact bounds aligned with WebBackup.maxBytes and
    // diagnostic_screenshot.dart. Neither route writes any temp file.
    recipeLimit = screenshot ? 8*1024*1024 : 2*1024*1024 + 16*1024 + 128*1024
    recipeExtensions = screenshot ? ["png", "jpg", "jpeg"] : ["json"]
    let types = recipeExtensions.compactMap { UTType(filenameExtension: $0) }
    guard types.count == recipeExtensions.count else {
      result(FlutterError(code: "picker_unavailable", message: nil, details: nil)); return
    }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
    picker.allowsMultipleSelection = false
    picker.delegate = self
    pendingRecipe = result
    presenter.present(picker, animated: true)
  }

  private func chooseBackup(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard pendingAudioPicker == nil, pendingRecipe == nil, pendingPortableExport == nil,
          !backupOperation, !backupBridge.busy, !audioImportInProgress,
          let presenter = activePresenter(), let type = UTType(filenameExtension: "ocfbackup") else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil)); return
    }
    let args = call.arguments as? [String: Any]
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [type], asCopy: false)
    picker.allowsMultipleSelection = false
    picker.delegate = self
    backupOperation = true
    pendingBackupOpen = (result, args?["selective"] as? Bool == true)
    presenter.present(picker, animated: true)
  }

  private func saveBackup(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard pendingAudioPicker == nil, pendingRecipe == nil, pendingPortableExport == nil,
          !backupOperation, !backupBridge.busy, !audioImportInProgress,
          let args = call.arguments as? [String: Any],
          let name = args["name"] as? String, AppleBackupIntegrity.validName(name),
          let path = args["path"] as? String, let bytes = args["bytes"] as? Int64,
          let sha = args["sha256"] as? String else {
      result(FlutterError(code: "backup_write", message: nil, details: nil)); return
    }
    backupOperation = true
    DispatchQueue.global(qos: .userInitiated).async {
      var link: URL?
      do {
        let source = try AppleBackupIntegrity.verifyPrepared(path, root: self.appDataRoot(), bytes: bytes, sha: sha)
        // Do not create another potentially 32 GiB staging copy just to
        // supply the user-facing filename. A same-directory private hard link
        // has the same verified inode; never overwrite an existing link.
        let named = source.deletingLastPathComponent().appendingPathComponent(name)
        if named.path != source.path {
          try FileManager.default.linkItem(at: source, to: named)
          link = named
        }
        let ownedLink = link
        DispatchQueue.main.async {
          guard let presenter = self.activePresenter() else {
            if let ownedLink { try? FileManager.default.removeItem(at: ownedLink) }
            self.backupOperation = false
            result(FlutterError(code: "picker_unavailable", message: nil, details: nil)); return
          }
          let picker = UIDocumentPickerViewController(forExporting: [named], asCopy: true)
          picker.allowsMultipleSelection = false
          picker.delegate = self
          self.pendingBackupSave = (result, ownedLink, bytes, sha)
          presenter.present(picker, animated: true)
        }
      } catch {
        if let link { try? FileManager.default.removeItem(at: link) }
        DispatchQueue.main.async { self.backupOperation = false; result(AppleBackupChannel.failure(error)) }
      }
    }
  }

  private func exportOfficial(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard pendingAudioPicker == nil, pendingRecipe == nil, pendingPortableExport == nil,
          !backupOperation, !backupBridge.busy, !audioImportInProgress else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil)); return
    }
    backupOperation = true
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let root = try self.appDataRoot()
        let items = try AppleOfficialExport.prepare(call.arguments, root: root)
        let (stage, links) = try AppleOfficialExport.makeIOSStage(items, root: root)
        DispatchQueue.main.async {
          guard let presenter = self.activePresenter() else {
            try? FileManager.default.removeItem(at: stage)
            self.backupOperation = false
            result(FlutterError(code: "picker_unavailable", message: nil, details: nil)); return
          }
          let picker = UIDocumentPickerViewController(forExporting: links, asCopy: true)
          picker.delegate = self
          self.pendingOfficialExport = (result, stage, items)
          presenter.present(picker, animated: true)
        }
      } catch {
        DispatchQueue.main.async {
          self.backupOperation = false
          result(FlutterError(code: "official_export_source", message: nil, details: nil))
        }
      }
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    if let pending = pendingOfficialExport {
      pendingOfficialExport = nil; backupOperation = false
      try? FileManager.default.removeItem(at: pending.1)
      pending.0(nil); return
    }
    if let pending = pendingBackupOpen {
      pendingBackupOpen = nil; backupOperation = false; pending.0(nil); return
    }
    if let pending = pendingBackupSave {
      pendingBackupSave = nil; backupOperation = false
      if let link = pending.1 { try? FileManager.default.removeItem(at: link) }
      pending.0(nil); return
    }
    if let callback = pendingPortableExport { pendingPortableExport = nil; callback(false); return }
    if let callback = pendingRecipe {
      let exporting = recipeExportDirectory != nil
      pendingRecipe = nil
      clearRecipeExport()
      if exporting { callback(false) } else { callback(nil) }
      return
    }
    let callback = pendingAudioPicker
    pendingAudioPicker = nil
    portableKind = nil
    callback?(nil)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    if let pending = pendingOfficialExport {
      pendingOfficialExport = nil
      DispatchQueue.global(qos: .userInitiated).async {
        let receipt = AppleOfficialExport.verifyIOS(urls, items: pending.2,
          privateRoot: URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true))
        try? FileManager.default.removeItem(at: pending.1)
        DispatchQueue.main.async { self.backupOperation = false; pending.0(receipt) }
      }
      return
    }
    if let pending = pendingBackupOpen {
      pendingBackupOpen = nil
      guard urls.count == 1, let url = urls.first else { backupOperation = false; pending.0(nil); return }
      backupBridge.open(url, selective: pending.1) { response in
        self.backupOperation = false
        pending.0(response)
      }
      return
    }
    if let pending = pendingBackupSave {
      pendingBackupSave = nil
      guard urls.count == 1, let url = urls.first else {
        if let link = pending.1 { try? FileManager.default.removeItem(at: link) }
        backupOperation = false; pending.0(nil); return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let response: Any
        do {
          // The picker callback alone is not a verified backup. If the
          // provider does not grant readback, report an unverified save.
          try AppleBackupIntegrity.requireExternal(url, privateRoot: URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true))
          let name = try AppleBackupIntegrity.verifyDestination(url, bytes: pending.2, sha: pending.3)
          response = ["name": name, "bytes": pending.2, "sha256": pending.3] as [String: Any]
        } catch { response = AppleBackupChannel.failure(AppleBackupError.unverified) }
        if let link = pending.1 { try? FileManager.default.removeItem(at: link) }
        DispatchQueue.main.async { self.backupOperation = false; pending.0(response) }
      }
      return
    }
    if let callback = pendingPortableExport { pendingPortableExport = nil; callback(urls.count == 1); return }
    if let callback = pendingRecipe {
      pendingRecipe = nil
      if recipeExportDirectory != nil {
        clearRecipeExport()
        callback(urls.count == 1)
        return
      }
      guard urls.count == 1, let url = urls.first else { callback(nil); return }
      let limit = recipeLimit
      let extensions = recipeExtensions
      audioImportInProgress = true
      DispatchQueue.global(qos: .userInitiated).async {
        let response: Any
        do { response = FlutterStandardTypedData(bytes: try ApplePortableTransfer.readSelectedBytes(url, extensions: extensions, limit: limit)) }
        catch { response = FlutterError(code: "recipe_read_failed", message: nil, details: nil) }
        DispatchQueue.main.async { self.audioImportInProgress = false; callback(response) }
      }
      return
    }
    guard let callback = pendingAudioPicker else { return }
    pendingAudioPicker = nil
    let kind = portableKind
    portableKind = nil
    guard urls.count == 1, let url = urls.first, url.isFileURL else {
      callback(nil)
      return
    }
    audioImportInProgress = true
    DispatchQueue.global(qos: .userInitiated).async {
      let response: Any
      do {
        if let kind { response = try ApplePortableTransfer.stage(url, root: self.appDataRoot(), kind: kind) }
        else { response = try self.stageSelectedAudio(url) }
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
    guard ["wav", "flac", "mp3", "m4a"].contains(ext) else { throw invalid }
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

  private func exportPortable(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard pendingAudioPicker == nil, pendingRecipe == nil, pendingPortableExport == nil, !backupOperation, !backupBridge.busy,
          !audioImportInProgress, let presenter = activePresenter(),
          let args = call.arguments as? [String: Any], let path = args["path"] as? String else {
      result(FlutterError(code: "picker_unavailable", message: nil, details: nil)); return
    }
    do {
      let source = try ApplePortableTransfer.validatedExport(path, root: appDataRoot())
      let picker = UIDocumentPickerViewController(forExporting: [source], asCopy: true)
      picker.delegate = self
      picker.allowsMultipleSelection = false
      pendingPortableExport = result
      presenter.present(picker, animated: true)
    } catch {
      result(FlutterError(code: "export_failed", message: nil, details: nil))
    }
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
      if self.backupBridge.handle(call, result: result) { return }
      if call.method == "pickNativeBackupStream" { self.chooseBackup(call, result: result); return }
      if call.method == "saveAppleNativeBackup" { self.saveBackup(call, result: result); return }
      if call.method == "exportOfflineOfficialAudio" { self.exportOfficial(call, result: result); return }
      if call.method == "pickAudio" { self.pickAudio(result); return }
      if call.method == "pickSession" { self.pickAudio(result, kind: .session); return }
      if call.method == "pickArtwork" { self.pickAudio(result, kind: .artwork); return }
      if call.method == "pickWebBackup" { self.pickSmallDocument(result, screenshot: false); return }
      if call.method == "pickDiagnosticsScreenshot" { self.pickSmallDocument(result, screenshot: true); return }
      if call.method == "saveSession" { self.exportPortable(call, result: result); return }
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
