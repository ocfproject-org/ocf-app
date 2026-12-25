// SPDX-License-Identifier: Apache-2.0
import Foundation
import CryptoKit

enum AppleBackupError: Error {
    case invalid, state, space, unavailable, unverified
}

/// The native helper does not interpret backup payloads. The existing Dart
/// archive parser performs schema/path/hash verification and transactional apply.
enum AppleBackupIntegrity {
    static let maxBytes: Int64 = 32 * 1024 * 1024 * 1024 + 2 * 1024 * 1024 + 12
    static let reserve: Int64 = 8 * 1024 * 1024
    static let minimum: Int64 = 13

    static func validName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && name.utf16.count <= 255 && name.lowercased().hasSuffix(".ocfbackup") &&
        name.rangeOfCharacter(from: CharacterSet(charactersIn: "/\\").union(.controlCharacters)) == nil
    }

    /// Conservative real volume free capacity, not estimated/purgeable storage.
    static func available(_ root: URL) throws -> Int64 {
        guard let value = try? root.resourceValues(forKeys: [.volumeAvailableCapacityKey]),
              let bytes = value.volumeAvailableCapacity, bytes >= 0 else { throw AppleBackupError.unavailable }
        return Int64(bytes)
    }

    static func stagingBudget(length: Int64?, available: Int64, selective: Bool) throws -> Int64 {
        guard available > reserve else { throw AppleBackupError.space }
        if let length {
            guard (minimum...maxBytes).contains(length) else { throw AppleBackupError.invalid }
            if !selective && available < length { throw AppleBackupError.space }
        }
        let staging = available - reserve
        let result = min(maxBytes, selective ? staging / 2 : staging)
        guard result > 0 else { throw AppleBackupError.space }
        return result
    }

    static func exportBudget(available: Int64) throws -> Int64 {
        // Snapshot + the verified archive exist at the same time. Allow index
        // overhead and transaction room rather than overcommitting the volume.
        let overhead = reserve + 2 * 1024 * 1024 + 12
        guard available > overhead + 2 else { throw AppleBackupError.space }
        return min(32 * 1024 * 1024 * 1024, (available - overhead) / 2)
    }

    static func regular(_ url: URL) throws -> URLResourceValues {
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey])
        guard values.isRegularFile == true && values.isSymbolicLink == false else { throw AppleBackupError.invalid }
        if let size = values.fileSize {
            guard (minimum...maxBytes).contains(Int64(size)) else { throw AppleBackupError.invalid }
        }
        return values
    }

    static func fingerprint(_ file: URL) throws -> (Int64, String) {
        let meta = try regular(file)
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var count: Int64 = 0
        var hash = SHA256()
        while let data = try handle.read(upToCount: 65536), !data.isEmpty {
            count += Int64(data.count)
            guard count <= maxBytes else { throw AppleBackupError.invalid }
            hash.update(data: data)
        }
        guard count >= minimum, meta.fileSize.map({ Int64($0) == count }) ?? true else { throw AppleBackupError.invalid }
        return (count, hash.finalize().map { String(format: "%02x", $0) }.joined())
    }

    static func verifyPrepared(_ path: String, root: URL, bytes: Int64, sha: String) throws -> URL {
        guard path.hasPrefix("/"), !path.split(separator: "/").contains(".."),
              !path.split(separator: "/").contains("."),
              (minimum...maxBytes).contains(bytes),
              sha.range(of: #"^[a-f0-9]{64}$"#, options: .regularExpression) != nil else { throw AppleBackupError.invalid }
        let file = URL(fileURLWithPath: path)
        let writer = file.deletingLastPathComponent()
        let workspace = writer.deletingLastPathComponent()
        let backupWork = root.appendingPathComponent("native-backup/work", isDirectory: true)
        guard file.lastPathComponent == "OCF-backup.ocfbackup",
              writer.lastPathComponent.hasPrefix("ocf-backup-write-"),
              workspace.lastPathComponent.hasPrefix("ocf-backup-export-"),
              workspace.deletingLastPathComponent().resolvingSymlinksInPath().path == backupWork.resolvingSymlinksInPath().path else { throw AppleBackupError.invalid }
        for directory in [root.appendingPathComponent("native-backup"), backupWork, workspace, writer] {
            let info = try directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            guard info.isDirectory == true && info.isSymbolicLink == false else { throw AppleBackupError.invalid }
        }
        guard try fingerprint(file) == (bytes, sha) else { throw AppleBackupError.unverified }
        return file
    }

    static func requireExternal(_ url: URL, privateRoot: URL) throws {
        let selected = url.resolvingSymlinksInPath().standardizedFileURL.path
        let local = privateRoot.resolvingSymlinksInPath().standardizedFileURL.path
        guard selected != local, !selected.hasPrefix(local + "/") else { throw AppleBackupError.unverified }
    }

    /// Provider read-back is mandatory; a returned picker URL alone is not a
    /// verified backup. No user-selected destination is removed on failure.
    static func verifyDestination(_ url: URL, bytes: Int64, sha: String) throws -> String {
        guard url.isFileURL, validName(url.lastPathComponent) else { throw AppleBackupError.unverified }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var coordinateError: NSError?
        var result: (Int64, String)?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinateError) { readable in
            result = try? fingerprint(readable)
        }
        if coordinateError != nil { throw AppleBackupError.unverified }
        guard let result, result == (bytes, sha) else { throw AppleBackupError.unverified }
        return url.lastPathComponent
    }

    /// Mac Save panel: no overwrite and no direct truncation. A verified copy
    /// lives in Foundation's same-volume replacement directory until publish.
    static func saveNew(_ source: URL, destination: URL, bytes: Int64, sha: String) throws -> String {
        let manager = FileManager.default
        guard destination.isFileURL, validName(destination.lastPathComponent),
              try fingerprint(source) == (bytes, sha) else { throw AppleBackupError.unverified }
        let scoped = destination.startAccessingSecurityScopedResource()
        defer { if scoped { destination.stopAccessingSecurityScopedResource() } }
        guard try available(destination.deletingLastPathComponent()) >= bytes else { throw AppleBackupError.space }
        var coordinationError: NSError?
        var saveError: Error?
        var done = false
        NSFileCoordinator().coordinate(writingItemAt: destination, options: [.forReplacing], error: &coordinationError) { selected in
            do {
                guard !manager.fileExists(atPath: selected.path),
                      (try? manager.destinationOfSymbolicLink(atPath: selected.path)) == nil else { throw AppleBackupError.state }
                let work = try manager.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                           appropriateFor: selected, create: true)
                defer { try? manager.removeItem(at: work) }
                let partial = work.appendingPathComponent("backup.ocfbackup")
                try manager.copyItem(at: source, to: partial)
                guard try fingerprint(partial) == (bytes, sha) else { throw AppleBackupError.unverified }
                // moveItem never overwrites. Keep an existing user document
                // intact even if it appeared after the Save panel.
                try manager.moveItem(at: partial, to: selected)
                guard try fingerprint(selected) == (bytes, sha) else { throw AppleBackupError.unverified }
                done = true
            } catch { saveError = error }
        }
        if let error = coordinationError { throw error }
        if let error = saveError { throw error }
        guard done else { throw AppleBackupError.unverified }
        return destination.lastPathComponent
    }
}

