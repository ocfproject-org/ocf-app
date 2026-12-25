import Cocoa
import FlutterMacOS

// Replaced only by the verified payload builder in a disposable source archive.
// Ordinary builds have no locale capability. This is a native build binding,
// not an assertion of a publisher signature.
private let regularLocaleBuild: (revision: String, version: String, build: String, digest: String)? = nil
private let regularProductionLocaleBuild: (revision: String, version: String, build: String, digest: String)? = nil

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerAppDataChannel(messenger: flutterViewController.engine.binaryMessenger)
    registerRegularLocaleChannel(messenger: flutterViewController.engine.binaryMessenger)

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
            (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) == "0.1.0",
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
