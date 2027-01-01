// SPDX-License-Identifier: Apache-2.0
import Foundation
import CryptoKit

private enum OcfPackError: String, Error {
  case invalid, unavailable, redirect, response, length, digest, network
}
private struct OcfPackStageError: Error {
  let phase: String
  let reason: String
}
private func packStage<T>(_ phase: String, _ work: () throws -> T) throws -> T {
  do { return try work() }
  catch let error as OcfPackStageError { throw error }
  catch {
    let reason = (error as? OcfPackError)?.rawValue ?? "filesystem-or-parser"
    throw OcfPackStageError(phase: phase, reason: reason)
  }
}
private func requirePack(_ condition: Bool) throws {
  if !condition { throw OcfPackError.invalid }
}
private func packSHA(_ data: Data) -> String {
  SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

private struct OcfOriginalSource {
  let repo, revision, digest, folder: String
  let bytes, count, maxEntry: Int
  let extensions: Set<String>
  var archiveName: String { folder + ".zip" }
  var prefix: String { "\(repo)-\(revision)/\(folder)/" }
  var url: URL { URL(string: "https://codeload.github.com/projectM-visualizer/\(repo)/zip/\(revision)")! }
  static let presets = OcfOriginalSource(
    repo: "presets-milkdrop-original", revision: "e03b83e3338d8f1ed6cbcf908c719f249ef24288",
    digest: "4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d",
    folder: "Milkdrop-Original", bytes: 1422296, count: 552, maxEntry: 128 << 10,
    extensions: ["milk"])
  static let textures = OcfOriginalSource(
    repo: "presets-milkdrop-texture-pack", revision: "6368812f27bc747b517218fbf89d21d59afce4d9",
    digest: "38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a",
    folder: "textures", bytes: 3490286, count: 67, maxEntry: 4 << 20,
    extensions: ["bmp", "dds", "jpg", "jpeg", "png", "tga", "webp"])
  static let total = presets.bytes + textures.bytes
  static func fold(_ name: String) -> String {
    name.precomposedStringWithCanonicalMapping.lowercased(with: Locale(identifier: "en_US_POSIX"))
  }
  func validName(_ name: String) -> Bool {
    !name.isEmpty && name.utf8.count <= 255 && name != "." && name != ".." &&
    !name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) ||
      $0 == "/" || $0 == "\\" || $0 == ":" }) &&
    extensions.contains((name as NSString).pathExtension.lowercased())
  }
}

