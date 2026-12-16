import AVFAudio
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerAppDataChannel(messenger: engineBridge.applicationRegistrar.messenger())
  }

  // Keep this channel aligned with the Android/Dart appData contract. Do not
  // read Downloads, Documents, or any previous installation's data here.
  private func registerAppDataChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "org.ocfproject.ocf.preview/files", binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "detectedPlaybackEffects" {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        let spatial = outputs.contains { $0.isSpatialAudioEnabled }
        let mono = UIAccessibility.isMonoAudioEnabled
        if spatial || mono {
          let route = outputs.map { $0.uid }.sorted().joined(separator: "|").hashValue
          result(["route": String(route), "spatial": spatial, "mono": mono])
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
