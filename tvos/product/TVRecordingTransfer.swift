// SPDX-License-Identifier: Apache-2.0
import Foundation
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import CryptoKit
#endif

/// Official asset hosts only, matching the ordinary app's redirect policy.
/// No general URL entry, cookies, credentials, analytics or third-party host.
final class TVRecordingRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private var hops = 0
    private let range: String?
    init(range: String?) { self.range = range }

    static func allows(_ url: URL) -> Bool {
        guard url.scheme == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443, url.fragment == nil else { return false }
        switch url.host {
        case "github.com":
            return url.path.hasPrefix("/" + TVRecordingOffer.repository + "/releases/download/")
        case "release-assets.githubusercontent.com", "objects.githubusercontent.com":
            return true
        default: return false
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        hops += 1
        guard hops <= 5, let url = request.url, Self.allows(url) else { completionHandler(nil); return }
        var clean = URLRequest(url: url)
        clean.httpMethod = "GET"
        clean.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        if let range { clean.setValue(range, forHTTPHeaderField: "Range") }
        completionHandler(clean)
    }
}

struct TVRecordingResponsePlan {
    let offset: Int64
    static func validate(status: Int, length: Int64, contentRange: String?, encoding: String?,
                         requestedOffset: Int64, total: Int64) throws -> Self {
        guard encoding == nil || encoding?.lowercased() == "identity",
              requestedOffset >= 0, requestedOffset < total, total > 0 else { throw TVRecordingError.response }
        let offset: Int64
        switch status {
        case 200: offset = 0
        case 206:
            guard requestedOffset > 0,
                  contentRange == "bytes \(requestedOffset)-\(total-1)/\(total)" else { throw TVRecordingError.response }
            offset = requestedOffset
        default: throw TVRecordingError.response
        }
        guard length == -1 || length == total - offset else { throw TVRecordingError.response }
        return Self(offset: offset)
    }
}

struct TVURLSessionRecordingTransport: TVRecordingTransport {
    private func session(offset: Int64 = 0) -> (URLSession, String?) {
        let range = offset > 0 ? "bytes=\(offset)-" : nil
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 35
        configuration.timeoutIntervalForResource = 30 * 60
        return (URLSession(configuration: configuration, delegate: TVRecordingRedirect(range: range), delegateQueue: nil), range)
    }

    private func request(_ url: URL, range: String?) throws -> URLRequest {
        guard TVRecordingRedirect.allows(url) else { throw TVRecordingError.identity }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        if let range { request.setValue(range, forHTTPHeaderField: "Range") }
        return request
    }

    func manifest(_ offer: TVRecordingOffer) async throws -> Data {
        try offer.validate()
        let (session, range) = session()
        defer { session.invalidateAndCancel() }
        let (stream, raw) = try await session.bytes(for: request(offer.manifestURL, range: range))
        guard let response = raw as? HTTPURLResponse, response.statusCode == 200,
              let final = response.url, TVRecordingRedirect.allows(final),
              response.expectedContentLength <= Int64(TVRecordingCache.manifestLimit),
              response.value(forHTTPHeaderField: "Content-Encoding").map({ $0.lowercased() == "identity" }) ?? true else {
            throw TVRecordingError.response
        }
        var data = Data()
        for try await byte in stream {
            try Task.checkCancellation()
            guard data.count < TVRecordingCache.manifestLimit else { throw TVRecordingError.capacity }
            data.append(byte)
        }
        return data
    }

    func download(_ offer: TVRecordingOffer, to partial: URL, offset: Int64,
                  progress: @escaping @Sendable (Int64) -> Void) async throws {
        try offer.validate()
        try await downloadPinnedAsset(url: offer.url, bytes: offer.bytes, to: partial, offset: offset, progress: progress)
    }