/// The outer ZIP must match the exact pinned byte count and digest before
/// parsing. Central/local records, methods, names, Unix types, actual deflate
/// consumption, CRC, per-entry and aggregate size bounds are all checked.
private struct OcfPinnedZip {
  let input: [UInt8]
  let source: OcfOriginalSource
  init(_ data: Data, source: OcfOriginalSource) throws {
    try requirePack(data.count == source.bytes && packSHA(data) == source.digest)
    input = Array(data)
    self.source = source
  }
  private func u16(_ at: Int) throws -> Int {
    try requirePack(at >= 0 && at <= input.count - 2)
    return Int(input[at]) | (Int(input[at + 1]) << 8)
  }
  private func u32(_ at: Int) throws -> Int {
    try requirePack(at >= 0 && at <= input.count - 4)
    return Int(input[at]) | (Int(input[at+1]) << 8) |
      (Int(input[at+2]) << 16) | (Int(input[at+3]) << 24)
  }
  private func bytes(_ at: Int, _ size: Int) throws -> Data {
    try requirePack(at >= 0 && size >= 0 && at <= input.count && size <= input.count - at)
    return Data(input[at..<(at + size)])
  }
  private func validPath(_ name: String) -> Bool {
    !name.hasPrefix("/") && !name.contains("\\") && !name.contains(":") &&
    !name.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) &&
    !name.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
  }
  func extract() throws -> [String: Data] {
    var end: Int? = nil
    if input.count >= 22 {
      for i in stride(from: input.count - 22, through: max(0, input.count - 65557), by: -1) {
        if try u32(i) == 0x06054b50, try u16(i + 20) == input.count - i - 22 {
          end = i
          break
        }
      }
    }
    guard let end else { throw OcfPackError.invalid }
    let entries = try u16(end + 10), centralSize = try u32(end + 12)
    let centralStart = try u32(end + 16)
    try requirePack(try u16(end + 4) == 0 && u16(end + 6) == 0 &&
      u16(end + 8) == entries && entries >= source.count && entries <= source.count + 32 &&
      centralStart >= 0 && centralSize <= end && centralStart == end - centralSize)
    var cursor = centralStart, total = 0
    var output: [String: Data] = [:]
    var folded = Set<String>()
    var occupied: [Range<Int>] = []
    for _ in 0..<entries {
      try requirePack(cursor <= end - 46 && u32(cursor) == 0x02014b50)
      let madeBy = try u16(cursor + 4), flags = try u16(cursor + 8), method = try u16(cursor + 10)
      let crc = try u32(cursor + 16), compressed = try u32(cursor + 20), size = try u32(cursor + 24)
      let nameSize = try u16(cursor + 28), extraSize = try u16(cursor + 30)
      let commentSize = try u16(cursor + 32), disk = try u16(cursor + 34)
      let external = try u32(cursor + 38), local = try u32(cursor + 42)
      let recordSize = 46 + nameSize + extraSize + commentSize
      try requirePack(nameSize > 0 && nameSize <= 1024 && recordSize <= end - cursor &&
        disk == 0 && flags & 0x41 == 0)
      let nameBytes = try bytes(cursor + 46, nameSize)
      guard let full = String(data: nameBytes, encoding: .utf8), validPath(full) else {
        throw OcfPackError.invalid
      }
      cursor += recordSize
      if full.hasSuffix("/") || !full.hasPrefix(source.prefix) { continue }
      let name = String(full.dropFirst(source.prefix.count))
      let ext = (name as NSString).pathExtension.lowercased()
      if !source.extensions.contains(ext) { continue }
      let unixMode = (external >> 16) & 0o170000
      try requirePack(source.validName(name) &&
        (madeBy >> 8 != 3 || unixMode == 0 || unixMode == 0o100000) &&
        folded.insert(OcfOriginalSource.fold(name)).inserted &&
        output.count < source.count && size > 0 && size <= source.maxEntry &&
        compressed > 0 && compressed <= 4 << 20 && size <= (16 << 20) - total &&
        [0, 8].contains(method) && local <= centralStart - 30)
      try requirePack(try u32(local) == 0x04034b50 &&
        u16(local + 6) == flags && u16(local + 8) == method &&
        u16(local + 26) == nameSize)
      let localExtra = try u16(local + 28)
      let start = local + 30 + nameSize + localExtra
      try requirePack(start <= centralStart && compressed <= centralStart - start &&
        bytes(local + 30, nameSize) == nameBytes)
      if flags & 8 == 0 {
        try requirePack(try u32(local + 14) == crc && u32(local + 18) == compressed && u32(local + 22) == size)
      }
      let range = local..<(start + compressed)
      try requirePack(!occupied.contains(where: { $0.overlaps(range) }))
      occupied.append(range)
      guard let decodedSize = UInt(exactly: size),
            let decoded = OcfDecodeVerifiedZipEntry(try bytes(start, compressed), decodedSize, method, UInt32(crc)),
            decoded.count == size else { throw OcfPackError.invalid }
      output[name] = decoded
      total += size
    }
    try requirePack(cursor == end && output.count == source.count)
    return output
  }
}

/// One bounded, no-redirect HTTPS read. Not a general-purpose URL downloader.
private final class OcfPackDownload: NSObject, URLSessionDataDelegate {
  let source: OcfOriginalSource
  let progress: (Int) -> Void
  private var data = Data()
  private var result: Result<Data, Error> = .failure(OcfPackError.unavailable)
  private let finished = DispatchSemaphore(value: 0)
  private var admitted = false
  private var rejection: OcfPackError?
  init(source: OcfOriginalSource, progress: @escaping (Int) -> Void) {
    self.source = source; self.progress = progress
  }
  func read() throws -> Data {
    let config = URLSessionConfiguration.ephemeral
    config.timeoutIntervalForRequest = 15
    config.timeoutIntervalForResource = 45
    config.urlCache = nil
    config.httpCookieStorage = nil
    config.urlCredentialStorage = nil
    let queue = OperationQueue()
    queue.maxConcurrentOperationCount = 1
    let session = URLSession(configuration: config, delegate: self, delegateQueue: queue)
    var request = URLRequest(url: source.url, cachePolicy: .reloadIgnoringLocalCacheData)
    request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
    let task = session.dataTask(with: request)
    task.resume()
    // URLSession enforces both resource and request limits; worker never blocks UI.
    if finished.wait(timeout: .now() + 55) == .timedOut {
      task.cancel(); session.invalidateAndCancel()
      throw OcfPackError.unavailable
    }
    session.finishTasksAndInvalidate()
    return try result.get()
  }
  func urlSession(_ session: URLSession, task: URLSessionTask,
                  willPerformHTTPRedirection response: HTTPURLResponse,
                  newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
    rejection = .redirect
    completionHandler(nil)
  }
  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                  didReceive response: URLResponse,
                  completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
    guard let response = response as? HTTPURLResponse, response.statusCode == 200,
          response.url == source.url,
          response.expectedContentLength == -1 || response.expectedContentLength == Int64(source.bytes)
    else { rejection = .response; completionHandler(.cancel); return }
    admitted = true
    completionHandler(.allow)
  }
  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive piece: Data) {
    guard admitted && piece.count <= source.bytes - data.count else {
      admitted = false
      rejection = .length
      dataTask.cancel()
      return
    }
    data.append(piece)
    progress(data.count)
  }
  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
    if let rejection { result = .failure(rejection) }
    else if error != nil { result = .failure(OcfPackError.network) }
    else if !admitted { result = .failure(OcfPackError.response) }
    else if data.count != source.bytes { result = .failure(OcfPackError.length) }
    else if packSHA(data) != source.digest { result = .failure(OcfPackError.digest) }
    else { result = .success(data) }
    finished.signal()
  }
}

