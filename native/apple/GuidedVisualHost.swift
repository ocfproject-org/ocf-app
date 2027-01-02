// SPDX-License-Identifier: Apache-2.0
import Foundation
import CryptoKit
import CoreGraphics
import WebKit
#if os(iOS)
import Flutter
import UIKit
#elseif os(macOS)
import FlutterMacOS
import AppKit
#endif

// Only the disposable, exact-source Apple qualification preparer may replace
// this binding. Ordinary unmarked packages register no detailed factories.
private let guidedAppleQualification = false
// Independent host-proof-only mark: never set for any distributed package.
private let guidedAppleHostProof = false
// Distinct installed delivery binding. No normal candidate is admitted by a
// host-proof mark or a qualification mark alone on the production identity.
private let guidedAppleDelivery: (bundle: String, version: String, build: String, purpose: String, digest: String)? = nil

private enum GuidedRuntime: String, CaseIterable {
    case model = "stillwater"
    case lightBox = "stillwater-light-box"
    case paths = "stillwater-paths"
    var type: String {
        switch self {
        case .model: return "org.ocfproject.ocf.labs/stillwater"
        case .lightBox: return "org.ocfproject.ocf.labs/light-and-box"
        case .paths: return "org.ocfproject.ocf.labs/paths"
        }
    }
    var url: URL { URL(string: "ocfguided-local://runtime/\(rawValue)/index.html")! }
    var hash: String {
        switch self {
        case .model: return "bce79192db737491b77523112fbd0dfc012daf08c12e7b47591a38f1d126a773"
        case .lightBox: return "4826431a67106b44db1de0187001afc1f6f6ed42fca7cc8549f390eaa9dbc952"
        case .paths: return "0ef8fbdf70c0021f4c28a32ed061848efcc1b02af9894229ab06a1b049ba65f4"
        }
    }
    func verifiedData() -> Data? {
        // The Flutter App framework is bundled, never a path provided by Dart.
        #if os(iOS)
        let base = "Frameworks/App.framework/flutter_assets"
        #else
        let base = "Contents/Frameworks/App.framework/Resources/flutter_assets"
        #endif
        let url = Bundle.main.bundleURL.appendingPathComponent("\(base)/assets/guided-apple/\(rawValue)/index.html").resolvingSymlinksInPath()
        let root = Bundle.main.bundleURL.resolvingSymlinksInPath().path + "/"
        guard url.path.hasPrefix(root), let v = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
              v.isRegularFile == true, let size = v.fileSize, (1...12*1024*1024).contains(size),
              let data = try? Data(contentsOf: url), data.count == size,
              SHA256.hash(data: data).map({String(format: "%02x", $0)}).joined() == hash else { return nil }
        return data
    }
    /// Hash-check the unchanged original before adding native presentation
    /// metadata. The bits containing the models/shaders are never rewritten.
    func document(_ data: Data, mode: String, locale: String) -> Data? {
        guard var html = String(data: data, encoding: .utf8), let head = html.range(of: "<head>"),
              GuidedVisualContract.locales.contains(locale) else { return nil }
        let language = locale == "zh" ? "zh-Hans" : locale
        // CSP precedes every script, with a second native request deny rule.
        let csp = "<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'none'; img-src data:; font-src data:; media-src 'none'; worker-src 'none'; object-src 'none'; frame-src 'none'; base-uri 'none'; form-action 'none'\">"
        html.insert(contentsOf: csp, at: head.upperBound)
        if let lang = html.range(of: "<html lang=\"en\">") { html.replaceSubrange(lang, with: "<html lang=\"\(language)\">") }
        let old: String, title: String
        switch self {
        case .model:
            old = "Stillwater · OCF model viewer"
            title = mode == "energyBar" ? (["es":"Aprende la barra de energía", "pt":"Aprenda a barra de energia", "fr":"Apprendre la barre d’énergie", "zh":"学习能量棒工具"][locale] ?? "Learn Energy Bar Tool") : (["es":"3D detallado", "pt":"3D detalhado", "fr":"3D détaillée", "zh":"精细 3D"][locale] ?? "Detailed 3D")
        case .lightBox:
            old = "Stillwater · Light and Box"
            title = mode == "trip" ? "Focus 15 → 21" : (["es":"Caja de conversión de energía · 3D", "pt":"Caixa de conversão de energia · 3D", "fr":"Boîte de conversion d’énergie · 3D", "zh":"能量转换盒 · 3D"][locale] ?? "Energy Conversion Box · 3D")
        case .paths: old = "Paths · OCF Labs"; title = "Paths · OCF"
        }
        guard let range = html.range(of: "<title>\(old)</title>") else { return nil }
        html.replaceSubrange(range, with: "<title>\(title)</title>")
        return Data(html.utf8)
    }
}

// Compile once per process; never load even the immutable document if the
// native request-deny rules cannot be installed. This does not weaken the
// document's CSP or the scheme/navigation boundary.
private final class GuidedOfflineRules {
    static let shared = GuidedOfflineRules()
    private var rule: WKContentRuleList?, attempted = false, loading = false
    private var waiting: [(WKContentRuleList?) -> Void] = []
    func load(_ completion: @escaping (WKContentRuleList?) -> Void) {
        if attempted { completion(rule); return }
        waiting.append(completion); if loading { return }; loading = true
        // WebKit content-extension filters reject regex disjunction. Keep
        // the same six denied schemes in separate anchored block rules.
        let encoded = #"[{"trigger":{"url-filter":"^http:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^https:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^ftp:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^file:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^ws:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^wss:"},"action":{"type":"block"}}]"#
        WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "OCF-Guided-Offline-v2", encodedContentRuleList: encoded) { [weak self] list, error in
            DispatchQueue.main.async {
                guard let self = self else { return }; self.attempted = true; self.loading = false
                self.rule = error == nil ? list : nil
                if guidedAppleHostProof { NSLog("OCF_GUIDED_PROOF offline-rules %@ code=%ld", self.rule == nil ? "unavailable" : "ready", (error as NSError?)?.code ?? 0) }
                let callbacks = self.waiting; self.waiting.removeAll(); callbacks.forEach { $0(self.rule) }
            }
        }
    }
}