/// Holds a temporary document security scope and one NSFileCoordinator read
/// accessor on a dedicated worker for the entire read/reopen/close operation.
/// No file is copied, no provider bookmark is stored, and Flutter receives only
/// an opaque handle. The UI dispatches these blocking calls off the main thread.
final class AppleBackupProviderStream {
    enum Command {
        case read(Int), reopen, close
    }
    private final class Request {
        let command: Command
        let done = DispatchSemaphore(value: 0)
        var result: Result<Data, Error>?
        init(_ command: Command) { self.command = command }
        func reply(_ response: Result<Data, Error>) {
            result = response
            done.signal()
        }
    }

    let id = UUID().uuidString.lowercased()
    let name: String
    private(set) var budget: Int64 = 0

    private let condition = NSCondition()
    private let ready = DispatchSemaphore(value: 0)
    private var setupError: Error?
    private var pending: Request?
    private var finished = false

    init(url: URL, root: URL, selective: Bool) throws {
        name = url.lastPathComponent
        guard url.isFileURL, AppleBackupIntegrity.validName(name) else { throw AppleBackupError.invalid }
        DispatchQueue(label: "org.ocfproject.apple.backup.coordinator", qos: .userInitiated).async {
            self.run(url: url, root: root, selective: selective)
        }
        ready.wait()
        if let error = setupError { throw error }
        guard budget > 0 else { throw AppleBackupError.unavailable }
    }

