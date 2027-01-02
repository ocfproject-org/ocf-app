// SPDX-License-Identifier: Apache-2.0
import Foundation
import CryptoKit

enum TVRecordingError: Error, Equatable {
    case identity, response, checksum, storage, capacity, busy
}

struct TVRecordingOffer: Codable, Identifiable, Hashable, Sendable {
    let id, kind: String
    let functionID: String?
    let title, locale, voice, tag, edition, sourceCommit, manifestSHA256, sha256: String
    let bytes: Int64
    let duration: Double
    let filename, format: String
    static let repository = "ocfproject-org/open-consciousness-functions-audio"
    static let maxAsset: Int64 = 128 * 1024 * 1024
    var fixture: Bool { kind == "fixture" }
    var url: URL { URL(string: "https://github.com/\(Self.repository)/releases/download/\(tag)/\(filename)")! }
    var manifestURL: URL { URL(string: "https://github.com/\(Self.repository)/releases/download/\(tag)/publication.json")! }

    private func matches(_ string: String, _ pattern: String) -> Bool {
        string.range(of: pattern, options: .regularExpression) != nil
    }

    func validate(allowFixture: Bool = false) throws {
        guard matches(id, #"^asset-[a-f0-9]{64}$"#),
              matches(sha256, #"^[a-f0-9]{64}$"#),
              matches(manifestSHA256, #"^[a-f0-9]{64}$"#),
              matches(sourceCommit, #"^[a-f0-9]{40}$"#),
              bytes > 0, bytes <= Self.maxAsset, duration.isFinite, duration > 0,
              !title.isEmpty, title.utf8.count <= 512, !voice.isEmpty, voice.utf8.count <= 512,
              locale == "en-US" else { throw TVRecordingError.identity }
        if fixture {
            guard allowFixture, functionID == nil, tag == "fixture-v1", edition == "fixture-v1",
                  format == "wav", matches(filename, #"^[a-zA-Z0-9_.-]{1,220}\.wav$"#),
                  title == "Synthetic cache test recording" else { throw TVRecordingError.identity }
        } else {
            guard tag == "audio-0.3.0", edition == "0.3.0",
                  sourceCommit == "b9bc478b1fecf527b1c855809364ee9235753c78",
                  manifestSHA256 == "d8570d6083d7253a47da93f3cc6a819c19c8e1af7a21d9f4024bb8286793bab0",
                  format == "mp3", matches(filename, #"^[a-zA-Z0-9_.-]{1,240}\.mp3$"#),
                  (kind == "function" && functionID.map { matches($0, #"^OCF-[A-Z]{3}-[0-9]{3}$"#) } == true) ||
                  (kind == "preparation-learning" && functionID == nil) else { throw TVRecordingError.identity }
        }
    }

    func verifyManifest(_ data: Data, allowFixture: Bool = false) throws {
        try validate(allowFixture: allowFixture)
        guard data.count <= TVRecordingCache.manifestLimit, tvRecordingSHA(data) == manifestSHA256,
              let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              root["schema_version"] as? Int == 1,
              root["repository"] as? String == (fixture ? "ocf-synthetic-local-fixture" : Self.repository),
              root["tag"] as? String == tag,
              root["source_commit"] as? String == sourceCommit,
              root["edition"] as? String == edition,
              let rows = root["assets"] as? [[String: Any]] else { throw TVRecordingError.identity }
        let matches = rows.filter { $0["asset_id"] as? String == id }
        guard matches.count == 1, let row = matches.first,
              row["sha256"] as? String == sha256, row["size_bytes"] as? Int64 == bytes,
              row["remote_filename"] as? String == filename, row["format"] as? String == format,
              let session = row["session"] as? [String: Any],
              (functionID == nil ? session["function_id"] is NSNull : session["function_id"] as? String == functionID),
              session["title"] as? String == title, session["locale"] as? String == locale,
              session["edition"] as? String == edition, session["voice_name"] as? String == voice,
              session["kind"] as? String == kind else { throw TVRecordingError.identity }
    }
}

func tvRecordingSHA(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

// URL.resourceValues can reuse metadata cached for this URL. A partial's
// fileSize may change between resume planning, writing and checksum verification
// without a main run-loop pass. Re-read the backing store rather than trust the
// earlier observation. This does not relax regular-file, size or digest gates.
func tvRecordingFreshResourceValues(_ url: URL, forKeys keys: Set<URLResourceKey>) throws -> URLResourceValues {
    var fresh = url
    fresh.removeAllCachedResourceValues()
    return try fresh.resourceValues(forKeys: keys)
}

enum TVRecordingCatalog {
    private struct Payload: Decodable {
        let schema: Int
        let sourceSHA256: String
        let recordings: [TVRecordingOffer]
    }
    static func load(file: URL) throws -> [TVRecordingOffer] {
        let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isRegularFile == true, values.isSymbolicLink == false,
              let size = values.fileSize, size <= 256 * 1024 else { throw TVRecordingError.identity }
        let data = try Data(contentsOf: file)
        guard tvRecordingSHA(data) == "5d1d98dbce529f7767251f1c03d1731b3ec678f3b444cd4a88256879675ce8ef" else {
            throw TVRecordingError.identity
        }
        let payload = try JSONDecoder().decode(Payload.self, from: data)
        let rows = payload.recordings
        guard payload.schema == 1,
              payload.sourceSHA256 == "ad49e049bf49964a8ddf300a2352d58a66a4a99ccde553f6f1c1600fd2cc5eee",
              rows.count == 60, Set(rows.map(\.id)).count == 60,
              Set(rows.compactMap(\.functionID)).count == 59,
              rows.filter({ $0.kind == "preparation-learning" }).count == 1 else { throw TVRecordingError.identity }
        for row in rows { try row.validate() }
        return rows
    }
}

protocol TVRecordingTransport: Sendable {
    func manifest(_ offer: TVRecordingOffer) async throws -> Data
    func download(_ offer: TVRecordingOffer, to partial: URL, offset: Int64,
                  progress: @escaping @Sendable (Int64) -> Void) async throws
}

struct TVRecordingCacheSnapshot: Sendable {
    let saved: Set<String>
    let partial: [String: Int64]
    let used: Int64
}

/// Only an exact verified cache result can enter the native recording player.
/// Its initializer is private to this source; no arbitrary user path API.
struct TVVerifiedRecording: Sendable {
    let offer: TVRecordingOffer
    let url: URL
    fileprivate init(offer: TVRecordingOffer, url: URL) { self.offer = offer; self.url = url }
}

actor TVRecordingCache {
    static let manifestLimit = 8 * 1024 * 1024
    static let budget: Int64 = 512 * 1024 * 1024
    private let root: URL
    private let transport: any TVRecordingTransport
    private let allowFixture: Bool
    private let budget: Int64
    private var transferring = false
    private let fm = FileManager.default

    init(root: URL, transport: any TVRecordingTransport, allowFixture: Bool = false,
         budget: Int64 = TVRecordingCache.budget) {
        self.root = root; self.transport = transport; self.allowFixture = allowFixture
        self.budget = min(Self.budget, max(0, budget))
    }

    private func prepareRoot() throws {
        guard (try? fm.destinationOfSymbolicLink(atPath: root.path)) == nil else { throw TVRecordingError.storage }
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let v = try tvRecordingFreshResourceValues(root, forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard v.isDirectory == true, v.isSymbolicLink == false else { throw TVRecordingError.storage }
    }

    private func path(_ offer: TVRecordingOffer, partial: Bool = false) -> URL {
        root.appendingPathComponent(offer.id + (partial ? ".part" : "." + offer.format))
    }
    private func manifestPath(_ offer: TVRecordingOffer) -> URL {
        root.appendingPathComponent("manifest-" + offer.manifestSHA256 + ".json")
    }
    private func regularSize(_ url: URL) throws -> Int64? {
        guard (try? fm.destinationOfSymbolicLink(atPath: url.path)) == nil else { throw TVRecordingError.storage }
        guard fm.fileExists(atPath: url.path) else { return nil }
        let v = try tvRecordingFreshResourceValues(url, forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard v.isRegularFile == true, v.isSymbolicLink == false, let size = v.fileSize, size >= 0 else {
            throw TVRecordingError.storage
        }
        return Int64(size)
    }
    private func usedBytes() throws -> Int64 {
        var used: Int64 = 0
        for url in try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) {
            guard let bytes = try regularSize(url), bytes <= Self.budget, used <= Int64.max - bytes else {
                throw TVRecordingError.storage
            }
            used += bytes
        }
        return used
    }
    private func readManifest(_ offer: TVRecordingOffer) throws -> Data? {
        let file = manifestPath(offer)
        guard let size = try regularSize(file) else { return nil }
        guard size <= Self.manifestLimit else { throw TVRecordingError.identity }
        let data = try Data(contentsOf: file)
        try offer.verifyManifest(data, allowFixture: allowFixture)
        return data
    }
    private func fileMatches(_ file: URL, _ offer: TVRecordingOffer) throws -> Bool {
        guard try regularSize(file) == offer.bytes else { return false }
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var digest = SHA256()
        var actual: Int64 = 0
        while let data = try handle.read(upToCount: 128 * 1024), !data.isEmpty {
            try Task.checkCancellation()
            actual += Int64(data.count)
            guard actual <= offer.bytes else { return false }
            digest.update(data: data)
        }
        let sha = digest.finalize().map { String(format: "%02x", $0) }.joined()
        let endSize = try regularSize(file)
        return actual == offer.bytes && sha == offer.sha256 && endSize == actual
    }

    func scan(_ offers: [TVRecordingOffer]) throws -> TVRecordingCacheSnapshot {
        try prepareRoot()
        var saved = Set<String>()
        var partial: [String: Int64] = [:]
        for offer in offers {
            try offer.validate(allowFixture: allowFixture)
            // No network during cold reopen or Library scan. A missing/purged
            // manifest or changed file is never represented as playable.
            let targetSize = try regularSize(path(offer))
            if targetSize == offer.bytes, (try? readManifest(offer)) != nil, (try? fileMatches(path(offer), offer)) == true {
                saved.insert(offer.id)
            } else if let size = try regularSize(path(offer, partial: true)), 0 < size, size <= offer.bytes {
                partial[offer.id] = size
            }
        }
        return TVRecordingCacheSnapshot(saved: saved, partial: partial, used: try usedBytes())
    }

    func verified(_ offer: TVRecordingOffer) throws -> TVVerifiedRecording {
        try prepareRoot()
        try offer.validate(allowFixture: allowFixture)
        guard try readManifest(offer) != nil, try fileMatches(path(offer), offer) else {
            throw TVRecordingError.checksum
        }
        return TVVerifiedRecording(offer: offer, url: path(offer))
    }

    func fetch(_ offer: TVRecordingOffer, progress: @escaping @Sendable (Int64) -> Void) async throws -> TVVerifiedRecording {
        guard !transferring else { throw TVRecordingError.busy }
        transferring = true
        defer { transferring = false }
        try prepareRoot()
        try offer.validate(allowFixture: allowFixture)
        try Task.checkCancellation()
        let manifestFile = manifestPath(offer)
        let target = path(offer), part = path(offer, partial: true)
        // Refuse any non-regular existing target/checkpoint before networking.
        _ = try regularSize(manifestFile)
        _ = try regularSize(target)
        _ = try regularSize(part)
        if (try? readManifest(offer)) == nil {
            // Invalid regular cached metadata may be replaced only after the
            // newly fetched exact pinned manifest passes full verification.
            let data = try await transport.manifest(offer)
            try offer.verifyManifest(data, allowFixture: allowFixture)
            try Task.checkCancellation()
            let old = try regularSize(manifestFile) ?? 0
            guard try usedBytes() - old + Int64(data.count) <= budget else { throw TVRecordingError.capacity }
            try data.write(to: manifestFile, options: .atomic)
        }
        if try fileMatches(target, offer) {
            progress(offer.bytes); return try verified(offer)
        }
        if try regularSize(target) != nil { try fm.removeItem(at: target) }
        var offset = try regularSize(part) ?? 0
        if offset >= offer.bytes {
            if offset == offer.bytes, try fileMatches(part, offer) {
                try Task.checkCancellation()
                try fm.moveItem(at: part, to: target)
                progress(offer.bytes); return try verified(offer)
            }
            try fm.removeItem(at: part)
            offset = 0
        }
        guard try usedBytes() + offer.bytes - offset <= budget else { throw TVRecordingError.capacity }
        try Task.checkCancellation()
        // Transport may leave only an owned bounded partial on cancellation
        // or network interruption. No partial is exposed as playable.
        try await transport.download(offer, to: part, offset: offset, progress: progress)
        try Task.checkCancellation()
        guard try fileMatches(part, offer) else {
            if try regularSize(part) != nil { try fm.removeItem(at: part) }
            throw TVRecordingError.checksum
        }
        try fm.moveItem(at: part, to: target)
        progress(offer.bytes)
        return try verified(offer)
    }

    func remove(_ offer: TVRecordingOffer) throws {
        guard !transferring else { throw TVRecordingError.busy }
        try prepareRoot()
        try offer.validate(allowFixture: allowFixture)
        for file in [path(offer), path(offer, partial: true)] {
            if try regularSize(file) != nil { try fm.removeItem(at: file) }
        }
    }
}