private final class GuidedOfflineScheme: NSObject, WKURLSchemeHandler {
    let url: URL; let data: Data
    private(set) var proofState = "not-seen"
    init(url: URL, data: Data) { self.url = url; self.data = data }
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        // Exact single immutable document, no files or forward proxy.
        guard task.request.url == url, task.request.httpMethod == "GET" else {
            if guidedAppleHostProof && proofState != "served" { proofState = "denied" }
            task.didFailWithError(URLError(.unsupportedURL)); return
        }
        if guidedAppleHostProof { proofState = "accepted"; NSLog("OCF_GUIDED_PROOF scheme accepted") }
        task.didReceive(URLResponse(url: url, mimeType: "text/html", expectedContentLength: data.count, textEncodingName: "utf-8"))
        task.didReceive(data); task.didFinish()
        if guidedAppleHostProof { proofState = "served"; NSLog("OCF_GUIDED_PROOF scheme served") }
    }
    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {
        if guidedAppleHostProof && proofState != "served" { proofState = "stopped" }
    }
}
private final class GuidedWebView: WKWebView {
    var session: GuidedAppleSession?
    var offlineScheme: GuidedOfflineScheme?
    var hasPositiveBounds: Bool {
        bounds.width.isFinite && bounds.height.isFinite && bounds.width > 0 && bounds.height > 0
    }
    #if os(iOS)
    override func didMoveToWindow() { super.didMoveToWindow(); session?.presentationChanged() }
    override func layoutSubviews() { super.layoutSubviews(); session?.presentationChanged() }
    #else
    override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); session?.presentationChanged() }
    override func layout() { super.layout(); session?.presentationChanged() }
    #endif
}

