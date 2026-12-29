// SPDX-License-Identifier: Apache-2.0
import Foundation

private func check(_ value: Bool, _ message: String) throws {
    if !value { throw NSError(domain: "TV recording cache proof: " + message, code: 1) }
}

// Fixed, nonsecret phase labels only. Preserve diagnostic output even if a
// later throwing native test terminates before buffered stdout is flushed.
private func phase(_ message: String) {
    FileHandle.standardError.write(Data(("CACHE_MODEL " + message + "\n").utf8))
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
        try check(sha == "e5d21f5714bf8a03ca06ca82bdb97853591f2d85e386e0d7fe732c74a171a9a7", "independent synthetic byte digest")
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
        let observedBefore = try partial.resourceValues(forKeys: [.fileSizeKey]).fileSize
        try handle.write(contentsOf: fixture.bytes.suffix(from: Int(offset)))
        try handle.synchronize()
        // An independent path-based size witnesses the actual completed bytes;
        // raw URL metadata may still report the preceding cached length.
        let observedAfter = try partial.resourceValues(forKeys: [.fileSizeKey]).fileSize
        let attributes = try fm.attributesOfItem(atPath: partial.path)
        let actual = (attributes[.size] as? NSNumber)?.int64Value
        phase("resume offset=\(offset) cachedBefore=\(observedBefore ?? -1) cachedAfter=\(observedAfter ?? -1) diskBytes=\(actual ?? -1)")
        try check(actual == fixture.offer.bytes, "actual resumed disk byte length")
        progress(fixture.offer.bytes)
    }
    func calls() -> ([Int64], Int) { (offsets, manifestCalls) }
}

private struct CorruptFixtureTransport: TVRecordingTransport {
    let fixture: Fixture
    func manifest(_ offer: TVRecordingOffer) async throws -> Data { fixture.manifest }
    func download(_ offer: TVRecordingOffer, to partial: URL, offset: Int64,
                  progress: @escaping @Sendable (Int64) -> Void) async throws {
        try check(offset == 0 && offer == fixture.offer, "corrupt fixture identity")
        var wrong = fixture.bytes
        wrong[0] ^= 1
        try wrong.write(to: partial)
        progress(offer.bytes)
    }
}

private struct DenyNetwork: TVRecordingTransport {
    func manifest(_ offer: TVRecordingOffer) async throws -> Data { throw TVRecordingError.response }
    func download(_ offer: TVRecordingOffer, to partial: URL, offset: Int64,
                  progress: @escaping @Sendable (Int64) -> Void) async throws { throw TVRecordingError.response }
}

@main
struct CacheProof {
    static func main() async throws {
        phase("pinned-catalog")
        let catalog = try TVRecordingCatalog.load(file: URL(fileURLWithPath: CommandLine.arguments[1]))
        try check(catalog.count == 60 && catalog.allSatisfy { $0.format == "mp3" }, "pinned metadata")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("ocf-tv-cache-proof-" + UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        phase("synthetic-fixture-and-fresh-size")
        let fixture = try Fixture(), transport = FixtureTransport(fixture)
        // Exercise the real Foundation metadata reader on one reused URL,
        // after a write grows an existing file within the same execution.
        // Independent path read must observe the new size; fresh helper must
        // agree regardless of host URL-cache lifetime.
        let probeRoot = root.appendingPathComponent("size-probe")
        try FileManager.default.createDirectory(at: probeRoot, withIntermediateDirectories: true)
        let probe = probeRoot.appendingPathComponent("growth.part")
        try fixture.bytes.prefix(80_000).write(to: probe)
        let initial = try probe.resourceValues(forKeys: [.fileSizeKey]).fileSize
        try check(initial == 80_000, "primed checkpoint length")
        do {
            let handle = try FileHandle(forWritingTo: probe)
            defer { try? handle.close() }
            try handle.seek(toOffset: 80_000)
            try handle.write(contentsOf: fixture.bytes.suffix(from: 80_000))
            try handle.synchronize()
        }
        let ordinary = try probe.resourceValues(forKeys: [.fileSizeKey]).fileSize
        let fresh = try tvRecordingFreshResourceValues(probe, forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        phase("size-probe old=\(initial ?? -1) ordinary=\(ordinary ?? -1) fresh=\(fresh.fileSize ?? -1)")
        try check(fresh.isRegularFile == true && fresh.isSymbolicLink == false && fresh.fileSize == 240_000, "fresh grown checkpoint length")
        try check(try Data(contentsOf: probe) == fixture.bytes, "growth probe exact bytes")
        try FileManager.default.removeItem(at: probeRoot)
        var wrongManifest = fixture.manifest
        wrongManifest.append(0x20)
        do { try fixture.offer.verifyManifest(wrongManifest, allowFixture: true); throw TVRecordingError.checksum }
        catch TVRecordingError.identity {}
        phase("interruption-prefix")
        let cache = TVRecordingCache(root: root, transport: transport, allowFixture: true)
        do { _ = try await cache.fetch(fixture.offer) { _ in }; throw TVRecordingError.identity }
        catch is CancellationError {}
        var state = try await cache.scan([fixture.offer])
        try check(state.saved.isEmpty && state.partial[fixture.offer.id] == 80_000, "cancel retained only partial")
        do { _ = try await cache.verified(fixture.offer); throw TVRecordingError.identity }
        catch TVRecordingError.checksum {}
        phase("resume-and-promote")
        let verified = try await cache.fetch(fixture.offer) { _ in }
        try check(try Data(contentsOf: verified.url) == fixture.bytes, "exact promoted bytes")
        let calls = await transport.calls()
        try check(calls.0 == [0,80_000] && calls.1 == 1, "resumed retained prefix and manifest")
        phase("cold-offline-reopen")
        let cold = TVRecordingCache(root: root, transport: DenyNetwork(), allowFixture: true)
        state = try await cold.scan([fixture.offer])
        try check(state.saved == [fixture.offer.id] && state.partial.isEmpty, "cold offline scan")
        _ = try await cold.verified(fixture.offer)
        phase("same-length-corruption-and-remove")
        var wrong = fixture.bytes
        wrong[0] ^= 1
        try wrong.write(to: verified.url)
        try check(try Data(contentsOf: verified.url).count == fixture.bytes.count, "same-length tamper")
        do { _ = try await cold.verified(fixture.offer); throw TVRecordingError.identity }
        catch TVRecordingError.checksum {}
        state = try await cold.scan([fixture.offer])
        try check(state.saved.isEmpty, "same-length tamper never playable")
        try await cold.remove(fixture.offer)
        state = try await cold.scan([fixture.offer])
        try check(state.saved.isEmpty && state.partial.isEmpty, "remove")
        phase("wrong-digest-download")
        let corruptRoot = root.appendingPathComponent("corrupt-proof")
        let corrupt = TVRecordingCache(root: corruptRoot, transport: CorruptFixtureTransport(fixture: fixture), allowFixture: true)
        do { _ = try await corrupt.fetch(fixture.offer) { _ in }; throw TVRecordingError.identity }
        catch TVRecordingError.checksum {}
        let corruptState = try await corrupt.scan([fixture.offer])
        try check(corruptState.saved.isEmpty && corruptState.partial.isEmpty, "bad digest not promoted or retained")
        try FileManager.default.removeItem(at: corruptRoot)
        phase("symlink-and-capacity")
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
        phase("response-range-redirect")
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
