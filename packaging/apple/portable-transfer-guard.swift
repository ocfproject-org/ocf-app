// SPDX-License-Identifier: Apache-2.0
// Mac Foundation/CryptoKit unit proof with a synthetic fixture directory only.
// This does not assert App Sandbox scope or system picker behavior.
import Foundation

@main
struct PortableTransferGuard {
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
        let outside = temp.appendingPathComponent("fixture.json")
        let bytes = Data("{\"fixture\":true}".utf8)
        try bytes.write(to: outside)
        let selected = try ApplePortableTransfer.stage(outside, root: privateRoot, kind: .session)
        let stage = URL(fileURLWithPath: selected["path"]!)
        try require(selected["name"] == "fixture.json")
        try require(try Data(contentsOf: stage) == bytes)
        try require(try Data(contentsOf: outside) == bytes)
        try require(try ApplePortableTransfer.readSelectedBytes(outside,extensions:["json"],limit:1024) == bytes)
        try rejects { _ = try ApplePortableTransfer.readSelectedBytes(outside,extensions:["png"],limit:1024) }
        try rejects { _ = try ApplePortableTransfer.readSelectedBytes(outside,extensions:["json"],limit:1) }
        let link = temp.appendingPathComponent("link.json")
        try manager.createSymbolicLink(at: link, withDestinationURL: outside)
        try rejects { _ = try ApplePortableTransfer.stage(link, root: privateRoot, kind: .session) }
        let oversized = temp.appendingPathComponent("oversized.json")
        try Data(repeating: 1, count: 131073).write(to: oversized)
        try rejects { _ = try ApplePortableTransfer.stage(oversized, root: privateRoot, kind: .session) }
        try rejects { _ = try ApplePortableTransfer.stage(outside, root: privateRoot, kind: .artwork) }
        let exports = privateRoot.appendingPathComponent("pack-exports", isDirectory: true)
        let folder = exports.appendingPathComponent("session-fixture", isDirectory: true)
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let generated = folder.appendingPathComponent("recipe.json")
        try bytes.write(to: generated)
        let validated = try ApplePortableTransfer.validatedExport(generated.path, root: privateRoot)
        try require(validated.path == generated.path)
        try rejects { _ = try ApplePortableTransfer.validatedExport(outside.path, root: privateRoot) }
        let exportedLink = folder.appendingPathComponent("linked.json")
        try manager.createSymbolicLink(at: exportedLink, withDestinationURL: outside)
        try rejects { _ = try ApplePortableTransfer.validatedExport(exportedLink.path, root: privateRoot) }
        let destination = temp.appendingPathComponent("saved.json")
        try ApplePortableTransfer.save(validated, to: destination, replace: false)
        try require(try Data(contentsOf: destination) == bytes)
        let next = Data("{\"fixture\":false}".utf8)
        try next.write(to: generated)
        try rejects { try ApplePortableTransfer.save(validated, to: destination, replace: false) }
        try require(try Data(contentsOf: destination) == bytes)
        try ApplePortableTransfer.save(validated, to: destination, replace: true)
        try require(try Data(contentsOf: destination) == next)
        try require(try Data(contentsOf: generated) == next)
        try rejects { try ApplePortableTransfer.save(validated, to: link, replace: true) }
        try require(try Data(contentsOf: outside) == bytes)
        print("PORTABLE_TRANSFER_FOUNDATION_GUARD_PASS")
    }
}