/// One private design filename, same closed schema as Android. No external
/// path selection crosses Flutter or JavaScript. Existing local state remains
/// private to the installed ordinary app and is never read from Labs.
private struct GuidedPrivateDesign {
    let root: () throws -> URL
    func file() throws -> URL {
        var dir = try root().appendingPathComponent("guided-native-private", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) { try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700]) }
        let attrs = try dir.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]); guard attrs.isDirectory == true && attrs.isSymbolicLink == false else { throw CocoaError(.fileReadUnknown) }
        var backup = URLResourceValues(); backup.isExcludedFromBackup = true; try dir.setResourceValues(backup)
        let file = dir.appendingPathComponent("stillwater-light-box-v1.json")
        if FileManager.default.fileExists(atPath: file.path) {
            let attrs = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]); guard attrs.isRegularFile == true && attrs.isSymbolicLink == false else { throw CocoaError(.fileReadUnknown) }
        }
        return file
    }
    func read() throws -> String? {
        let f = try file(); if !FileManager.default.fileExists(atPath: f.path) { return nil }
        let data = try GuidedVisualDocumentData.read(f, limit: GuidedVisualContract.designLimit)
        return GuidedVisualDocumentData.design(String(data: data, encoding: .utf8))
    }
    func write(_ raw: String) throws {
        guard let valid = GuidedVisualDocumentData.design(raw) else { throw CocoaError(.fileWriteUnknown) }
        try Data(valid.utf8).write(to: file(), options: .atomic)
    }
}
private final class GuidedAppleSession: NSObject, WKNavigationDelegate, WKUIDelegate {
    private let kind: GuidedRuntime, mode: String, locale: String
    private let channel: FlutterMethodChannel, documents: GuidedVisualDocuments, design: GuidedPrivateDesign
    private weak var web: GuidedWebView?
    private var closed = false, failed = false, ready = false, loaded = false, suspended = false, hidden = false
    // Fixed proof-only observations; never a product capability or recovery.
    private var proofStage = "created", proofFailure = "none", proofDomain = "none", proofCode = 0
    private var proofAttachedAtNavigation = false, proofBoundsAtNavigation = false, proofNavigationReturned = false
    private var rulesReady = false, navigationScheduled = false
    private var proofAction = "not-seen", proofResponse = "not-seen", proofFinish = "not-seen", proofInit = "not-run"
    private var proofActionFrame = "not-seen", proofActionURL = "not-seen", proofResponseFrame = "not-seen", proofResponseURL = "not-seen", proofFinishURL = "not-seen"
    private func proofMark(_ stage: String) {
        if guidedAppleHostProof { proofStage = stage; NSLog("OCF_GUIDED_PROOF stage=%@", stage) }
    }
    private func proofError(_ error: Error) {
        guard guidedAppleHostProof else { return }
        let value = error as NSError
        proofDomain = value.domain == "WKErrorDomain" ? "webkit" : value.domain == NSURLErrorDomain ? "url" : "other"
        proofCode = proofDomain != "other" && (-100000...100000).contains(value.code) ? value.code : 0
    }
    private var loadingDeadline: DispatchWorkItem?, poll: Timer?, pendingOperation: FlutterResult?, operation = false, pickerActive = false
    private var loadingWindow: GuidedVisualLoadWindow?, deadlineGeneration = 0
    private var monotonicNow: TimeInterval { ProcessInfo.processInfo.systemUptime }
    private func scheduleLoadDeadline() {
        guard let window = loadingWindow, window.active, !closed, !failed else { return }
        loadingDeadline?.cancel(); deadlineGeneration += 1
        let generation = deadlineGeneration
        let deadline = DispatchWorkItem { [weak self] in
            guard let self = self, !self.closed, !self.failed, self.deadlineGeneration == generation,
                  let current = self.loadingWindow, current.active else { return }
            if current.expired(at: self.monotonicNow) { self.unavailable(current.failureReason) }
            else { self.scheduleLoadDeadline() } // Same absolute bound if dispatched early.
        }
        loadingDeadline = deadline
        DispatchQueue.main.asyncAfter(deadline: .now()+max(0, window.deadline-monotonicNow), execute: deadline)
    }
    private func stopLoadDeadline() {
        loadingDeadline?.cancel(); loadingDeadline = nil; deadlineGeneration += 1
        loadingWindow?.stop()
    }
    private var ownsDocumentPicker = false
    private var initialPath: (GuidedVisualContract.Object, String, Double)?
    private var observer: NSObjectProtocol?
    private let io = DispatchQueue(label: "org.ocfproject.ocf.guided-design", qos: .userInitiated)
    private let chunkSize = 24576
    init(kind: GuidedRuntime, mode: String, locale: String, path: (GuidedVisualContract.Object, String, Double)?, id: Int64,
         messenger: FlutterBinaryMessenger, documents: GuidedVisualDocuments, design: GuidedPrivateDesign) {
        self.kind = kind; self.mode = mode; self.locale = locale; initialPath = path
        self.documents = documents; self.design = design
        channel = FlutterMethodChannel(name: "\(kind.type)/\(id)", binaryMessenger: messenger)
        super.init()
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self = self else {
                if guidedAppleHostProof && call.method == "qualificationReadyWitness" && call.arguments == nil {
                    result(["stage":"session-released"])
                } else { result(FlutterError(code: "guided_unavailable", message: nil, details: nil)) }
                return
            }
            self.handle(call, result)
        }
    }
    func begin(_ web: GuidedWebView) {
        self.web = web; web.navigationDelegate = self; web.uiDelegate = self
        proofMark("waiting-rules")
        loadingWindow = GuidedVisualLoadWindow(now: monotonicNow)
        scheduleLoadDeadline()
        // Fail closed unless a WebKit rule blocks external network and file
        // requests independently of the document CSP and navigation delegate.
        GuidedOfflineRules.shared.load { [weak self, weak web] list in
            guard let self = self, let web = web, !self.closed, !self.failed else { return }
            guard let list = list else { self.unavailable("rules-missing"); return }
            guard let window = self.loadingWindow, !window.expired(at: self.monotonicNow) else { self.unavailable("presentation-deadline"); return }
            web.configuration.userContentController.add(list)
            self.rulesReady = true
            self.proofMark("waiting-presentation")
            self.presentationChanged()
        }
        #if os(iOS)
        let background = UIApplication.didEnterBackgroundNotification
        #else
        let background = NSApplication.didHideNotification
        #endif
        observer = NotificationCenter.default.addObserver(forName: background, object: nil, queue: .main) { [weak self] _ in self?.setSuspended(true) }
    }
    // A Flutter platform-view factory returns a zero-frame view before it is
    // composed into a window. In particular, cached rule compilation can call
    // back synchronously while the view is still detached. Wait for real
    // composition and begin once on the next main runloop, not in the factory.
    func presentationChanged() {
        guard !closed, !failed, rulesReady, !navigationScheduled,
              loadingWindow?.phase == .presentation,
              let web = web, web.window != nil, web.hasPositiveBounds else { return }
        navigationScheduled = true
        DispatchQueue.main.async { [weak self, weak web] in
            guard let self = self else { return }
            self.navigationScheduled = false
            guard let web = web, !self.closed, !self.failed,
                  var window = self.loadingWindow, window.phase == .presentation else { return }
            let now = self.monotonicNow
            if window.expired(at: now) { self.unavailable(window.failureReason); return }
            let attached = web.window != nil, positiveBounds = web.hasPositiveBounds
            guard window.startNavigation(at: now, rulesReady: self.rulesReady, attached: attached, positiveBounds: positiveBounds) else { return }
            self.loadingWindow = window; self.scheduleLoadDeadline()
            if guidedAppleHostProof {
                self.proofAttachedAtNavigation = attached; self.proofBoundsAtNavigation = positiveBounds
            }
            self.proofMark("starting-navigation")
            let navigation = web.load(URLRequest(url: self.kind.url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10))
            if guidedAppleHostProof {
                self.proofNavigationReturned = navigation != nil
                NSLog("OCF_GUIDED_PROOF load attachment=%@ bounds=%@ navigation=%@", attached ? "yes" : "no", positiveBounds ? "positive" : "empty", navigation == nil ? "none" : "issued")
            }
            if navigation == nil { self.unavailable("navigation-not-issued") }
        }
    }
    deinit { cleanup() }
    private func cleanup() {
        if closed { return }; closed = true
        channel.setMethodCallHandler(nil); stopLoadDeadline(); poll?.invalidate(); poll = nil
        if let observer = observer { NotificationCenter.default.removeObserver(observer) }; observer = nil
        if ownsDocumentPicker { ownsDocumentPicker = false; documents.cancel() }; pickerActive = false
        let cb = pendingOperation; pendingOperation = nil; cb?(false)
        web?.stopLoading(); web?.navigationDelegate = nil; web?.uiDelegate = nil
    }
    private func unavailable(_ reason: String = "other", error: Error? = nil) {
        guard !closed, !failed else { return }
        if guidedAppleHostProof { proofFailure = reason; if let error = error { proofError(error) } }
        failed = true; loaded = false; ready = false; stopLoadDeadline(); poll?.invalidate()
        if ownsDocumentPicker { ownsDocumentPicker = false; documents.cancel() }; pickerActive = false
        let cb = pendingOperation; pendingOperation = nil; cb?(false)
        web?.stopLoading(); channel.invokeMethod("unavailable", arguments: nil)
    }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // Only native's first main-frame navigation is admitted; no reload,
        // click, redirect, popup, subframe or other scheme is permitted.
        let allowed = !loaded && !closed && !failed && action.targetFrame?.isMainFrame == true && action.request.url == kind.url
        if guidedAppleHostProof && !loaded && !failed {
            proofAction = allowed ? "allowed" : "denied"
            proofActionFrame = action.targetFrame == nil ? "none" : action.targetFrame?.isMainFrame == true ? "main" : "subframe"
            proofActionURL = action.request.url == kind.url ? "match" : "mismatch"
        }
        if allowed, let window = loadingWindow, window.expired(at: monotonicNow) {
            decisionHandler(.cancel); unavailable(window.failureReason); return
        }
        decisionHandler(allowed ? .allow : .cancel)
    }
    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let allowed = !loaded && response.isForMainFrame && response.response.url == kind.url
        if guidedAppleHostProof && !loaded && !failed {
            proofResponse = allowed ? "allowed" : "denied"
            proofResponseFrame = response.isForMainFrame ? "main" : "subframe"
            proofResponseURL = response.response.url == kind.url ? "match" : "mismatch"
        }
        // A single exact accepted main-frame response is real progress, not
        // readiness. Keep the existing origin policy and fail expired work.
        if allowed && !closed && !failed, var window = loadingWindow {
            let now = monotonicNow
            if window.expired(at: now) {
                decisionHandler(.cancel); unavailable(window.failureReason); return
            }
            if window.acceptResponse(at: now) {
                loadingWindow = window; proofMark("response-accepted"); scheduleLoadDeadline()
            }
        }
        decisionHandler(allowed ? .allow : .cancel)
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { unavailable("navigation-failed", error: error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { unavailable("provisional-failed", error: error) }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { unavailable("web-process-terminated") }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? { nil }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let allowed = webView.url == kind.url && !closed && !failed && !loaded
        if guidedAppleHostProof && !closed && !failed && !loaded {
            proofFinish = allowed ? "accepted" : "ignored"
            proofFinishURL = webView.url == kind.url ? "match" : "mismatch"
        }
        guard allowed else { return }
        guard var window = loadingWindow else { unavailable("other"); return }
        guard window.beginInitialization(at: monotonicNow) else { unavailable(window.failureReason); return }
        loadingWindow = window; loaded = true; scheduleLoadDeadline()
        proofMark("document-finished")
        let script: String
        switch kind {
        case .model:
            // The immutable model viewer supports EN/ES/PT/FR. Native accessible
            // title is localized for zh too; never assert missing renderer copy.
            let internalLocale = locale == "zh" ? "en" : locale
            guard let lang = GuidedVisualContract.quote(internalLocale) else { unavailable("initialization-args"); return }
            script = "(()=>{if(!window.OCF)return false;const brand=document.querySelector('header .brand');if(brand)brand.style.setProperty('display','none','important');window.OCF.locale(\(lang));" + (mode == "energyBar" ? "window.OCF.energyBarMode();" : "") + "return true})()"
        case .lightBox:
            guard let m = GuidedVisualContract.quote(mode), let l = GuidedVisualContract.quote(locale) else { unavailable("initialization-args"); return }
            script = "Boolean(window.OCFLightBox && window.OCFLightBox.init(\(m),\(l)))"
        case .paths:
            guard let (map, slot, seconds) = initialPath, let encoded = packed(map), let s = GuidedVisualContract.quote(slot) else { unavailable("initialization-args"); return }
            initialPath = nil
            script = "Boolean(window.OCFPathsHost && window.OCFPathsHost.init(\(encoded),\(s),\(seconds)))"
        }
        proofMark("initializing")
        eval(script, proofInitialization: true) { [weak self] value in
            guard let self = self, !self.closed else { return }
            guard GuidedVisualContract.bool(value) == true else { self.unavailable("initialization-rejected"); return }
            guard var window = self.loadingWindow else { self.unavailable("other"); return }
            guard window.acceptInitialization(at: self.monotonicNow) else { self.unavailable(window.failureReason); return }
            self.loadingWindow = window; self.loadingDeadline?.cancel(); self.loadingDeadline = nil; self.deadlineGeneration += 1
            self.ready = true; self.proofMark("native-ready")
            if self.suspended { self.pause { _ in } }
            if self.kind == .lightBox && self.mode == "box" {
                self.poll = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.pollBox() }
            }
        }
    }
    private func eval(_ script: String, proofInitialization: Bool = false, _ callback: @escaping (Any?) -> Void = {_ in}) {
        guard !closed, !failed, loaded, let web = web else { callback(nil); return }
        web.evaluateJavaScript(script) { [weak self] value, error in
            guard let self = self, !self.closed, !self.failed else { callback(nil); return }
            if guidedAppleHostProof && proofInitialization {
                self.proofInit = error != nil ? "error" : GuidedVisualContract.bool(value) == true ? "true" : "false-or-nonboolean"
                if let error = error { self.proofError(error) }
            }
            callback(error == nil ? value : nil)
        }
    }
    private func packed(_ o: GuidedVisualContract.Object) -> String? {
        guard let raw = GuidedVisualContract.canonical(o), let literal = GuidedVisualContract.quote(raw) else { return nil }
        return "JSON.parse(\(literal))"
    }
    private func invalid(_ result: FlutterResult) { result(FlutterError(code: "invalid_guided_data", message: nil, details: nil)) }
    private var objectName: String { kind == .model ? "OCF" : kind == .lightBox ? "OCFLightBox" : "OCFPathsHost" }
    private func command(_ method: String, _ args: String = "", result: @escaping FlutterResult) {
        guard ready else { result(false); return }
        eval("Boolean(window.\(objectName).\(method)(\(args)))") { result(GuidedVisualContract.bool($0) == true) }
    }
    private func pause(_ completion: @escaping (Any?) -> Void) {
        let script = kind == .model ? "window.OCF && window.OCF.set({play:false})" : "window.\(objectName) && window.\(objectName).pause()"
        eval(script, completion)
    }
    private func setSuspended(_ value: Bool) {
        suspended = value
        if value { pause { _ in } }
        web?.isHidden = hidden || suspended
    }
    private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
        if call.method == "dispose" { result(nil); pause { [weak self] _ in self?.cleanup() }; return }
        if guidedAppleHostProof && call.method == "qualificationReadyWitness" && call.arguments == nil {
            // Readable after failure, but cannot revive the view or admit any command.
            let witness: [String: Any] = ["runtime":kind.rawValue, "stage":proofStage, "failure":proofFailure,
                    "domain":proofDomain, "code":proofCode, "action":proofAction, "response":proofResponse, "finish":proofFinish,
                    "actionFrame":proofActionFrame, "actionURL":proofActionURL, "responseFrame":proofResponseFrame, "responseURL":proofResponseURL, "finishURL":proofFinishURL,
                    "init":proofInit, "closed":closed, "failed":failed, "loaded":loaded, "ready":ready,
                    "positiveBounds":web?.hasPositiveBounds == true,
                    "attachedAtNavigation":proofAttachedAtNavigation, "boundsAtNavigation":proofBoundsAtNavigation,
                    "navigationReturned":proofNavigationReturned, "scheme":web?.offlineScheme?.proofState ?? "not-seen"]
            result(witness); return
        }
        guard !closed, !failed else { result(FlutterError(code: "guided_unavailable", message: nil, details: nil)); return }
        switch call.method {
        case "qualificationPixelWitness":
            guard guidedAppleHostProof, ready, !suspended, !hidden, call.arguments == nil else { result(FlutterMethodNotImplemented); return }
            pixelWitness(result); return
        case "qualificationDesignDigest":
            guard guidedAppleHostProof, kind == .lightBox, mode == "box", ready, !operation, call.arguments == nil else { result(FlutterMethodNotImplemented); return }
            snapshot { raw in
                guard let raw = raw, let validated = GuidedVisualDocumentData.design(raw) else { result(nil); return }
                result(SHA256.hash(data: Data(validated.utf8)).map({String(format:"%02x", $0)}).joined())
            }; return
        case "ready":
            guard ready else { result(false); return }
            let expr = kind == .model ? "Boolean(window.OCF && window.OCF.status().ready\(mode == "energyBar" ? " && window.OCF.status().energyBar" : ""))" : kind == .paths ? "Boolean(window.OCFPathsHost.ready())" : "Boolean(window.OCFLightBox.status().ready)"
            eval(expr) { result(GuidedVisualContract.bool($0) == true) }; return
        case "suspend": setSuspended(true); result(kind == .model ? nil : true); return
        case "resume": setSuspended(false); result(kind == .model ? nil : true); return
        case "pause": pause { [weak self] _ in result(self?.kind == .model ? nil : true) }; return
        default: break
        }
        switch kind {
        case .model: modelCall(call, result)
        case .lightBox: boxCall(call, result)
        case .paths: pathsCall(call, result)
        }
    }
    /// Serial qualification only: take an actual WKWebView snapshot of the
    /// central detailed scene, not a Dart mock or source image. Return only
    /// bounded pixel evidence, never image bytes. No proof capability exists
    /// in normal marked or unmarked app builds.
    private func pixelWitness(_ result: @escaping FlutterResult) {
        guard guidedAppleHostProof, let web = web, web.bounds.width >= 32, web.bounds.height >= 32 else { result(nil); return }
        let sample = WKSnapshotConfiguration(); sample.rect = web.bounds.insetBy(dx: web.bounds.width * 0.22, dy: web.bounds.height * 0.22)
        sample.snapshotWidth = 192; sample.afterScreenUpdates = true
        web.takeSnapshot(with: sample) { [weak self] image, error in
            guard let self = self, !self.closed, !self.failed, error == nil, let image = image else { result(nil); return }
            #if os(iOS)
            let cg = image.cgImage
            #else
            var rect = CGRect(origin: .zero, size: image.size)
            let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
            #endif
            guard let cg = cg, cg.width >= 16, cg.height >= 16,
                  let ctx = CGContext(data: nil, width: 96, height: 96, bitsPerComponent: 8, bytesPerRow: 96*4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { result(nil); return }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 96, height: 96))
            guard let pointer = ctx.data else { result(nil); return }
            let data = Data(bytes: pointer, count: 96*96*4); let bytes = [UInt8](data)
            var colors = Set<Int>(), nonDark = 0, opaque = 0
            for i in stride(from: 0, to: bytes.count, by: 4) {
                let r = Int(bytes[i]), g = Int(bytes[i+1]), b = Int(bytes[i+2]), a = Int(bytes[i+3]); if a > 240 { opaque += 1 }
                if max(r,max(g,b)) > 24 { nonDark += 1 }
                colors.insert((r/8)*1024 + (g/8)*32 + b/8)
            }
            result(["runtime":self.kind.rawValue,"width":cg.width,"height":cg.height,"colors":colors.count,"nonDark":nonDark,"opaque":opaque,
                    "sha256":SHA256.hash(data:data).map({String(format:"%02x",$0)}).joined()])
        }
    }

    private func modelCall(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
        switch call.method {
        case "appearance", "frame":
            guard var obj = GuidedVisualContract.stillwater(call.arguments, frame: call.method == "frame") else { invalid(result); return }
            if call.method == "frame", suspended || hidden, obj["playing"] != nil { obj["playing"] = false }
            guard ready, let data = packed(obj) else { result(false); return }
            let method = call.method == "frame" ? "frame" : "set"
            eval("(()=>{if(!window.OCF||!window.OCF.status().ready)return false;window.OCF.\(method)(\(data));return true})()") { result(GuidedVisualContract.bool($0) == true) }
        case "presentationFullscreen":
            guard let enabled = GuidedVisualContract.bool(call.arguments) else { invalid(result); return }
            guard ready else { result(false); return }
            let css = "header,aside,.toolbar,#ebLesson > :not(#ebCue):not(#ebCaption){display:none!important} main{display:block!important;min-height:100dvh!important} section{height:100dvh!important} #stage{min-height:0!important;flex:1!important} #ebLesson:not([hidden]){padding:8px!important;max-height:30dvh!important;overflow:auto!important}"
            guard let quoted = GuidedVisualContract.quote(css) else { result(false); return }
            eval("(()=>{const id='ocf-native-presentation';let style=document.getElementById(id);if(\(enabled)){if(!style){style=document.createElement('style');style.id=id;style.textContent=\(quoted);document.head.appendChild(style);}}else if(style){style.remove()}return true})()") { result(GuidedVisualContract.bool($0) == true) }
        case "lessonPosition":
            guard mode == "energyBar", let n = GuidedVisualContract.number(call.arguments, 0, 3600000) else { invalid(result); return }
            command("lessonPosition", String(n), result: result)
        case "lessonReducedMotion", "lessonGuided":
            guard mode == "energyBar", let b = GuidedVisualContract.bool(call.arguments) else { invalid(result); return }
            command(call.method == "lessonGuided" ? "lessonGuided" : "lessonReducedMotion", String(b), result: result)
        case "lessonOptions", "lessonTiming":
            guard mode == "energyBar", let o = call.method == "lessonOptions" ? GuidedVisualContract.lessonOptions(call.arguments) : GuidedVisualContract.lessonTiming(call.arguments), let data = packed(o) else { invalid(result); return }
            command(call.method == "lessonOptions" ? "lessonOptions" : "lessonTiming", data, result: result)
        case "snapshot", "status":
            guard ready else { result(nil); return }
            let method = call.method == "snapshot" ? "snapshot" : "status"
            eval("JSON.stringify(window.OCF.\(method)())") { value in
                let text = value as? String; result(text.flatMap {$0.utf8.count <= 65536 ? $0 : nil})
            }
        case "hide":
            guard let b = GuidedVisualContract.bool(call.arguments) else { invalid(result); return }
            hidden = b; if b { pause { _ in } }; web?.isHidden = hidden || suspended; result(nil)
        case "manual": eval("window.OCF && window.OCF.manual()"); result(nil)
        default: result(FlutterMethodNotImplemented)
        }
    }
    private func pathsCall(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
        switch call.method {
        case "setMap":
            guard let o = GuidedVisualContract.pathsMap(call.arguments), let data = packed(o) else { invalid(result); return }
            command("setMap", data, result: result)
        case "sync":
            guard let (slot, seconds, running) = GuidedVisualContract.pathsFrame(call.arguments), let s = GuidedVisualContract.quote(slot) else { invalid(result); return }
            command("sync", "\(s),\(seconds),\(running && !suspended)", result: result)
        case "state":
            guard ready else { result(nil); return }; eval("JSON.stringify(window.OCFPathsHost.state())") { value in
                result((value as? String).flatMap {$0.utf8.count <= 4096 ? $0 : nil})
            }
        case "resetCamera": command("resetCamera", result: result)
        default: result(FlutterMethodNotImplemented)
        }
    }
    private func boxCall(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
        switch call.method {
        case "status":
            guard ready else { result(nil); return }
            eval("JSON.stringify(window.OCFLightBox.status())") { [weak self] value in
                guard var o = GuidedVisualContract.object(value, limit: 65536) else { result(nil); return }
                o["pickerActive"] = self?.pickerActive == true; result(GuidedVisualContract.canonical(o))
            }
        case "duration", "position":
            guard let n = GuidedVisualContract.number(call.arguments, call.method == "duration" ? 15 : 0, 3600) else { invalid(result); return }
            command(call.method == "duration" ? "duration" : "position", String(n), result: result)
        case "loop", "motion", "presentationFullscreen":
            guard let b = GuidedVisualContract.bool(call.arguments) else { invalid(result); return }
            let method = call.method == "loop" ? "loop" : call.method == "motion" ? "motion" : "presentationFullscreen"
            command(method, String(b), result: result)
        case "step":
            guard let n = GuidedVisualContract.int(call.arguments, -1, 1), n != 0 else { invalid(result); return }
            command("step", String(n), result: result)
        case "focus":
            guard let args = call.arguments as? GuidedVisualContract.Object, GuidedVisualContract.keys(args, ["level", "progress"]),
                  let level = GuidedVisualContract.int(args["level"], 15, 21), let progress = GuidedVisualContract.number(args["progress"], 0, 1) else { invalid(result); return }
            command("focus", "\(level),\(progress)", result: result)
        case "play":
            if suspended || operation { result(false) } else { command("play", result: result) }
        case "resetCamera": command("resetCamera", result: result)
        case "saveDesignAndWait", "restoreDesignAndWait":
            guard !operation, pendingOperation == nil else { result(false); return }; pendingOperation = result
            if !operate(call.method == "saveDesignAndWait" ? "save" : "restore") { pendingOperation = nil; result(false) }
        case "saveDesign", "restoreDesign", "exportDesign", "importDesign":
            let method = call.method == "saveDesign" ? "save" : call.method == "restoreDesign" ? "restore" : call.method == "exportDesign" ? "export" : "import"
            result(operate(method))
        default: result(FlutterMethodNotImplemented)
        }
    }
    private var polling = false
    private func pollBox() {
        guard !polling, ready, !suspended, !operation, !closed, !failed else { return }
        polling = true
        eval("window.OCFLightBox.takeRequest()") { [weak self] raw in
            guard let self = self else { return }; self.polling = false
            if let value = raw as? String, ["texture", "picture", "save", "restore", "import", "export"].contains(value) { _ = self.operate(value) }
        }
    }
    private func active(_ value: Bool) { pickerActive = value; channel.invokeMethod("pickerActive", arguments: value) }
    private func finish(_ ok: Bool, _ message: String) {
        guard !closed, !failed else { return }; if pickerActive { active(false) }
        guard let m = GuidedVisualContract.quote(message) else { return }
        eval("window.OCFLightBox.operationDone(\(ok),\(m))") { [weak self] _ in
            guard let self = self else { return }; self.operation = false; let cb = self.pendingOperation; self.pendingOperation = nil; cb?(ok)
        }
    }
    private func background(_ work: @escaping () throws -> String?, _ complete: @escaping (String?) -> Void) {
        io.async { [weak self] in let value = try? work(); DispatchQueue.main.async { if let self = self, !self.closed, !self.failed { complete(value) } } }
    }
    private func operate(_ method: String) -> Bool {
        guard ready, mode == "box", !closed, !failed, !operation else { return false }
        operation = true; pause {_ in}; channel.invokeMethod("manual", arguments: nil)
        switch method {
        case "texture", "picture", "import":
            active(true); ownsDocumentPicker = true
            if !documents.choose(method == "import" ? "design" : method, completion: { [weak self] data in
                guard let self = self else { return }; self.ownsDocumentPicker = false; guard let data = data else { self.finish(false, "no_file"); return }
                self.receive(method == "import" ? "design" : method, data, method == "import" ? "design_imported" : "picture_loaded")
            }) { ownsDocumentPicker = false; finish(false, "picker_failed") }
        case "save", "export": snapshot { [weak self] raw in
            guard let self = self, let raw = raw else { self?.finish(false, "design_save_failed"); return }
            self.background({GuidedVisualDocumentData.design(raw)}) { [weak self] valid in
                guard let self = self, let valid = valid else { self?.finish(false, "design_unsupported"); return }
                if method == "save" {
                    let design = self.design; self.background({try design.write(valid); return "ok"}) { [weak self] value in self?.finish(value != nil, value != nil ? "private_saved" : "design_save_failed") }
                } else {
                    self.active(true); self.ownsDocumentPicker = true
                    if !self.documents.export("design", raw: valid, completion: { [weak self] value in
                        self?.ownsDocumentPicker = false; self?.finish(value != nil, value != nil ? "exported" : "no_export")
                    }) { self.ownsDocumentPicker = false; self.finish(false, "picker_failed") }
                }
            }
        }
        case "restore":
            let design = self.design; background({try design.read()}) { [weak self] value in
                guard let self = self, let value = value else { self?.finish(false, "no_private_design"); return }
                self.receive("design", value, "private_restored")
            }
        default: finish(false, "unsupported_operation"); return false
        }
        return true
    }
    private func snapshot(_ completion: @escaping (String?) -> Void) {
        eval("window.OCFLightBox.snapshotDesign()") { [weak self] raw in
            guard let self = self, let length = GuidedVisualContract.int(raw, 1, GuidedVisualContract.designLimit) else { self?.eval("window.OCFLightBox.clearSnapshot()"); completion(nil); return }
            var buffer = String()
            func next(_ offset: Int) {
                if offset == length { self.eval("window.OCFLightBox.clearSnapshot()"); completion(buffer); return }
                // The viewer's length and offsets are UTF-16. Keep each chunk
                // safely inside a scalar boundary: ask JS for one extra unit
                // if its final unit is a leading surrogate.
                let count = min(self.chunkSize, length-offset)
                let script = "(()=>{let s=window.OCFLightBox.designChunk(\(offset),\(count));if(typeof s!=='string')return null;let n=s.charCodeAt(s.length-1);if(n>=0xd800&&n<=0xdbff&&\(offset+count)<\(length))s=window.OCFLightBox.designChunk(\(offset),\(count+1));return s})()"
                self.eval(script) { value in
                    guard let chunk = value as? String, (count...count+1).contains(chunk.utf16.count), offset+chunk.utf16.count <= length else { self.eval("window.OCFLightBox.clearSnapshot()"); completion(nil); return }
                    buffer.append(chunk); next(offset+chunk.utf16.count)
                }
            }
            next(0)
        }
    }
    private func receive(_ kind: String, _ data: String, _ message: String) {
        guard let k = GuidedVisualContract.quote(kind), data.utf8.count <= GuidedVisualContract.designLimit else { finish(false, "load_failed"); return }
        eval("Boolean(window.OCFLightBox.receiveStart(\(k)))") { [weak self] value in
            guard let self = self, GuidedVisualContract.bool(value) == true else { self?.finish(false, "load_failed"); return }
            // Iterate Unicode scalars, not split UTF-16, and bound bridge data.
            var remaining = data.unicodeScalars[...]
            func next() {
                if remaining.isEmpty {
                    self.eval("Boolean(window.OCFLightBox.receiveFinish())") { value in
                        if GuidedVisualContract.bool(value) == true { self.awaitReceive(message, 0) } else { self.finish(false, "load_failed") }
                    }; return
                }
                let prefix = remaining.prefix(self.chunkSize / 2)
                var scalars = String.UnicodeScalarView(); scalars.append(contentsOf: prefix)
                let chunk = String(scalars); remaining = remaining[prefix.endIndex...]
                guard let q = GuidedVisualContract.quote(chunk) else { self.finish(false, "load_failed"); return }
                self.eval("Boolean(window.OCFLightBox.receiveChunk(\(q)))") { value in
                    if GuidedVisualContract.bool(value) == true { next() } else { self.finish(false, "load_failed") }
                }
            }
            next()
        }
    }
    private func awaitReceive(_ message: String, _ attempt: Int) {
        guard !closed, !failed else { return }
        eval("window.OCFLightBox.receiveResult()") { [weak self] raw in
            guard let self = self else { return }
            if raw as? String == "ok" { self.finish(true, message) }
            else if raw as? String == "pending", attempt < 240 { DispatchQueue.main.asyncAfter(deadline: .now()+0.25) { [weak self] in self?.awaitReceive(message, attempt+1) } }
            else { self.finish(false, "load_failed") }
        }
    }
}

