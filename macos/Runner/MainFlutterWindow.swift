import Cocoa
import AVFoundation
import FlutterMacOS
import UniformTypeIdentifiers

// Replaced only by the verified payload builder in a disposable source archive.
// Ordinary builds have no locale capability. This is a native build binding,
// not an assertion of a publisher signature.
private let regularLocaleBuild: (revision: String, version: String, build: String, digest: String, marketing: String)? = nil
private let regularProductionLocaleBuild: (revision: String, version: String, build: String, digest: String, marketing: String)? = nil

class MainFlutterWindow: NSWindow {
  private var audioPickerOpen = false
  private var appleSources: AppleSourceChannels?
  private lazy var guidedVisuals = GuidedAppleRegistration(window: self)
  private var recipePickerOpen = false
  private lazy var backupBridge = AppleBackupChannel(root: { [weak self] in
    guard let self else { throw AppleBackupError.unavailable }
    return try self.appDataRoot()
  })
  private var selectedAudio: URL?
  private var selectedAudioScope = false

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    appleSources = AppleSourceChannels.attach(messenger: flutterViewController.engine.binaryMessenger)
    let guidedRegistrar = flutterViewController.registrar(forPlugin: "OCFGuidedVisualHosts")
    guidedVisuals.register(messenger: flutterViewController.engine.binaryMessenger, root: { [weak self] in
      guard let self = self else { throw CocoaError(.fileReadUnknown) }
      return try self.appDataRoot()
    }) { factory, type in guidedRegistrar.register(factory, withId: type) }
    registerAppDataChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerRegularLocaleChannel(messenger: flutterViewController.engine.binaryMessenger)
    OcfReminderChannel.shared.register(messenger: flutterViewController.engine.binaryMessenger)

    registerAudioImportChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerRecipeChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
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
        "channel": production ? "apple-macos-production" : "apple-macos-preview",
        "package": package,
        "appRevision": mark.revision,
        "versionName": mark.version,
        "versionCode": mark.build,
        "receiptSha256": mark.digest,
      ])
    }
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
        guard !self.audioPickerOpen, !self.recipePickerOpen, !self.backupBridge.busy, self.selectedAudio == nil else {
          result(FlutterError(code: "picker_busy", message: nil, details: nil))
          return
        }
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        panel.allowedContentTypes = ["wav", "flac", "mp3", "m4a"].compactMap { UTType(filenameExtension: $0) }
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

  private func registerRecipeChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "org.ocfproject.ocf/apple-recipes", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { result(FlutterError(code: "picker_unavailable", message: nil, details: nil)); return }
      guard call.method == "pickRecipeJson" || call.method == "saveRecipeJson" else {
        result(FlutterMethodNotImplemented); return
      }
      guard !self.audioPickerOpen, self.selectedAudio == nil, !self.recipePickerOpen, !self.backupBridge.busy,
            let args = call.arguments as? [String: Any] else {
        result(FlutterError(code: "picker_busy", message: nil, details: nil)); return
      }
      if call.method == "pickRecipeJson" {
        guard let limit = args["limit"] as? Int, (1...262144).contains(limit) else {
          result(FlutterError(code: "invalid_recipe", message: nil, details: nil)); return
        }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        self.recipePickerOpen = true
        panel.beginSheetModal(for: self) { response in
          guard response == .OK, let url = panel.url, url.isFileURL else {
            self.recipePickerOpen = false; result(nil); return
          }
          DispatchQueue.global(qos: .userInitiated).async {
            let response: Any
            do { response = FlutterStandardTypedData(bytes: try ApplePortableTransfer.readSelectedBytes(url, extensions: ["json"], limit: limit)) }
            catch { response = FlutterError(code: "recipe_read_failed", message: nil, details: nil) }
            DispatchQueue.main.async { self.recipePickerOpen = false; result(response) }
          }
        }
      } else {
        guard let name = args["name"] as? String,
              name.hasSuffix(".json"), !name.hasPrefix("."), name.utf8.count <= 185,
              name.rangeOfCharacter(from: CharacterSet(charactersIn: "/\\:").union(.controlCharacters)) == nil,
              let typed = args["bytes"] as? FlutterStandardTypedData,
              (1...262144).contains(typed.data.count) else {
          result(FlutterError(code: "invalid_recipe", message: nil, details: nil)); return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = name
        panel.canCreateDirectories = true
        self.recipePickerOpen = true
        panel.beginSheetModal(for: self) { response in
          guard response == .OK, let url = panel.url, url.isFileURL else {
            self.recipePickerOpen = false; result(false); return
          }
          DispatchQueue.global(qos: .userInitiated).async {
            let response: Any
            do { try self.writeRecipe(typed.data, to: url); response = true }
            catch { response = FlutterError(code: "recipe_write_failed", message: nil, details: nil) }
            DispatchQueue.main.async { self.recipePickerOpen = false; result(response) }
          }
        }
      }
    }
  }

  private func pickSmallDocument(_ result: @escaping FlutterResult, screenshot: Bool) {
    guard !audioPickerOpen, !recipePickerOpen, !backupBridge.busy, selectedAudio == nil else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil)); return
    }
    let limit = screenshot ? 8*1024*1024 : 2*1024*1024 + 16*1024 + 128*1024
    let extensions = screenshot ? ["png", "jpg", "jpeg"] : ["json"]
    let panel = NSOpenPanel()
    panel.allowedContentTypes = extensions.compactMap { UTType(filenameExtension: $0) }
    guard panel.allowedContentTypes.count == extensions.count else {
      result(FlutterError(code: "picker_unavailable", message: nil, details: nil)); return
    }
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    panel.resolvesAliases = false
    recipePickerOpen = true
    panel.beginSheetModal(for: self) { response in
      guard response == .OK, let url = panel.url, url.isFileURL else {
        self.recipePickerOpen = false; result(nil); return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let response: Any
        do { response = FlutterStandardTypedData(bytes: try ApplePortableTransfer.readSelectedBytes(url, extensions: extensions, limit: limit)) }
        catch { response = FlutterError(code: "picker_read_failed", message: nil, details: nil) }
        DispatchQueue.main.async { self.recipePickerOpen = false; result(response) }
      }
    }
  }

  private func writeRecipe(_ data: Data, to url: URL) throws {
    let invalid = CocoaError(.fileWriteUnknown)
    guard url.pathExtension.lowercased() == "json" else { throw invalid }
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    var coordinateError: NSError?
    var writeError: Error?
    var completed = false
    NSFileCoordinator().coordinate(writingItemAt: url, options: [.forReplacing], error: &coordinateError) { destination in
      do {
        guard (try? FileManager.default.destinationOfSymbolicLink(atPath: destination.path)) == nil else { throw invalid }
        if FileManager.default.fileExists(atPath: destination.path) {
          let info = try destination.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
          guard info.isRegularFile == true, info.isSymbolicLink == false else { throw invalid }
        }
        // The Save panel grants only the explicitly chosen destination.
        // Atomic replacement preserves any old file on failure.
        try data.write(to: destination, options: .atomic)
        completed = true
      } catch { writeError = error }
    }
    if let error = coordinateError { throw error }
    if let error = writeError { throw error }
    guard completed else { throw invalid }
  }

  private func pickPortable(_ kind: ApplePortableKind, result: @escaping FlutterResult) {
    guard !audioPickerOpen, !recipePickerOpen, !backupBridge.busy, selectedAudio == nil else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil)); return
    }
    let panel = NSOpenPanel()
    panel.allowedContentTypes = kind.extensions.compactMap { UTType(filenameExtension: $0) }
    guard panel.allowedContentTypes.count == kind.extensions.count else {
      result(FlutterError(code: "picker_unavailable", message: nil, details: nil)); return
    }
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    panel.resolvesAliases = false
    recipePickerOpen = true
    panel.beginSheetModal(for: self) { response in
      guard response == .OK, let url = panel.url, url.isFileURL else {
        self.recipePickerOpen = false; result(nil); return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let response: Any
        do { response = try ApplePortableTransfer.stage(url, root: self.appDataRoot(), kind: kind) }
        catch { response = FlutterError(code: "picker_read_failed", message: nil, details: nil) }
        DispatchQueue.main.async { self.recipePickerOpen = false; result(response) }
      }
    }
  }

  private func exportPortable(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard !audioPickerOpen, !recipePickerOpen, !backupBridge.busy, selectedAudio == nil,
          let args = call.arguments as? [String: Any], let path = args["path"] as? String else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil)); return
    }
    let source: URL
    do { source = try ApplePortableTransfer.validatedExport(path, root: appDataRoot()) }
    catch { result(FlutterError(code: "export_failed", message: nil, details: nil)); return }
    guard let type = UTType(filenameExtension: source.pathExtension) else {
      result(FlutterError(code: "export_failed", message: nil, details: nil)); return
    }
    let panel = NSSavePanel()
    panel.allowedContentTypes = [type]
    panel.nameFieldStringValue = source.lastPathComponent
    panel.canCreateDirectories = true
    let replace = ["json", "zip"].contains(source.pathExtension.lowercased())
    recipePickerOpen = true
    panel.beginSheetModal(for: self) { response in
      guard response == .OK, let url = panel.url, url.isFileURL else {
        self.recipePickerOpen = false; result(false); return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let response: Any
        do { try ApplePortableTransfer.save(source, to: url, replace: replace); response = true }
        catch { response = FlutterError(code: "export_failed", message: nil, details: nil) }
        DispatchQueue.main.async { self.recipePickerOpen = false; result(response) }
      }
    }
  }

  private func chooseBackup(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard !audioPickerOpen, !recipePickerOpen, !backupBridge.busy, selectedAudio == nil,
          let type = UTType(filenameExtension: "ocfbackup") else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil)); return
    }
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [type]
    panel.canChooseFiles = true
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    panel.resolvesAliases = false
    let args = call.arguments as? [String: Any]
    recipePickerOpen = true
    panel.beginSheetModal(for: self) { response in
      self.recipePickerOpen = false
      guard response == .OK, let url = panel.url, url.isFileURL else { result(nil); return }
      self.backupBridge.open(url, selective: args?["selective"] as? Bool == true, result: result)
    }
  }

  private func saveBackup(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard !audioPickerOpen, !recipePickerOpen, !backupBridge.busy, selectedAudio == nil,
          let args = call.arguments as? [String: Any],
          let name = args["name"] as? String, AppleBackupIntegrity.validName(name),
          let path = args["path"] as? String, let bytes = args["bytes"] as? Int64,
          let sha = args["sha256"] as? String,
          let type = UTType(filenameExtension: "ocfbackup") else {
      result(FlutterError(code: "backup_write", message: nil, details: nil)); return
    }
    recipePickerOpen = true
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let source = try AppleBackupIntegrity.verifyPrepared(path, root: self.appDataRoot(), bytes: bytes, sha: sha)
        DispatchQueue.main.async {
          let panel = NSSavePanel()
          panel.allowedContentTypes = [type]
          panel.nameFieldStringValue = name
          panel.canCreateDirectories = true
          panel.beginSheetModal(for: self) { response in
            guard response == .OK, let destination = panel.url, destination.isFileURL else {
              self.recipePickerOpen = false; result(nil); return
            }
            DispatchQueue.global(qos: .userInitiated).async {
              let response: Any
              do {
                try AppleBackupIntegrity.requireExternal(destination, privateRoot: self.appDataRoot())
                let saved = try AppleBackupIntegrity.saveNew(source, destination: destination, bytes: bytes, sha: sha)
                response = ["name": saved, "bytes": bytes, "sha256": sha] as [String: Any]
              } catch { response = AppleBackupChannel.failure(error) }
              DispatchQueue.main.async { self.recipePickerOpen = false; result(response) }
            }
          }
        }
      } catch {
        DispatchQueue.main.async { self.recipePickerOpen = false; result(AppleBackupChannel.failure(error)) }
      }
    }
  }

  private func exportOfficial(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard !audioPickerOpen, !recipePickerOpen, !backupBridge.busy, selectedAudio == nil else {
      result(FlutterError(code: "picker_busy", message: nil, details: nil)); return
    }
    recipePickerOpen = true
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let root = try self.appDataRoot()
        let items = try AppleOfficialExport.prepare(call.arguments, root: root)
        DispatchQueue.main.async {
          let panel = NSOpenPanel()
          panel.canChooseFiles = false
          panel.canChooseDirectories = true
          panel.canCreateDirectories = true
          panel.resolvesAliases = false
          panel.allowsMultipleSelection = false
          panel.beginSheetModal(for: self) { response in
            guard response == .OK, let folder = panel.url, folder.isFileURL else {
              self.recipePickerOpen = false; result(nil); return
            }
            DispatchQueue.global(qos: .userInitiated).async {
              let response: Any
              do { response = try AppleOfficialExport.copyMac(items, folder: folder, root: root) }
              catch { response = FlutterError(code: "official_export_destination", message: nil, details: nil) }
              DispatchQueue.main.async { self.recipePickerOpen = false; result(response) }
            }
          }
        }
      } catch {
        DispatchQueue.main.async {
          self.recipePickerOpen = false
          result(FlutterError(code: "official_export_source", message: nil, details: nil))
        }
      }
    }
  }

  private func appDataRoot() throws -> URL {
    guard let bundleID = Bundle.main.bundleIdentifier,
          bundleID.range(of: #"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$"#,
                         options: .regularExpression) != nil else { throw CocoaError(.fileReadUnknown) }
    let manager = FileManager.default
    let support = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                  appropriateFor: nil, create: true)
    let root = support.appendingPathComponent(bundleID, isDirectory: true)
    try manager.createDirectory(at: root, withIntermediateDirectories: true)
    let values = try root.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
    guard values.isDirectory == true && values.isSymbolicLink == false else { throw CocoaError(.fileReadUnknown) }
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
      if self.backupBridge.handle(call, result: result) { return }
      if call.method == "pickNativeBackupStream" { self.chooseBackup(call, result: result); return }
      if call.method == "saveAppleNativeBackup" { self.saveBackup(call, result: result); return }
      if call.method == "exportOfflineOfficialAudio" { self.exportOfficial(call, result: result); return }
      if call.method == "pickSession" { self.pickPortable(.session, result: result); return }
      if call.method == "pickArtwork" { self.pickPortable(.artwork, result: result); return }
      if call.method == "pickWebBackup" { self.pickSmallDocument(result, screenshot: false); return }
      if call.method == "pickDiagnosticsScreenshot" { self.pickSmallDocument(result, screenshot: true); return }
      if call.method == "saveSession" { self.exportPortable(call, result: result); return }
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