    // Shared byte transport: callers separately validate immutable identity.
    // Only the exact supplied size/range and official HTTPS hosts are accepted.
    fileprivate func downloadPinnedAsset(url: URL, bytes: Int64, to partial: URL, offset: Int64,
                   progress: @escaping @Sendable (Int64) -> Void) async throws {
        let (session, range) = session(offset: offset)
        defer { session.invalidateAndCancel() }
        let (stream, raw) = try await session.bytes(for: request(url, range: range))
        guard let response = raw as? HTTPURLResponse, let final = response.url,
              TVRecordingRedirect.allows(final) else { throw TVRecordingError.response }
        let plan = try TVRecordingResponsePlan.validate(status: response.statusCode,
            length: response.expectedContentLength,
            contentRange: response.value(forHTTPHeaderField: "Content-Range"),
            encoding: response.value(forHTTPHeaderField: "Content-Encoding"),
            requestedOffset: offset, total: bytes)
        try Task.checkCancellation()
        let fm = FileManager.default
        guard (try? fm.destinationOfSymbolicLink(atPath: partial.path)) == nil else { throw TVRecordingError.storage }
        if !fm.fileExists(atPath: partial.path) {
            guard plan.offset == 0, fm.createFile(atPath: partial.path, contents: nil) else { throw TVRecordingError.storage }
        }
        let values = try tvRecordingFreshResourceValues(partial, forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isRegularFile == true, values.isSymbolicLink == false,
              let existing = values.fileSize, Int64(existing) == offset else { throw TVRecordingError.storage }
        let handle = try FileHandle(forWritingTo: partial)
        defer { try? handle.close() }
        // A server ignoring Range must replace, never append, the prefix.
        if plan.offset == 0 { try handle.truncate(atOffset: 0) }
        try handle.seek(toOffset: UInt64(plan.offset))
        var count = plan.offset
        var buffer = Data()
        buffer.reserveCapacity(64 * 1024)
        progress(count)
        for try await byte in stream {
            if buffer.isEmpty { try Task.checkCancellation() }
            guard count + Int64(buffer.count) < bytes else {
                try handle.truncate(atOffset: UInt64(plan.offset))
                throw TVRecordingError.response
            }
            buffer.append(byte)
            if buffer.count == 64 * 1024 {
                try handle.write(contentsOf: buffer)
                count += Int64(buffer.count); buffer.removeAll(keepingCapacity: true)
                progress(count)
            }
        }
        try Task.checkCancellation()
        if !buffer.isEmpty {
            try handle.write(contentsOf: buffer); count += Int64(buffer.count)
        }
        try handle.synchronize()
        progress(count)
        // A short stream preserves a bounded prefix for explicit retry.
        guard count == bytes else { throw TVRecordingError.response }
    }
}

#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
/// Explicitly selected, type-checked official Bed offers only. This is a
/// separate identity from the immutable composite publication catalog.
struct TVOfficialBedDescriptor: Sendable {
    let sha: String; let bytes: Int64; let seconds: Int; let tag: String; let filename: String
    var key: String { sha + ".flac" }
    var url: URL { URL(string: "https://github.com/\(TVRecordingOffer.repository)/releases/download/\(tag)/\(filename)")! }
    var valid: Bool {
        sha.range(of: #"^[a-f0-9]{64}$"#, options: .regularExpression) != nil && bytes > 0 && bytes <= 1_073_741_824 && seconds > 0 && seconds <= 3600 &&
        tag.range(of: #"^(focus-beds|farfield-presets)-[0-9]+\.[0-9]+\.[0-9]+$"#, options: .regularExpression) != nil &&
        filename.range(of: #"^ocf-(focus-[0-9]+-farfield|preset-[a-z0-9-]+-farfield-20m-steady-loop)\.flac$"#, options: .regularExpression) != nil
    }
}

enum TVOfficialBedCatalog {
    // Checked against the exact ordinary app's pinned Focus and Farfield JSON
    // in source tests; these are metadata only, never bundled recording data.
    static let entries: [TVOfficialBedDescriptor] = [
        .init(sha: "73c242ce345faa305b1dd3aa33eabb62cd2f947f865b8031826f6ad45b151147", bytes: 233840556, seconds: 1200, tag: "focus-beds-0.3.0", filename: "ocf-focus-10-farfield.flac"),
        .init(sha: "3af2599de72bce354e206b9b833a8abb66108429d70a6d387a19fc5c67008b96", bytes: 260832803, seconds: 1200, tag: "focus-beds-0.3.0", filename: "ocf-focus-11-farfield.flac"),
        .init(sha: "fe9be32735bfe40cff6d1047a40666e0ee9ea43182da1b2b09fe4bd76066f6cc", bytes: 238412462, seconds: 1200, tag: "focus-beds-0.3.0", filename: "ocf-focus-12-farfield.flac"),
        .init(sha: "a6c2a5c835f496a956f938fec36eb70b59628306716b5e79941a8a57e18b0317", bytes: 192671489, seconds: 1200, tag: "focus-beds-0.3.0", filename: "ocf-focus-15-farfield.flac"),
        .init(sha: "8bc0398e31fa2a5ee3bd3434aff13d25184303198f9fcff245331f85bf4b6c80", bytes: 265412474, seconds: 1200, tag: "focus-beds-0.3.0", filename: "ocf-focus-21-farfield.flac"),
        .init(sha: "94fe52fb1632c7cd4e8c07b3ad6893218883dfbc149a1502a9309cdee5c6e759", bytes: 256650003, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-alert-farfield-20m-steady-loop.flac"),
        .init(sha: "c20000055be03b1a5b8b90be3842bc17c2a1c28910fb299f8c55cc972a592588", bytes: 255968004, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-attention-farfield-20m-steady-loop.flac"),
        .init(sha: "1590a05646b0046587601f35f0a016d928e211d1247ebcd6c598d03b9502f2af", bytes: 256041082, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-concentration-farfield-20m-steady-loop.flac"),
        .init(sha: "c3822d7efce4f370ee1457bc12e5324801d1a655f277eedb74f5f821348dfb18", bytes: 257149275, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-focus-3-farfield-20m-steady-loop.flac"),
        .init(sha: "b1c0f724aab18054f7c1874160c458f6ada2579e29096d2a8094e908c64d96a0", bytes: 256779909, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-relaxation-farfield-20m-steady-loop.flac"),
        .init(sha: "14acb3ec5d40d3f5debb2cfb776f427672c3f65a4041ec07c2299e32a5594560", bytes: 261394234, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-focus-11-gamma-pink-farfield-20m-steady-loop.flac"),
        .init(sha: "051c98ca955fdb1c63db5909d7305e8b1e4a94b5163b23b7b9149d1240a83e80", bytes: 260813780, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-focus-11-older-flac-farfield-20m-steady-loop.flac"),
        .init(sha: "1bbb9e8576f2a7e09ddc305a77469294481c26b02a0148be75387b960911635d", bytes: 215245462, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-focus-10-mss-farfield-20m-steady-loop.flac"),
        .init(sha: "557c1d28abe405c31352fdf1919bf0523d7cdfe1b7d8cf269bc26f945e5a3aaf", bytes: 215593155, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-focus-12-mss-farfield-20m-steady-loop.flac"),
        .init(sha: "c9e236a828b7c2fc56a7150c7ef0c35b2c20005bd5efb7075091fb4fd653af85", bytes: 215799481, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-focus-15-mss-farfield-20m-steady-loop.flac"),
        .init(sha: "99873cb52d80ea7d5662fcd3f64a52c9393dc7770c81516c9b0d0237a91bcad0", bytes: 217737546, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-focus-21-mss-farfield-20m-steady-loop.flac"),
        .init(sha: "bba02ad33aa31bb4d9dbaf90ca93b1305e542c0ae14884cece0d735e2ecc4d5d", bytes: 72414608, seconds: 1200, tag: "farfield-presets-0.1.0", filename: "ocf-preset-wake-beta-farfield-20m-steady-loop.flac"),
    ]
    static func resolve(_ offer: TVVisualAudioOffer) -> TVOfficialBedDescriptor? {
        guard offer.valid, offer.origin == "official", offer.lane == 0 else { return nil }
        return entries.first { $0.valid && $0.key == offer.key && $0.sha == offer.sha && $0.bytes == offer.bytes && Double($0.seconds) == offer.seconds }
    }
}

/// App-owned, disposable tvOS cache. Downloads are explicit, resumable,
/// bounded, and atomically promoted only after size and streaming digest match.
actor TVOfficialBedCache {
    typealias Fetch = @Sendable (TVOfficialBedDescriptor, URL, Int64, @escaping @Sendable (Int64) -> Void) async throws -> Void
    static let budget: Int64 = 2_147_483_648
    static var defaultRoot: URL? { FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("OCFOfficialVisualBeds-v1", isDirectory: true) }
    static let shared = defaultRoot.map { TVOfficialBedCache(root: $0) }
    private let root: URL
    private let budget: Int64
    private let transport: Fetch
    private var transferring = false
    private let fm = FileManager.default
    init(root: URL, budget: Int64 = TVOfficialBedCache.budget, transport: @escaping Fetch = { item, part, offset, progress in
        try await TVURLSessionRecordingTransport().downloadPinnedAsset(url: item.url, bytes: item.bytes, to: part, offset: offset, progress: progress)
    }) { self.root = root; self.budget = min(Self.budget, max(0, budget)); self.transport = transport }
    private func prepare() throws {
        guard (try? fm.destinationOfSymbolicLink(atPath: root.path)) == nil else { throw TVRecordingError.storage }
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let v = try tvRecordingFreshResourceValues(root, forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard v.isDirectory == true, v.isSymbolicLink == false else { throw TVRecordingError.storage }
    }
    private func size(_ url: URL) throws -> Int64? {
        guard (try? fm.destinationOfSymbolicLink(atPath: url.path)) == nil else { throw TVRecordingError.storage }
        guard fm.fileExists(atPath: url.path) else { return nil }
        let v = try tvRecordingFreshResourceValues(url, forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard v.isRegularFile == true, v.isSymbolicLink == false, let n = v.fileSize, n >= 0 else { throw TVRecordingError.storage }
        return Int64(n)
    }
    private func matches(_ url: URL, _ item: TVOfficialBedDescriptor) throws -> Bool {
        guard try size(url) == item.bytes else { return false }
        let handle = try FileHandle(forReadingFrom: url); defer { try? handle.close() }
        var digest = SHA256(); var count: Int64 = 0
        while let data = try handle.read(upToCount: 1 << 20), !data.isEmpty {
            try Task.checkCancellation(); count += Int64(data.count)
            guard count <= item.bytes else { return false }; digest.update(data: data)
        }
        return try count == item.bytes && size(url) == count && digest.finalize().map { String(format: "%02x", $0) }.joined() == item.sha
    }
    private func used() throws -> Int64 {
        var total: Int64 = 0
        for url in try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) {
            guard let n = try size(url), n <= Self.budget, total <= Int64.max - n else { throw TVRecordingError.storage }; total += n
        }
        return total
    }
    func fetch(_ item: TVOfficialBedDescriptor, progress: @escaping @Sendable (Int64) -> Void) async throws {
        guard item.valid else { throw TVRecordingError.identity }; guard !transferring else { throw TVRecordingError.busy }
        transferring = true; defer { transferring = false }; try prepare(); try Task.checkCancellation()
        let target = root.appendingPathComponent(item.key), part = root.appendingPathComponent(item.key + ".part")
        _ = try size(target); _ = try size(part)
        if try matches(target,item) { progress(item.bytes); return }
        if try size(target) != nil { try fm.removeItem(at: target) }
        var offset = try size(part) ?? 0
        if offset >= item.bytes {
            if offset == item.bytes, try matches(part,item) {
                try Task.checkCancellation(); try fm.moveItem(at: part, to: target); progress(item.bytes); return
            }
            try fm.removeItem(at: part); offset = 0
        }
        guard try used() <= budget - (item.bytes - offset) else { throw TVRecordingError.capacity }
        try await transport(item, part, offset, progress); try Task.checkCancellation()
        guard try matches(part,item) else {
            if try size(part) != nil { try fm.removeItem(at: part) }; throw TVRecordingError.checksum
        }
        try fm.moveItem(at: part, to: target); progress(item.bytes)
    }
    func remove(_ item: TVOfficialBedDescriptor) throws {
        guard item.valid else { throw TVRecordingError.identity }; guard !transferring else { throw TVRecordingError.busy }; try prepare()
        for url in [root.appendingPathComponent(item.key), root.appendingPathComponent(item.key + ".part")] { if try size(url) != nil { try fm.removeItem(at: url) } }
    }
}
#endif