    func read(_ maximum: Int) throws -> Data {
        guard (1...65536).contains(maximum) else { throw AppleBackupError.invalid }
        return try perform(.read(maximum))
    }
    func reopen() throws { _ = try perform(.reopen) }
    func close() { _ = try? perform(.close) }

    private func perform(_ command: Command) throws -> Data {
        let request = Request(command)
        condition.lock()
        guard !finished, pending == nil else { condition.unlock(); throw AppleBackupError.state }
        pending = request
        condition.signal()
        condition.unlock()
        request.done.wait()
        guard let result = request.result else { throw AppleBackupError.state }
        return try result.get()
    }

    private func nextRequest() -> Request {
        condition.lock()
        while pending == nil { condition.wait() }
        let next = pending!
        pending = nil
        condition.unlock()
        return next
    }

    private func run(url: URL, root: URL, selective: Bool) {
        let scoped = url.startAccessingSecurityScopedResource()
        var initialized = false
        var closing: Request?
        var coordinatorError: NSError?
        defer {
            if scoped { url.stopAccessingSecurityScopedResource() }
            condition.lock()
            finished = true
            let abandoned = pending
            pending = nil
            condition.unlock()
            abandoned?.reply(.failure(AppleBackupError.state))
            closing?.reply(.success(Data()))
            if !initialized {
                if setupError == nil {
                    if let coordinatorError { setupError = coordinatorError }
                    else { setupError = AppleBackupError.unavailable }
                }
                ready.signal()
            }
        }
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinatorError) { readable in
            do {
                let meta = try AppleBackupIntegrity.regular(readable)
                budget = try AppleBackupIntegrity.stagingBudget(length: meta.fileSize.map { Int64($0) },
                                                                available: AppleBackupIntegrity.available(root),
                                                                selective: selective)
                var handle = try FileHandle(forReadingFrom: readable)
                defer { try? handle.close() }
                initialized = true
                ready.signal()
                var count: Int64 = 0
                var atEnd = false
                var reopened = false
                var failed = false
                while true {
                    let request = nextRequest()
                    do {
                        switch request.command {
                        case .close:
                            // Close before acknowledging. Scope ends in outer
                            // defer immediately after coordinator releases.
                            try? handle.close()
                            closing = request
                            return
                        case .read(let maximum):
                            guard !failed else { throw AppleBackupError.state }
                            if atEnd { request.reply(.success(Data())); continue }
                            let data = try handle.read(upToCount: maximum) ?? Data()
                            if data.isEmpty {
                                guard count >= AppleBackupIntegrity.minimum,
                                      meta.fileSize.map({ Int64($0) == count }) ?? true else { throw AppleBackupError.invalid }
                                atEnd = true
                            } else {
                                count += Int64(data.count)
                                guard count <= AppleBackupIntegrity.maxBytes else { throw AppleBackupError.invalid }
                            }
                            request.reply(.success(data))
                        case .reopen:
                            guard !failed, atEnd, !reopened, selective else { throw AppleBackupError.state }
                            let current = try AppleBackupIntegrity.regular(readable)
                            guard current.fileSize == meta.fileSize &&
                                  current.contentModificationDate == meta.contentModificationDate else { throw AppleBackupError.invalid }
                            try handle.close()
                            handle = try FileHandle(forReadingFrom: readable)
                            reopened = true
                            atEnd = false
                            count = 0
                            request.reply(.success(Data()))
                        }
                    } catch {
                        failed = true
                        request.reply(.failure(error))
                    }
                }
            } catch { setupError = error }
        }
    }
}