private struct OcfPackFiles {
  let root: URL
  private let fm = FileManager.default
  private var active: URL { root.appendingPathComponent(".milkdrop-active-v1", isDirectory: true) }
  init(root: URL) { self.root = root }

  func directory(_ url: URL) throws {
    let values = try url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
    try requirePack(values.isDirectory == true && values.isSymbolicLink == false)
  }
  func createRoot() throws {
    try fm.createDirectory(at: root, withIntermediateDirectories: true)
    try directory(root)
    var directory = root
    var options = URLResourceValues()
    options.isExcludedFromBackup = true
    try directory.setResourceValues(options)
  }
  func boundedRead(_ url: URL, maximum: Int) throws -> Data {
    let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
    guard values.isRegularFile == true, values.isSymbolicLink == false,
          let size = values.fileSize, size > 0, size <= maximum else { throw OcfPackError.invalid }
    let data = try Data(contentsOf: url)
    try requirePack(data.count == size)
    return data
  }
  func verify(_ at: URL) throws -> [String] {
    try directory(at)
    var names = [String]()
    let actualNames = try fm.contentsOfDirectory(atPath: at.path)
    try requirePack(Set(actualNames) == Set(["Milkdrop-Original", "textures", "Milkdrop-Original.zip", "textures.zip"]))
    for source in [OcfOriginalSource.presets, .textures] {
      let archive = try boundedRead(at.appendingPathComponent(source.archiveName), maximum: source.bytes)
      let expected = try OcfPinnedZip(archive, source: source).extract()
      let folder = at.appendingPathComponent(source.folder, isDirectory: true)
      try directory(folder)
      let present = try fm.contentsOfDirectory(atPath: folder.path)
      try requirePack(present.count == source.count && Set(present) == Set(expected.keys))
      for (name, bytes) in expected {
        let actual = try boundedRead(folder.appendingPathComponent(name), maximum: source.maxEntry)
        try requirePack(actual == bytes)
      }
      if source.folder == OcfOriginalSource.presets.folder { names = expected.keys.sorted() }
    }
    return names
  }
  func reopen() throws -> [String] {
    try createRoot()
    return fm.fileExists(atPath: active.path) ? try verify(active) : []
  }
  func install(progress: @escaping (Int) -> Void) throws -> [String] {
    try createRoot()
    if let existing = try? verify(active) { return existing }
    // Only private stages made by this feature. Validate type before cleanup.
    for child in try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey]) {
      if child.lastPathComponent.hasPrefix(".milkdrop-stage."), (try? directory(child)) != nil {
        try fm.removeItem(at: child)
      }
    }
    let stage = root.appendingPathComponent(".milkdrop-stage." + UUID().uuidString, isDirectory: true)
    try fm.createDirectory(at: stage, withIntermediateDirectories: false)
    defer { try? fm.removeItem(at: stage) }
    var base = 0
    for source in [OcfOriginalSource.presets, .textures] {
      let offset = base
      let archive = try packStage(source.folder + "-download") {
        try OcfPackDownload(source: source, progress: { progress(offset + $0) }).read()
      }
      let entries = try packStage(source.folder + "-extract") {
        try OcfPinnedZip(archive, source: source).extract()
      }
      let folder = stage.appendingPathComponent(source.folder, isDirectory: true)
      try fm.createDirectory(at: folder, withIntermediateDirectories: false)
      for (name, data) in entries {
        try data.write(to: folder.appendingPathComponent(name), options: .withoutOverwriting)
      }
      // Retain exact original archives in this excluded cache so cold offline
      // reopen proves each expanded member against the authoritative outer SHA.
      try archive.write(to: stage.appendingPathComponent(source.archiveName), options: .withoutOverwriting)
      base += source.bytes
    }
    let names = try packStage("expanded-cache-verify") { try verify(stage) }
    let old = root.appendingPathComponent(".milkdrop-old." + UUID().uuidString, isDirectory: true)
    let hadOld = fm.fileExists(atPath: active.path)
    if hadOld { try fm.moveItem(at: active, to: old) }
    do {
      try fm.moveItem(at: stage, to: active)
    } catch {
      if hadOld { try? fm.moveItem(at: old, to: active) }
      throw error
    }
    if hadOld { try? fm.removeItem(at: old) }
    return names
  }
  func remove() throws {
    try createRoot()
    if fm.fileExists(atPath: active.path) {
      try directory(active)
      try fm.removeItem(at: active)
    }
  }
  func resolve(_ name: String) -> (String, String)? {
    guard OcfOriginalSource.presets.validName(name) else { return nil }
    let file = active.appendingPathComponent("Milkdrop-Original").appendingPathComponent(name)
    let textures = active.appendingPathComponent("textures", isDirectory: true)
    return (file.path, textures.path)
  }
}