private final class GuidedAppleFactory: NSObject, FlutterPlatformViewFactory {
    let kind: GuidedRuntime, messenger: FlutterBinaryMessenger, documents: GuidedVisualDocuments, design: GuidedPrivateDesign
    let raw: Data
    init(kind: GuidedRuntime, raw: Data, messenger: FlutterBinaryMessenger, documents: GuidedVisualDocuments, root: @escaping () throws -> URL) {
        self.kind = kind; self.raw = raw; self.messenger = messenger; self.documents = documents; design = GuidedPrivateDesign(root: root)
    }
    #if os(iOS)
    func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol { FlutterStandardMessageCodec.sharedInstance() }
    #else
    func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? { FlutterStandardMessageCodec.sharedInstance() }
    #endif
    private func make(_ id: Int64, _ args: Any?) -> GuidedWebView {
        let input = args as? GuidedVisualContract.Object ?? [:]
        let locale = input["locale"] as? String ?? "en"
        let mode = input["mode"] as? String ?? "model"
        var path: (GuidedVisualContract.Object, String, Double)?
        let valid: Bool
        switch kind {
        case .model: valid = Set(input.keys).isSubset(of: ["locale", "mode"]) && GuidedVisualContract.locales.contains(locale) && ["model", "energyBar"].contains(mode)
        case .lightBox: valid = GuidedVisualContract.keys(input, ["locale", "mode"]) && GuidedVisualContract.locales.contains(locale) && ["trip", "box"].contains(mode)
        case .paths:
            if GuidedVisualContract.keys(input, ["map", "slot", "seconds"]), let map = GuidedVisualContract.pathsMap(input["map"]),
               let slot = input["slot"] as? String, GuidedVisualContract.slots.contains(slot), let seconds = GuidedVisualContract.number(input["seconds"], 0, 1e7) { path = (map, slot, seconds) }
            valid = path != nil
        }
        let config = WKWebViewConfiguration(); config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.mediaTypesRequiringUserActionForPlayback = .all
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        guard valid, let data = kind.document(raw, mode: mode, locale: locale) else {
            let channel = FlutterMethodChannel(name: "\(kind.type)/\(id)", binaryMessenger: messenger)
            // No live JS or URL is loaded for invalid creation data. Dart's
            // readiness poll fails closed and displays the labelled fallback.
            channel.setMethodCallHandler { call, result in if call.method == "dispose" { channel.setMethodCallHandler(nil); result(nil) } else { result(FlutterError(code: "invalid_guided_view", message: nil, details: nil)) } }
            return GuidedWebView(frame: .zero, configuration: config)
        }
        let offlineScheme = GuidedOfflineScheme(url: kind.url, data: data)
        config.setURLSchemeHandler(offlineScheme, forURLScheme: "ocfguided-local")
        let web = GuidedWebView(frame: .zero, configuration: config)
        web.offlineScheme = offlineScheme
        #if os(iOS)
        web.isOpaque = false; web.backgroundColor = .black
        #endif
        let session = GuidedAppleSession(kind: kind, mode: mode, locale: locale, path: path, id: id, messenger: messenger, documents: documents, design: design)
        web.session = session; session.begin(web); return web
    }
    #if os(iOS)
    func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView { GuidedUIKitPlatformView(web: make(viewId, args)) }
    #else
    func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView { make(viewId, args) }
    #endif
}
#if os(iOS)
private final class GuidedUIKitPlatformView: NSObject, FlutterPlatformView {
    let web: WKWebView
    init(web: WKWebView) { self.web = web }
    func view() -> UIView { web }
}
#endif

