// SPDX-License-Identifier: Apache-2.0
// Shared native Apple private-file transfer boundary. Never stores provider URLs.
import Foundation
import CryptoKit

enum ApplePortableKind: String {
    case session, artwork
    var extensions: [String] {
        switch self {
        case .session: return ["zip", "json"]
        case .artwork: return ["png", "jpg", "jpeg"]
        }
    }
    func limit(_ ext: String) -> Int64 {
        switch self {
        case .artwork: return 8 * 1024 * 1024
        case .session: return ext == "json" ? 131072 : 2 * 1024 * 1024 * 1024
        }
    }
}

enum ApplePortableTransfer {
    // At most a 24-hour 48 kHz 16-bit stereo timeline plus container overhead.
    private static let maximumExport: Int64 = 32 * 1024 * 1024 * 1024

    /// Coordinates the user-selected external document, copying it to a fresh
    /// bounded regular file in the actual Bundle-derived app-private root.
    /// Security scope ends here; the Dart caller never retains an external URL.
    static func stage(_ url: URL, root: URL, kind: ApplePortableKind) throws -> [String: String] {
        let invalid = CocoaError(.fileReadUnknown)
        let ext = url.pathExtension.lowercased()
        guard url.isFileURL, kind.extensions.contains(ext) else { throw invalid }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let manager = FileManager.default
        let intake = root.appendingPathComponent("apple-transfer-intake", isDirectory: true)
        if !manager.fileExists(atPath: intake.path) { try manager.createDirectory(at: intake, withIntermediateDirectories: false) }
        let values = try intake.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values.isDirectory == true && values.isSymbolicLink == false else { throw invalid }
        let target = intake.appendingPathComponent("ocf-\(UUID().uuidString).\(ext)")
        var completed = false
        defer { if !completed { try? manager.removeItem(at: target) } }
        var coordinationError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readable in
            do {
                let meta = try readable.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                guard meta.isRegularFile == true && meta.isSymbolicLink == false,
                      let size = meta.fileSize, size > 0, Int64(size) <= kind.limit(ext),
                      manager.createFile(atPath: target.path, contents: nil) else { throw invalid }
                let input = try FileHandle(forReadingFrom: readable)
                defer { try? input.close() }
                let output = try FileHandle(forWritingTo: target)
                defer { try? output.close() }
                var copied: Int64 = 0
                while let bytes = try input.read(upToCount: 128 * 1024), !bytes.isEmpty {
                    copied += Int64(bytes.count)
                    guard copied <= kind.limit(ext) else { throw invalid }
                    try output.write(contentsOf: bytes)
                }
                guard copied == Int64(size) else { throw invalid }
                try output.synchronize()
                completed = true
            } catch { copyError = error }
        }
        if let error = coordinationError { completed = false; throw error }
        if let error = copyError { completed = false; throw error }
        guard completed else { throw invalid }
        return ["path": target.path, "name": url.lastPathComponent]
    }

    /// Small private review documents stay bounded in memory. In particular
    /// diagnostics screenshots never create a persistent or temporary copy.
    static func readSelectedBytes(_ url: URL, extensions: [String], limit: Int) throws -> Data {
        let invalid = CocoaError(.fileReadUnknown)
        guard url.isFileURL, extensions.contains(url.pathExtension.lowercased()),
              (1...8*1024*1024).contains(limit) else { throw invalid }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var coordinateError: NSError?
        var readError: Error?
        var result: Data?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinateError) { readable in
            do {
                let meta = try readable.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
                guard meta.isRegularFile == true && meta.isSymbolicLink == false,
                      let length = meta.fileSize, (1...limit).contains(length) else { throw invalid }
                let handle = try FileHandle(forReadingFrom: readable)
                defer { try? handle.close() }
                var bytes = Data()
                while let chunk = try handle.read(upToCount: min(65536, limit + 1 - bytes.count)), !chunk.isEmpty {
                    bytes.append(chunk)
                    guard bytes.count <= limit else { throw invalid }
                }
                guard bytes.count == length else { throw invalid }
                result = bytes
            } catch { readError = error }
        }
        if let error = coordinateError { throw error }
        if let error = readError { throw error }
        guard let result else { throw invalid }
        return result
    }

    /// The only exports accepted are generated by existing app-owned pack
    /// export functions in a fresh stage directory directly under pack-exports.
    static func validatedExport(_ path: String, root: URL) throws -> URL {
        let invalid = CocoaError(.fileReadUnknown)
        guard path.hasPrefix("/"), !path.split(separator: "/").contains(".."),
              !path.split(separator: "/").contains(".") else { throw invalid }
        let file = URL(fileURLWithPath: path)
        let ext = file.pathExtension.lowercased()
        guard ["json", "zip", "flac", "wav"].contains(ext) else { throw invalid }
        let manager = FileManager.default
        let parent = root.appendingPathComponent("pack-exports", isDirectory: true)
        let stage = file.deletingLastPathComponent()
        let parentValues = try parent.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        let stageValues = try stage.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard parentValues.isDirectory == true && parentValues.isSymbolicLink == false,
              stageValues.isDirectory == true && stageValues.isSymbolicLink == false,
              stage.deletingLastPathComponent().resolvingSymlinksInPath().path == parent.resolvingSymlinksInPath().path,
              ["session-", "audio-", "excerpt-"].contains(where: { stage.lastPathComponent.hasPrefix($0) }),
              manager.fileExists(atPath: file.path) else { throw invalid }
        let meta = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard meta.isRegularFile == true && meta.isSymbolicLink == false,
              let size = meta.fileSize, size > 0, Int64(size) <= maximumExport else { throw invalid }
        return file
    }

    private static func fingerprint(_ file: URL) throws -> (Int64, Data) {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var count: Int64 = 0
        var hash = SHA256()
        while let chunk = try handle.read(upToCount: 128 * 1024), !chunk.isEmpty {
            count += Int64(chunk.count)
            guard count <= maximumExport else { throw CocoaError(.fileReadUnknown) }
            hash.update(data: chunk)
        }
        guard count > 0 else { throw CocoaError(.fileReadUnknown) }
        return (count, Data(hash.finalize()))
    }

    /// macOS Save-panel destination only. Copy through Foundation's private
    /// same-volume item replacement directory. Verify SHA/size before and
    /// after publishing; never truncate an existing file in place.
    static func save(_ source: URL, to destination: URL, replace: Bool) throws {
        let invalid = CocoaError(.fileWriteUnknown)
        guard destination.isFileURL, destination.pathExtension.lowercased() == source.pathExtension.lowercased() else { throw invalid }
        let scoped = destination.startAccessingSecurityScopedResource()
        defer { if scoped { destination.stopAccessingSecurityScopedResource() } }
        let expected = try fingerprint(source)
        var coordinationError: NSError?
        var writeError: Error?
        var completed = false
        NSFileCoordinator().coordinate(writingItemAt: destination, options: [.forReplacing], error: &coordinationError) { selected in
            do {
                let manager = FileManager.default
                guard (try? manager.destinationOfSymbolicLink(atPath: selected.path)) == nil else { throw invalid }
                let exists = manager.fileExists(atPath: selected.path)
                if exists {
                    let info = try selected.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                    guard replace && info.isRegularFile == true && info.isSymbolicLink == false else { throw invalid }
                }
                let temp = try manager.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                           appropriateFor: selected, create: true)
                defer { try? manager.removeItem(at: temp) }
                let stage = temp.appendingPathComponent(UUID().uuidString)
                try manager.copyItem(at: source, to: stage)
                guard try fingerprint(stage) == expected else { throw invalid }
                if exists {
                    _ = try manager.replaceItemAt(selected, withItemAt: stage)
                } else {
                    try manager.moveItem(at: stage, to: selected)
                }
                guard try fingerprint(selected) == expected else { throw invalid }
                completed = true
            } catch { writeError = error }
        }
        if let error = coordinationError { throw error }
        if let error = writeError { throw error }
        guard completed else { throw invalid }
    }
}
