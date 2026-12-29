// SPDX-License-Identifier: Apache-2.0
import Foundation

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
        let (session, range) = session(offset: offset)
        defer { session.invalidateAndCancel() }
        let (stream, raw) = try await session.bytes(for: request(offer.url, range: range))
        guard let response = raw as? HTTPURLResponse, let final = response.url,
              TVRecordingRedirect.allows(final) else { throw TVRecordingError.response }
        let plan = try TVRecordingResponsePlan.validate(status: response.statusCode,
            length: response.expectedContentLength,
            contentRange: response.value(forHTTPHeaderField: "Content-Range"),
            encoding: response.value(forHTTPHeaderField: "Content-Encoding"),
            requestedOffset: offset, total: offer.bytes)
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
            guard count + Int64(buffer.count) < offer.bytes else {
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
        guard count == offer.bytes else { throw TVRecordingError.response }
    }
}
