// SPDX-License-Identifier: Apache-2.0
import Foundation
import ImageIO
import UniformTypeIdentifiers
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

/// Fixed native operations for the visual box and Paths map. No caller-supplied
/// paths; system pickers return one selection and never a retained bookmark.
enum GuidedVisualDocumentData {
    private static func mime(_ data: Data) -> String? {
        let b = [UInt8](data.prefix(12)); guard b.count == 12 else { return nil }
        if Array(b.prefix(8)) == [137,80,78,71,13,10,26,10] { return "image/png" }
        if Array(b.prefix(3)) == [255,216,255] { return "image/jpeg" }
        if Array(b.prefix(4)) == [82,73,70,70] && Array(b[8..<12]) == [87,69,66,80] { return "image/webp" }
        return nil
    }
    private static func raster(_ data: Data) -> (CGImageSource, Int, Int)? {
        guard mime(data) != nil, let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) == 1,
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int, let height = props[kCGImagePropertyPixelHeight] as? Int,
              (1...16384).contains(width), (1...16384).contains(height), Int64(width)*Int64(height) <= 64*1024*1024 else { return nil }
        return (source, width, height)
    }
    static func picture(_ value: Any?, _ maximum: Int) -> Bool {
        if value == nil || value is NSNull || (value as? String) == "" { return true }
        guard let s = value as? String, s.utf8.count <= 5_000_000,
              let comma = s.firstIndex(of: ",") else { return false }
        let prefix = String(s[..<comma]); guard ["data:image/webp;base64", "data:image/png;base64"].contains(prefix),
              let data = Data(base64Encoded: String(s[s.index(after: comma)...])), data.count <= 3*1024*1024,
              let kind = mime(data), prefix == "data:\(kind);base64", let (_, w, h) = raster(data) else { return false }
        return w <= maximum && h <= maximum
    }
    static func design(_ raw: Any?) -> String? { GuidedVisualContract.design(raw, picture: picture) }
    static func reencode(_ data: Data, maximum: Int) -> String? {
        guard let (source, w, h) = raster(data), (1...1024).contains(maximum),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: min(maximum, max(w, h)),
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { return nil }
        let encoded = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(encoded as CFMutableData, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination), encoded.length <= 3*1024*1024 else { return nil }
        return "data:image/png;base64," + (encoded as Data).base64EncodedString()
    }
    static func read(_ url: URL, limit: Int) throws -> Data {
        guard url.isFileURL else { throw CocoaError(.fileReadInvalidFileName) }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var result: Result<Data, Error>?
        var error: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &error) { readable in
            result = Result {
                let values = try readable.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard values.isRegularFile == true, values.isSymbolicLink == false else { throw CocoaError(.fileReadUnknown) }
                let handle = try FileHandle(forReadingFrom: readable); defer { try? handle.close() }
                var data = Data()
                while let part = try handle.read(upToCount: min(32768, limit + 1 - data.count)), !part.isEmpty {
                    data.append(part); guard data.count <= limit else { throw CocoaError(.fileReadTooLarge) }
                }
                guard !data.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
                return data
            }
        }
        if let error = error { throw error }
        guard let result = result else { throw CocoaError(.fileReadUnknown) }
        return try result.get()
    }
    static func writeSelected(_ data: Data, to url: URL) throws {
        guard url.isFileURL, url.pathExtension.lowercased() == "json" else { throw CocoaError(.fileWriteInvalidFileName) }
        // Reuse the existing app-owned same-volume replacement and before/after
        // fingerprint checks. A system Save panel already confirms replacement;
        // never truncate the user's destination in place.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ocf-guided-save-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("OCF-Guided.json")
        try data.write(to: source, options: .atomic)
        try ApplePortableTransfer.save(source, to: url, replace: true)
    }
}

