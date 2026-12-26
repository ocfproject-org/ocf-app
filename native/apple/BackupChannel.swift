// SPDX-License-Identifier: Apache-2.0
import Foundation
#if os(iOS)
import Flutter
#elseif os(macOS)
import FlutterMacOS
#endif

/// Common method-channel stream contract. All FileHandle operations are
/// serialized off the platform UI thread; only an opaque stream ID is returned.
final class AppleBackupChannel {
    private let root: () throws -> URL
    private let serial = DispatchQueue(label: "org.ocfproject.apple.backup.channel", qos: .userInitiated)
    private var stream: AppleBackupProviderStream?
    // Main-thread UI guard. It is true until scope release is acknowledged.
    private(set) var busy = false

    init(root: @escaping () throws -> URL) { self.root = root }

    static func failure(_ error: Error) -> FlutterError {
        let code: String
        let message: String?
        switch error {
        case AppleBackupError.space:
            code = "backup_space"; message = "Not enough free space to prepare this backup. Free up space and try again."
        case AppleBackupError.unavailable:
            code = "backup_space_unavailable"; message = nil
        case AppleBackupError.unverified:
            code = "backup_unverified"; message = "The saved backup could not be verified. Do not use it to migrate."
        default:
            code = "backup_read"; message = nil
        }
        return FlutterError(code: code, message: message, details: nil)
    }

    func open(_ url: URL, selective: Bool, result: @escaping FlutterResult) {
        guard !busy else { result(FlutterError(code: "picker_busy", message: nil, details: nil)); return }
        busy = true
        serial.async {
            do {
                guard self.stream == nil else { throw AppleBackupError.state }
                let opened = try AppleBackupProviderStream(url: url, root: self.root(), selective: selective)
                self.stream = opened
                DispatchQueue.main.async {
                    result(["id": opened.id, "name": opened.name, "maxStagedBytes": opened.budget] as [String: Any])
                }
            } catch {
                DispatchQueue.main.async { self.busy = false; result(Self.failure(error)) }
            }
        }
    }

    @discardableResult
    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) -> Bool {
        let methods = ["readNativeBackupStream", "reopenNativeBackupStream", "closeNativeBackupStream",
                       "nativeBackupRestoreAvailableBytes", "nativeBackupExportBudget"]
        guard methods.contains(call.method) else { return false }
        serial.async {
            do {
                if call.method == "nativeBackupRestoreAvailableBytes" || call.method == "nativeBackupExportBudget" {
                    let available = try AppleBackupIntegrity.available(self.root())
                    let bytes = call.method == "nativeBackupExportBudget" ? try AppleBackupIntegrity.exportBudget(available: available) : available
                    DispatchQueue.main.async { result(bytes) }
                    return
                }
                guard let args = call.arguments as? [String: Any], let id = args["id"] as? String,
                      let opened = self.stream, opened.id == id else { throw AppleBackupError.state }
                switch call.method {
                case "readNativeBackupStream":
                    guard let maximum = args["maximum"] as? Int else { throw AppleBackupError.invalid }
                    let data = try opened.read(maximum)
                    DispatchQueue.main.async { result(FlutterStandardTypedData(bytes: data)) }
                case "reopenNativeBackupStream":
                    try opened.reopen()
                    DispatchQueue.main.async { result(nil) }
                case "closeNativeBackupStream":
                    opened.close()
                    self.stream = nil
                    DispatchQueue.main.async { self.busy = false; result(nil) }
                default: throw AppleBackupError.state
                }
            } catch {
                DispatchQueue.main.async { result(Self.failure(error)) }
            }
        }
        return true
    }
}