/// Called only at engine registration. The capability response is bound to
/// actual bundled asset hashes and the ordinary app identity; no user data or
/// renderer commands cross this channel.
final class GuidedAppleRegistration {
    private let documents: GuidedVisualDocuments
    private var pathsChannel: FlutterMethodChannel?, capability: FlutterMethodChannel?
    private var proofRoot: URL?
    #if os(iOS)
    init(presenter: @escaping () -> UIViewController?) { documents = GuidedVisualDocuments(presenter: presenter) }
    #else
    init(window: NSWindow) { documents = GuidedVisualDocuments(window: window) }
    #endif
    func register(messenger: FlutterBinaryMessenger, root: @escaping () throws -> URL, factory registerFactory: (FlutterPlatformViewFactory, String) -> Void) {
        var assets = [GuidedRuntime: Data]()
        let identity = Bundle.main.bundleIdentifier ?? ""
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        var deliveryBinding: [String: String]?
        if let binding = guidedAppleDelivery,
           !guidedAppleHostProof, ["delivery", "owner-rehearsal"].contains(binding.purpose),
           identity == binding.bundle, version == binding.version,
           build == binding.build, ["org.ocfproject.ocf", "org.ocfproject.ocfPreview"].contains(identity) {
            deliveryBinding = ["digest": binding.digest, "purpose": binding.purpose]
        }
        let previewQualification = guidedAppleDelivery == nil && identity == "org.ocfproject.ocfPreview"
        if guidedAppleQualification && (previewQualification || deliveryBinding != nil) {
            for runtime in GuidedRuntime.allCases { if let raw = runtime.verifiedData() { assets[runtime] = raw } }
        }
        let available = assets.count == GuidedRuntime.allCases.count
        if guidedAppleHostProof { NSLog("OCF_GUIDED_PROOF assets count=%ld available=%@", assets.count, available ? "yes" : "no") }
        capability = FlutterMethodChannel(name: "org.ocfproject.ocf/guided-apple", binaryMessenger: messenger)
        capability?.setMethodCallHandler { call, result in
            if call.method == "available" && call.arguments == nil {
                if available { GuidedOfflineRules.shared.load { result($0 != nil) } } else { result(false) }
            } else if call.method == "deliveryBinding" && call.arguments == nil {
                result(available ? deliveryBinding : nil)
            } else { result(FlutterMethodNotImplemented) }
        }
        guard available else { return }
        let actualRoot: () throws -> URL
        if guidedAppleHostProof {
            // A host-proof build cannot read the listener's private box design,
            // even if somebody launches it with the ordinary bundle identity.
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent("ocf-guided-host-proof-\(UUID().uuidString)", isDirectory: true)
            actualRoot = { folder }
            do { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700]); proofRoot = folder }
            catch { capability?.setMethodCallHandler { _, result in result(false) }; return }
        } else { actualRoot = root }
        for (kind, raw) in assets { registerFactory(GuidedAppleFactory(kind: kind, raw: raw, messenger: messenger, documents: documents, root: actualRoot), kind.type) }
        pathsChannel = FlutterMethodChannel(name: "org.ocfproject.ocf.labs/paths-files", binaryMessenger: messenger)
        pathsChannel?.setMethodCallHandler { [weak self] call, result in
            guard let self = self else { result(FlutterError(code: "paths_picker_unavailable", message: nil, details: nil)); return }
            if call.method == "import", call.arguments == nil {
                if !self.documents.choose("paths", completion: { result($0) }) { result(FlutterError(code: "paths_picker_unavailable", message: nil, details: nil)) }
            } else if call.method == "export", let raw = call.arguments as? String, GuidedVisualContract.pathsDocument(raw) != nil {
                if !self.documents.export("paths", raw: raw, completion: { result($0 != nil) }) { result(FlutterError(code: "paths_picker_unavailable", message: nil, details: nil)) }
            } else { result(FlutterMethodNotImplemented) }
        }
    }
    deinit { pathsChannel?.setMethodCallHandler(nil); capability?.setMethodCallHandler(nil); documents.cancel(); if let proofRoot = proofRoot { try? FileManager.default.removeItem(at: proofRoot) } }
}