final class GuidedVisualDocuments: NSObject {
    #if os(iOS)
    private let presenter: () -> UIViewController?
    private weak var picker: UIDocumentPickerViewController?
    private var temporary: URL?
    init(presenter: @escaping () -> UIViewController?) { self.presenter = presenter }
    #else
    private weak var window: NSWindow?
    private var panel: NSSavePanel?
    init(window: NSWindow) { self.window = window }
    #endif
    private let worker = DispatchQueue(label: "org.ocfproject.ocf.guided-documents", qos: .userInitiated)
    private var completion: ((String?) -> Void)?
    private var mode: String?
    private var token = UUID()
    private var exportData: Data?
    var busy: Bool { completion != nil }
    private func finish(_ value: String?) {
        let cb = completion; completion = nil; mode = nil; exportData = nil; token = UUID()
        #if os(iOS)
        if let temporary = temporary { try? FileManager.default.removeItem(at: temporary) }; temporary = nil; picker = nil
        #else
        panel = nil
        #endif
        cb?(value)
    }
    private func handle(_ url: URL) {
        guard let mode = mode else { finish(nil); return }
        let current = token, data = exportData
        worker.async { [weak self] in
            let value: String? = try? {
                if let data = data { try GuidedVisualDocumentData.writeSelected(data, to: url); return "ok" }
                let image = mode == "texture" || mode == "picture"
                let limit = image ? GuidedVisualContract.inputImageLimit : mode == "paths" ? GuidedVisualContract.mapLimit : GuidedVisualContract.designLimit
                let data = try GuidedVisualDocumentData.read(url, limit: limit)
                if image { return GuidedVisualDocumentData.reencode(data, maximum: mode == "texture" ? 1024 : 320) }
                guard let raw = String(data: data, encoding: .utf8) else { return nil }
                return mode == "paths" ? GuidedVisualContract.pathsDocument(raw) : GuidedVisualDocumentData.design(raw)
            }()
            DispatchQueue.main.async { if let self = self, self.token == current { self.finish(value) } }
        }
    }
    func choose(_ mode: String, completion: @escaping (String?) -> Void) -> Bool {
        guard !busy, ["texture", "picture", "design", "paths"].contains(mode) else { return false }
        let image = mode == "texture" || mode == "picture"
        let types = image ? [UTType.png, UTType.jpeg] + [UTType(filenameExtension: "webp")].compactMap{$0} : [.json]
        self.completion = completion; self.mode = mode
        #if os(iOS)
        guard let controller = presenter(), controller.presentedViewController == nil, !controller.isBeingDismissed,
              !(controller is UIDocumentPickerViewController) else { finish(nil); return true }
        let p = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: false)
        p.allowsMultipleSelection = false; p.delegate = self; picker = p; controller.present(p, animated: true)
        #else
        guard let window = window, window.attachedSheet == nil else { finish(nil); return true }
        let p = NSOpenPanel(); p.allowedContentTypes = types; p.canChooseDirectories = false; p.canChooseFiles = true; p.allowsMultipleSelection = false; p.resolvesAliases = false; panel = p
        p.beginSheetModal(for: window) { [weak self] response in
            guard let self = self, response == .OK, let url = p.url else { self?.finish(nil); return }
            self.handle(url)
        }
        #endif
        return true
    }
    func export(_ mode: String, raw: String, completion: @escaping (String?) -> Void) -> Bool {
        guard !busy, let valid = mode == "paths" ? GuidedVisualContract.pathsDocument(raw) : mode == "design" ? GuidedVisualDocumentData.design(raw) : nil else { return false }
        let data = Data(valid.utf8); self.completion = completion; self.mode = mode
        let name = mode == "paths" ? "OCF-Paths-map.json" : "My-Conversion-Box.json"
        #if os(iOS)
        guard let controller = presenter(), controller.presentedViewController == nil, !controller.isBeingDismissed,
              !(controller is UIDocumentPickerViewController) else { finish(nil); return true }
        do {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ocf-guided-export-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700]); temporary = folder
            let url = folder.appendingPathComponent(name); try data.write(to: url, options: .atomic)
            let p = UIDocumentPickerViewController(forExporting: [url], asCopy: true); p.delegate = self; exportData = data; picker = p
            controller.present(p, animated: true)
        } catch { finish(nil) }
        #else
        guard let window = window, window.attachedSheet == nil else { finish(nil); return true }
        exportData = data; let p = NSSavePanel(); p.allowedContentTypes = [.json]; p.nameFieldStringValue = name; p.canCreateDirectories = true; panel = p
        p.beginSheetModal(for: window) { [weak self] response in
            guard let self = self, response == .OK, let url = p.url else { self?.finish(nil); return }
            self.handle(url)
        }
        #endif
        return true
    }
    func cancel() {
        #if os(iOS)
        picker?.dismiss(animated: false)
        #else
        if let panel = panel, let window = window, window.attachedSheet === panel { window.endSheet(panel, returnCode: .cancel) }
        #endif
        finish(nil)
    }
}
#if os(iOS)
extension GuidedVisualDocuments: UIDocumentPickerDelegate {
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { if controller === picker { finish(nil) } }
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard controller === picker, urls.count == 1, let url = urls.first else { finish(nil); return }
        if exportData != nil { finish("ok") } else { handle(url) }
    }
}
#endif
