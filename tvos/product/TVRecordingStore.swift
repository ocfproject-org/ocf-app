// SPDX-License-Identifier: Apache-2.0
import Combine
import Foundation

#if DEBUG && targetEnvironment(simulator)
/// Generated silence only. This explicitly synthetic local recording never
/// borrows an official title, asset identity, manifest, URL or audio file.
struct TVSyntheticRecording: TVRecordingTransport {
    let offer: TVRecordingOffer
    let audio: Data
    let manifestBytes: Data

    init() throws {
        let frames = 48_000 * 20
        var wav = Data()
        func text(_ value: String) { wav.append(contentsOf: value.utf8) }
        func u16(_ value: UInt16) {
            var v = value.littleEndian
            withUnsafeBytes(of: &v) { wav.append(contentsOf: $0) }
        }
        func u32(_ value: UInt32) {
            var v = value.littleEndian
            withUnsafeBytes(of: &v) { wav.append(contentsOf: $0) }
        }
        text("RIFF"); u32(UInt32(36 + frames * 4)); text("WAVEfmt "); u32(16)
        u16(1); u16(2); u32(48_000); u32(192_000); u16(4); u16(16)
        text("data"); u32(UInt32(frames * 4)); wav.append(Data(count: frames * 4))
        let digest = tvRecordingSHA(wav), id = "asset-" + digest
        let title = "Synthetic cache test recording", version = "fixture-v1"
        let commit = String(repeating: "0", count: 40), name = "local-silence.wav", voice = "Synthetic silence"
        let row: [String: Any] = ["asset_id": id, "sha256": digest, "size_bytes": wav.count,
            "remote_filename": name, "format": "wav", "session": [
                "function_id": NSNull(), "title": title, "locale": "en-US", "edition": version,
                "voice_name": voice, "kind": "fixture"]]
        let manifest = try JSONSerialization.data(withJSONObject: ["schema_version": 1,
            "repository": "ocf-synthetic-local-fixture", "tag": version,
            "source_commit": commit, "edition": version, "assets": [row]], options: [.sortedKeys])
        offer = TVRecordingOffer(id: id, kind: "fixture", functionID: nil, title: title,
            locale: "en-US", voice: voice, tag: version, edition: version, sourceCommit: commit,
            manifestSHA256: tvRecordingSHA(manifest), sha256: digest, bytes: Int64(wav.count),
            duration: 20, filename: name, format: "wav")
        audio = wav; manifestBytes = manifest
    }
    func manifest(_ selected: TVRecordingOffer) async throws -> Data {
        guard selected == offer else { throw TVRecordingError.identity }
        return manifestBytes
    }
    func download(_ selected: TVRecordingOffer, to partial: URL, offset: Int64,
                  progress: @escaping @Sendable (Int64) -> Void) async throws {
        guard selected == offer, offset >= 0, offset < Int64(audio.count) else { throw TVRecordingError.identity }
        let fm = FileManager.default
        if offset == 0 { guard fm.createFile(atPath: partial.path, contents: nil) else { throw TVRecordingError.storage } }
        let handle = try FileHandle(forWritingTo: partial); defer { try? handle.close() }
        try handle.seek(toOffset: UInt64(offset))
        var count = Int(offset)
        progress(offset)
        while count < audio.count {
            try Task.checkCancellation()
            let end = min(audio.count, count + 64 * 1024)
            try handle.write(contentsOf: audio.subdata(in: count..<end))
            count = end; progress(Int64(count))
            // Slow deterministic local fixture makes cancellation observable.
            try await Task.sleep(nanoseconds: 120_000_000)
        }
        try handle.synchronize()
    }
}
#endif

@MainActor
final class TVRecordingStore: ObservableObject {
    let offers: [TVRecordingOffer]
    private let cache: TVRecordingCache?
    @Published private(set) var saved = Set<String>()
    @Published private(set) var partial: [String: Int64] = [:]
    @Published private(set) var used: Int64 = 0
    @Published private(set) var activeID: String?
    @Published private(set) var progress: Int64 = 0
    @Published private(set) var status = "recordingIdle"
    @Published private(set) var checking = false
    private var task: Task<Void, Never>?
    private var generation = UUID()

    init() {
        var source = (Bundle.main.url(forResource: "Recordings", withExtension: "json")
            .flatMap { try? TVRecordingCatalog.load(file: $0) }) ?? []
        var transport: any TVRecordingTransport = TVURLSessionRecordingTransport()
        var fixture = false
        #if DEBUG && targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("-ocf-tv-recording-fixture"),
           let synthetic = try? TVSyntheticRecording() {
            source = [synthetic.offer]
            transport = synthetic
            fixture = true
        }
        #endif
        offers = source
        if let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            cache = TVRecordingCache(root: directory.appendingPathComponent(
                fixture ? "ocf-tv-recordings-synthetic-proof" : "ocf-tv-recordings-v1", isDirectory: true),
                transport: transport, allowFixture: fixture)
        } else { cache = nil }
    }

    func refresh() async {
        guard let cache else { status = "recordingUnavailable"; return }
        checking = true
        defer { checking = false }
        do {
            let state = try await cache.scan(offers)
            saved = state.saved; partial = state.partial; used = state.used
        } catch { status = "recordingUnavailable"; saved = []; partial = [:] }
    }

    func download(_ offer: TVRecordingOffer) {
        guard let cache, offers.contains(offer), activeID == nil else { return }
        let key = UUID(); generation = key
        activeID = offer.id; progress = partial[offer.id] ?? 0; status = "recordingDownloading"
        task = Task { [weak self] in
            do {
                _ = try await cache.fetch(offer) { [weak self] bytes in
                    Task { @MainActor in
                        guard let self, self.generation == key, self.activeID == offer.id else { return }
                        self.progress = bytes
                    }
                }
                guard let self, self.generation == key else { return }
                self.saved.insert(offer.id)
                self.partial.removeValue(forKey: offer.id)
                self.status = "recordingSaved"
            } catch {
                guard let self, self.generation == key else { return }
                if Task.isCancelled { self.status = "recordingCancelled" }
                else if (error as? TVRecordingError) == .capacity { self.status = "recordingCapacity" }
                else { self.status = "recordingFailed" }
            }
            guard let self, self.generation == key else { return }
            self.activeID = nil; self.task = nil
            await self.refresh()
        }
    }

    func cancel() { task?.cancel() }

    func verified(_ offer: TVRecordingOffer) async -> TVVerifiedRecording? {
        guard let cache, offers.contains(offer) else { return nil }
        do { return try await cache.verified(offer) }
        catch { status = "recordingUnavailable"; await refresh(); return nil }
    }

    func remove(_ offer: TVRecordingOffer) async {
        guard let cache, offers.contains(offer), activeID == nil else { return }
        do { try await cache.remove(offer); status = "recordingRemoved"; await refresh() }
        catch { status = "recordingFailed" }
    }
}