/// Main-thread status/history facade; worker owns download/extraction/reopen.
final class OcfOriginalPack {
  private let files: OcfPackFiles
  private let worker = DispatchQueue(label: "org.ocfproject.visualizer-pack", qos: .utility)
  private let settings: URL
  private var names = [String]()
  private var state = "working"
  private var progress = 0
  private var proofDownloadsStarted = 0
  private var proofFailure = "none"
  private var last: String?
  private var seconds: Int?
  private let rotations = [0, 30, 60, 120]
  init(root: URL) {
    files = OcfPackFiles(root: root)
    settings = root.appendingPathComponent("visualizer-state")
    worker.async { [weak self] in
      guard let self else { return }
      let reopened = Result { try self.files.reopen() }
      let preferences = (try? self.files.boundedRead(self.settings, maximum: 1024))
        .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
      DispatchQueue.main.async {
        self.last = preferences?["last"] as? String
        self.seconds = preferences?["seconds"] as? Int
        self.finish(reopened)
      }
    }
  }
  private func finish(_ result: Result<[String], Error>) {
    switch result {
    case .success(let values):
      proofFailure = "none"
      names = values
      state = values.isEmpty ? "missing" : "ready"
      progress = values.isEmpty ? 0 : OcfOriginalSource.total
    case .failure(let error):
      if let staged = error as? OcfPackStageError {
        proofFailure = staged.phase + ":" + staged.reason
      } else {
        proofFailure = "cache-operation:" + ((error as? OcfPackError)?.rawValue ?? "filesystem-or-parser")
      }
      names = []; state = "error"; progress = 0
    }
  }
  func status(canRemove: Bool) -> [String: Any] {
    ["state": state, "names": names, "completedBytes": progress,
     "totalBytes": OcfOriginalSource.total, "canRemove": canRemove && state == "ready",
     "proofDownloadsStarted": proofDownloadsStarted, "proofFailure": proofFailure,
     // A ready state comes only from exact archive and expanded byte verification.
     "proofPresetCount": state == "ready" ? names.count : 0,
     "proofTextureCount": state == "ready" ? OcfOriginalSource.textures.count : 0,
     "proofPresetPackSha": OcfOriginalSource.presets.digest,
     "proofTexturePackSha": OcfOriginalSource.textures.digest]
  }
  func download(accepted: Bool) -> Bool {
    guard accepted && state != "working" && state != "ready" else { return false }
    state = "working"; progress = 0; proofFailure = "none"
    proofDownloadsStarted += 1
    worker.async { [weak self] in
      guard let self else { return }
      let result = Result { try self.files.install { bytes in
        DispatchQueue.main.async { if self.state == "working" { self.progress = bytes } }
      } }
      DispatchQueue.main.async { self.finish(result) }
    }
    return true
  }
  func remove(canRemove: Bool) -> Bool {
    guard canRemove && state != "working" else { return false }
    names = []; state = "working"; progress = 0
    worker.async { [weak self] in
      guard let self else { return }
      let result: Result<[String], Error> = Result { try self.files.remove(); return [] }
      DispatchQueue.main.async { self.finish(result) }
    }
    return true
  }
  func resolve(_ name: String) -> (String, String)? {
    guard state == "ready", names.contains(name) else { return nil }
    return files.resolve(name)
  }
  // Simulator diagnostic: index in the verified public catalog, never a path.
  func proofOrdinal(_ name: String) -> Int? { names.firstIndex(of: name) }
  func lastOriginal() -> String? { last.flatMap { names.contains($0) ? $0 : nil } }
  func rotation() -> Int? { seconds.flatMap { rotations.contains($0) ? $0 : nil } }
  func remember(_ name: String) {
    guard names.contains(name) else { return }
    last = name; persist()
  }
  func remember(_ value: Int) {
    guard rotations.contains(value) else { return }
    seconds = value; persist()
  }
  private func persist() {
    var value = [String: Any]()
    value["last"] = last; value["seconds"] = seconds
    let snapshot = value
    worker.async { [weak self] in
      guard let self else { return }
      do {
        try self.files.createRoot()
        let data = try JSONSerialization.data(withJSONObject: snapshot, options: [.sortedKeys])
        try data.write(to: self.settings, options: .atomic)
      } catch {}
    }
  }
}
