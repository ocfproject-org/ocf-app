// SPDX-License-Identifier: Apache-2.0
// Native Foundation stream and integrity proof with synthetic local files.
// No actual provider UI, Apple credentials, signing, or user-owned backup.
import Foundation

@main
struct BackupTransferGuard {
    static func require(_ condition: @autoclosure () throws -> Bool) throws {
        guard try condition() else { throw CocoaError(.fileReadUnknown) }
    }
    static func rejects(_ action: () throws -> Void) throws {
        var rejected = false
        do { try action() } catch { rejected = true }
        try require(rejected)
    }

    static func main() throws {
        let manager = FileManager.default
        let temp = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: temp, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: temp) }
        let privateRoot = temp.appendingPathComponent("private", isDirectory: true)
        try manager.createDirectory(at: privateRoot, withIntermediateDirectories: false)
        let outside = temp.appendingPathComponent("fixture.ocfbackup")
        let bytes = Data((0..<131073).map { UInt8($0 % 256) })
        try bytes.write(to: outside)
        let stream = try AppleBackupProviderStream(url: outside, root: privateRoot, selective: true)
        defer { stream.close() }
        try require(stream.budget > 0)
        func readAll() throws -> Data {
            var result = Data()
            while true {
                let chunk = try stream.read(65536)
                if chunk.isEmpty { return result }
                result.append(chunk)
            }
        }
        try rejects { _ = try stream.read(65537) }
        try require(try readAll() == bytes)
        try stream.reopen()
        try require(try readAll() == bytes)
        try rejects { try stream.reopen() }
        stream.close()
        try require(try Data(contentsOf: outside) == bytes)
        try require(try manager.contentsOfDirectory(atPath: privateRoot.path).isEmpty)
        // A real sparse >4GiB source proves the stream is not restricted to
        // the session pack limit and never materializes a full private copy.
        let sparse = temp.appendingPathComponent("large-sparse.ocfbackup")
        try require(manager.createFile(atPath: sparse.path, contents: nil))
        let sparseHandle = try FileHandle(forWritingTo: sparse)
        let sparseSize: UInt64 = 4 * 1024 * 1024 * 1024 + 65536
        try sparseHandle.truncate(atOffset: sparseSize)
        try sparseHandle.close()
        let allocation = try sparse.resourceValues(forKeys: [.totalFileAllocatedSizeKey])
        try require(allocation.totalFileAllocatedSize.map { $0 <= 1024*1024 } ?? false)
        let large = try AppleBackupProviderStream(url: sparse, root: privateRoot, selective: true)
        defer { large.close() }
        try require(try large.read(65536).count == 65536)
        large.close()
        try require(try manager.contentsOfDirectory(atPath: privateRoot.path).isEmpty)
        let info = try sparse.resourceValues(forKeys: [.fileSizeKey])
        try require(info.fileSize == Int(sparseSize))
        // Oversized sparse header is rejected before reading. No giant file
        // is copied or hashed; allocated bytes stay a few filesystem blocks.
        let tooBig = temp.appendingPathComponent("oversized.ocfbackup")
        try require(manager.createFile(atPath: tooBig.path, contents: nil))
        let bigHandle = try FileHandle(forWritingTo: tooBig)
        try bigHandle.truncate(atOffset: UInt64(AppleBackupIntegrity.maxBytes + 1))
        try bigHandle.close()
        let bigAllocation = try tooBig.resourceValues(forKeys: [.totalFileAllocatedSizeKey])
        try require(bigAllocation.totalFileAllocatedSize.map { $0 <= 1024*1024 } ?? false)
        try rejects { _ = try AppleBackupProviderStream(url: tooBig, root: privateRoot, selective: true) }
        let link = temp.appendingPathComponent("symlink.ocfbackup")
        try manager.createSymbolicLink(at: link, withDestinationURL: outside)
        try rejects { _ = try AppleBackupProviderStream(url: link, root: privateRoot, selective: false) }
        let reserve = AppleBackupIntegrity.reserve
        try require(try AppleBackupIntegrity.stagingBudget(length: nil,available: reserve + 100,selective: true) == 50)
        try rejects { _ = try AppleBackupIntegrity.stagingBudget(length: 1024,available: reserve,selective: false) }
        try require(try AppleBackupIntegrity.exportBudget(available: 64*1024*1024) > 0)
        try rejects { _ = try AppleBackupIntegrity.exportBudget(available: reserve) }
        try require(try AppleBackupIntegrity.available(privateRoot) >= 0)

        let preparedDir = privateRoot.appendingPathComponent("native-backup/work/ocf-backup-export-fixture/ocf-backup-write-fixture",isDirectory:true)
        try manager.createDirectory(at: preparedDir,withIntermediateDirectories:true)
        let prepared = preparedDir.appendingPathComponent("OCF-backup.ocfbackup")
        try bytes.write(to: prepared)
        let (count, hash) = try AppleBackupIntegrity.fingerprint(prepared)
        let verified = try AppleBackupIntegrity.verifyPrepared(prepared.path,root:privateRoot,bytes:count,sha:hash)
        try require(verified.path == prepared.path)
        try rejects { _ = try AppleBackupIntegrity.verifyPrepared(outside.path,root:privateRoot,bytes:count,sha:hash) }
        try rejects { _ = try AppleBackupIntegrity.verifyPrepared(prepared.path,root:privateRoot,bytes:count,sha:String(repeating:"0",count:64)) }
        try rejects { try AppleBackupIntegrity.requireExternal(prepared,privateRoot:privateRoot) }
        let destination = temp.appendingPathComponent("saved.ocfbackup")
        try AppleBackupIntegrity.requireExternal(destination,privateRoot:privateRoot)
        let name = try AppleBackupIntegrity.saveNew(verified,destination:destination,bytes:count,sha:hash)
        try require(name == "saved.ocfbackup")
        try require(try AppleBackupIntegrity.verifyDestination(destination,bytes:count,sha:hash) == name)
        try rejects { _ = try AppleBackupIntegrity.saveNew(verified,destination:destination,bytes:count,sha:hash) }
        try rejects { _ = try AppleBackupIntegrity.verifyDestination(destination,bytes:count,sha:String(repeating:"0",count:64)) }
        try require(try Data(contentsOf: destination) == bytes)
        try require(try Data(contentsOf: outside) == bytes)
        print("APPLE_BACKUP_NATIVE_GUARD_PASS bounded-reopen-sparse-4GiB-overlimit-space-digest-no-overwrite")
    }
}
