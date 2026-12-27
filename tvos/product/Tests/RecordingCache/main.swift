// SPDX-License-Identifier: Apache-2.0
import Foundation

private func check(_ value: Bool, _ message: String) throws {
    if !value { throw NSError(domain: "TV recording cache proof: " + message, code: 1) }
}

private struct Fixture: Sendable {
    let offer: TVRecordingOffer
    let manifest: Data
    let bytes: Data
    init() throws {
        // Non-musical synthetic bytes for cache integrity; the separate
        // Simulator proof uses generated PCM silence for actual audio.
        bytes = Data(repeating: 0x5a, count: 240_000)
        let sha = tvRecordingSHA(bytes), id = "asset-" + sha
        let commit = String(repeating: "0", count: 40), edition = "fixture-v1"
        let title = "Synthetic cache test recording", voice = "Synthetic silence", filename = "fixture.wav"
        let row: [String: Any] = ["asset_id": id, "sha256": sha, "size_bytes": bytes.count, "format": "wav",
            "remote_filename": filename, "session": ["function_id": NSNull(), "title": title, "locale": "en-US",
                "edition": edition, "voice_name": voice, "kind": "fixture"]]
        manifest = try JSONSerialization.data(withJSONObject: ["schema_version":1,
            "repository":"ocf-synthetic-local-fixture","tag":edition,"source_commit":commit,
            "edition":edition,"assets":[row]], options:[.sortedKeys])
        offer = TVRecordingOffer(id:id,kind:"fixture",functionID:nil,title:title,locale:"en-US",voice:voice,
            tag:edition,edition:edition,sourceCommit:commit,manifestSHA256:tvRecordingSHA(manifest),
            sha256:sha,bytes:Int64(bytes.count),duration:20,filename:filename,format:"wav")
    }
}

private actor FixtureTransport: TVRecordingTransport {
    let fixture: Fixture
    var offsets: [Int64] = []
    var manifestCalls = 0
    var interruptFirst = true
    init(_ fixture: Fixture) { self.fixture = fixture }
    func manifest(_ offer: TVRecordingOffer) async throws -> Data {
        manifestCalls += 1
        return fixture.manifest
    }
    func download(_ offer: TVRecordingOffer, to partial: URL, offset: Int64,
                  progress: @escaping @Sendable (Int64) -> Void) async throws {
        offsets.append(offset)
        let fm = FileManager.default
        if offset == 0 { _ = fm.createFile(atPath: partial.path, contents: nil) }
        let handle = try FileHandle(forWritingTo: partial)
        defer { try? handle.close() }
        try handle.seek(toOffset: UInt64(offset))
        if interruptFirst {
            interruptFirst = false
            try handle.write(contentsOf: fixture.bytes.prefix(80_000))
            progress(80_000)
            throw CancellationError()
        }
        try handle.write(contentsOf: fixture.bytes.suffix(from: Int(offset)))
        progress(fixture.offer.bytes)
    }
    func calls() -> ([Int64], Int) { (offsets, manifestCalls) }
}

private struct DenyNetwork: TVRecordingTransport {
    func manifest(_ offer: TVRecordingOffer) async throws -> Data { throw TVRecordingError.response }
    func download(_ offer: TVRecordingOffer, to partial: URL, offset: Int64,
                  progress: @escaping @Sendable (Int64) -> Void) async throws { throw TVRecordingError.response }
}

@main
struct CacheProof {
    static func main() async throws {
        let catalog = try TVRecordingCatalog.load(file: URL(fileURLWithPath: CommandLine.arguments[1]))
        try check(catalog.count == 60 && catalog.allSatisfy { $0.format == "mp3" }, "pinned metadata")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ocf-tv-cache-proof-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let fixture = try Fixture(), transport = FixtureTransport(fixture)
        let cache = TVRecordingCache(root: root, transport: transport, allowFixture: true)
        do { _ = try await cache.fetch(fixture.offer) { _ in }; throw TVRecordingError.identity }
        catch is CancellationError {}
        var state = try await cache.scan([fixture.offer])
        try check(state.saved.isEmpty && state.partial[fixture.offer.id] == 80_000, "cancel retained only partial")
        do { _ = try await cache.verified(fixture.offer); throw TVRecordingError.identity }
        catch TVRecordingError.checksum {}
        let verified = try await cache.fetch(fixture.offer) { _ in }
        try check(try Data(contentsOf: verified.url) == fixture.bytes, "exact promoted bytes")
        let calls = await transport.calls()
        try check(calls.0 == [0,80_000] && calls.1 == 1, "resumed retained prefix and manifest")
        let cold = TVRecordingCache(root: root, transport: DenyNetwork(), allowFixture: true)
        state = try await cold.scan([fixture.offer])
        try check(state.saved == [fixture.offer.id] && state.partial.isEmpty, "cold offline scan")
        _ = try await cold.verified(fixture.offer)
        try await cold.remove(fixture.offer)
        state = try await cold.scan([fixture.offer])
        try check(state.saved.isEmpty && state.partial.isEmpty, "remove")
        let original = root.appendingPathComponent("owned-sentinel")
        try Data("sentinel".utf8).write(to: original)
        let alias = root.appendingPathComponent(fixture.offer.id + ".wav")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: original)
        do { try await cold.remove(fixture.offer); throw TVRecordingError.identity }
        catch TVRecordingError.storage {}
        try check(try Data(contentsOf: original) == Data("sentinel".utf8), "no symlink traversal")
        let limited = TVRecordingCache(root: root.appendingPathComponent("limited"),
            transport: FixtureTransport(fixture), allowFixture: true, budget: 100_000)
        do { _ = try await limited.fetch(fixture.offer) { _ in }; throw TVRecordingError.identity }
        catch TVRecordingError.capacity {}
        let resumed = try TVRecordingResponsePlan.validate(status:206,length:80,contentRange:"bytes 20-99/100",
            encoding:"identity",requestedOffset:20,total:100)
        let restarted = try TVRecordingResponsePlan.validate(status:200,length:100,contentRange:nil,
            encoding:nil,requestedOffset:20,total:100)
        try check(resumed.offset == 20 && restarted.offset == 0, "range/restart semantics")
        for invalid in ["bytes 10-99/100","bytes 20-99/101"] {
            do {
                _ = try TVRecordingResponsePlan.validate(status:206,length:80,contentRange:invalid,
                    encoding:nil,requestedOffset:20,total:100)
                throw TVRecordingError.identity
            } catch TVRecordingError.response {}
        }
        try check(TVRecordingRedirect.allows(catalog[0].url)
            && !TVRecordingRedirect.allows(URL(string:"http://github.com/other")!)
            && !TVRecordingRedirect.allows(URL(string:"https://example.invalid/audio")!)
            && !TVRecordingRedirect.allows(URL(string:"https://user@release-assets.githubusercontent.com/file")!),
            "official redirect allowlist")
        print("PASS exact pinned metadata, synthetic partial cancellation/resume, manifest/asset integrity, cold offline reopen, bounded cache and symlink rejection")
    }
}
