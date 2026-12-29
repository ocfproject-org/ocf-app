// SPDX-License-Identifier: Apache-2.0
// Held native qualification. The existing silent timer is intentionally separate.
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import Foundation
import CryptoKit

struct TVGuidedPayload: Decodable {
    struct BufferRange: Decodable { let offset: Int; let count: Int }
    struct Material: Decodable {
        let baseColorFactor: [Double]
        let metallicFactor: Double
        let roughnessFactor: Double
    }
    struct Mesh: Decodable {
        let name: String
        let position: BufferRange
        let normal: BufferRange
        let color: BufferRange?
        let indices: BufferRange
        let material: Material
    }
    struct Point: Decodable { let kind: String; let position: [Double] }
    struct Frame: Decodable {
        let upBody: [Double]; let frontBody: [Double]; let leftBody: [Double]
        let fieldRadius: Double; let sphereRadius: Double; let loopSeconds: Double
    }
    struct Pose: Decodable {
        let glbSha: String; let bufferSha: String; let bufferBytes: Int
        let meshes: [Mesh]; let boundsMin: [Double]; let boundsMax: [Double]
        let sphereBound: Double; let frame: Frame; let points: [String: Point]
    }
    struct BoxGroup: Decodable {
        let id: String; let center: [Double]; let extent: [Double]; let rest: Double; let meshes: [Mesh]
    }
    struct BoxAsset: Decodable {
        let bufferSha: String; let bufferBytes: Int; let groups: [BoxGroup]
    }
    struct Box: Decodable {
        let box: BoxAsset; let tokens: BoxAsset; let labels: [String:[String:String]]; let defaultSymbols: [String]
        var symbols: [String] { tokens.groups.map(\.id) }
        func label(_ id: String, locale: String) -> String { labels[locale]?[id] ?? labels["en-US"]?[id] ?? id }
        func selection(_ saved: String) -> [String] {
            var seen=Set<String>()
            let chosen=saved.split(separator:",").map(String.init).filter { symbols.contains($0) && seen.insert($0).inserted }
            return chosen.isEmpty ? defaultSymbols : chosen
        }
    }
    struct Cue: Decodable {
        let scene: String; let phase: String; let startMs: Int; let endMs: Int
        func fraction(_ ms: Int) -> Double { Double(max(0, min(endMs-startMs, ms-startMs))) / Double(endMs-startMs) }
    }
    struct Record: Decodable {
        let assetId: String; let assetSha: String; let publicationManifestSha: String
        let sourceCueReceiptSha: String; let durationMs: Int; let cues: [Cue]
        func at(_ ms: Int) -> Cue? {
            guard ms >= 0, ms < durationMs else { return nil }
            return cues.first { $0.startMs <= ms && ms < $0.endMs }
        }
        func matches(_ offer: TVRecordingOffer) -> Bool {
            guard offer.duration.isFinite, offer.duration > 0, offer.duration <= 86400 else { return false }
            return assetId == offer.id && assetSha == offer.sha256 && publicationManifestSha == offer.manifestSHA256 && durationMs == Int((offer.duration * 1000).rounded())
        }
    }
    let schema: Int
    let source: String
    let catalogSha: String
    let poses: [String: Pose]
    let box: Box
    let cueRecords: [Record]

    static let manifestSHA = "ea6643001bbd755a04a543096feab6efe95d20d79c663a111e9d50a7556e95de"
    static func digest(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
    static func load(_ root: URL) -> TVGuidedPayload? {
        guard let data = try? Data(contentsOf: root.appendingPathComponent("Manifest.json")),
              data.count <= 256 * 1024, digest(data) == manifestSHA,
              let payload = try? JSONDecoder().decode(Self.self, from: data), payload.schema == 2,
              payload.source == "20f97a09b816f167647a574cba9b3d7e72f18d5f",
              Set(payload.poses.keys) == Set(["seated", "standing", "supine"]),
              payload.cueRecords.count == 60, payload.box.box.groups.count == 12, payload.box.tokens.groups.count == 13,
              Set(payload.box.symbols).count == 13,
              payload.boxBuffer("box",root:root) != nil, payload.boxBuffer("tokens",root:root) != nil,
              payload.poses.keys.allSatisfy({ payload.buffer($0, root: root) != nil }) else { return nil }
        return payload
    }
    static var bundleRoot: URL? { Bundle.main.resourceURL?.appendingPathComponent("GuidedNative", isDirectory: true) }
    static let available: TVGuidedPayload? = bundleRoot.flatMap { load($0) }
    func buffer(_ name: String, root: URL) -> Data? {
        guard let p = poses[name], let data = try? Data(contentsOf: root.appendingPathComponent(name + ".bin"), options: .mappedIfSafe),
              data.count == p.bufferBytes, digest(data) == p.bufferSha else { return nil }
        return data
    }
    func boxBuffer(_ name:String, root:URL) -> Data? {
        guard name=="box" || name=="tokens" else { return nil }
        let asset=name=="box" ? box.box : box.tokens
        guard let data=try? Data(contentsOf:root.appendingPathComponent(name+".bin"),options:.mappedIfSafe),
              data.count==asset.bufferBytes,digest(data)==asset.bufferSha else { return nil }
        return data
    }
        func reviewed(_ offer: TVRecordingOffer) -> Record? { cueRecords.first { $0.matches(offer) } }
}

/// The renderer consumes the *selected verified encoding's* real native clock.
/// An uncovered cue is not replaced with a guessed timed exercise.
struct TVGuidedSample: Equatable {
    enum Scene: Equatable { case body, energyBall, rebal, conversionBox, unsupported, gap }
    let scene: Scene
    let phase: String
    let extent: Double
    let rebalOverlay: Bool
    let motionSeconds: Double
    let regions: [String]
    static let gap = Self(scene: .gap, phase: "", extent: 0, rebalOverlay: false, motionSeconds: 0, regions: [])
    static let relaxationRegions: [String: [String]] = [
        "relax-face": ["body-brow", "body-left-temple", "body-right-temple"],
        "relax-jaw-neck": ["body-jaw", "body-neck"],
        "relax-shoulders": ["body-left-shoulder", "body-right-shoulder"],
        "relax-arms": ["body-left-upper-arm", "body-right-upper-arm", "body-left-forearm", "body-right-forearm", "body-left-palm", "body-right-palm"],
        "relax-chest": ["body-sternum", "body-heart", "body-left-lung", "body-right-lung"],
        "relax-abdomen-back": ["body-abdomen", "body-upper-spine", "body-mid-spine", "body-lower-spine"],
        "relax-hips-thighs": ["body-left-hip", "body-right-hip", "body-left-thigh", "body-right-thigh"],
        "relax-lower-legs-feet": ["body-left-calf", "body-right-calf", "body-left-foot", "body-right-foot"],
    ]
    static func at(_ track: TVGuidedPayload.Record, elapsed: Double, reducedMotion: Bool) -> Self {
        guard elapsed.isFinite, elapsed >= 0, elapsed < Double(track.durationMs)/1000 else { return .gap }
        let ms = Int((elapsed * 1000).rounded(.down))
        guard let cue = track.at(ms) else { return .gap }
        let f = cue.fraction(ms)
        switch cue.scene {
        case "settle", "relaxation":
            return Self(scene: .body, phase: cue.phase, extent: 0, rebalOverlay: false, motionSeconds: 0, regions: relaxationRegions[cue.phase] ?? [])
        case "conversionBox":
            return Self(scene:.conversionBox,phase:cue.phase,extent:f,rebalOverlay:false,motionSeconds:reducedMotion ? 0 : elapsed,regions:[])
        case "energyBall":
            // Same reviewed phase boundaries as GuidedBlockCue.ballPosition
            // and EnergyBallCycle; holds are not stretched across a sequence.
            let extent: Double; let overlay: Bool; let motion: Double
            switch cue.phase {
            case "heart", "optional-withdrawn": extent = 0; overlay = false; motion = 0
            case "expand": extent = 0.78 * f; overlay = false; motion = elapsed
            case "surround": extent = 0.78; overlay = false; motion = elapsed
            case "breath-expand": extent = 0.78 + 0.22 * f; overlay = false; motion = elapsed
            case "optional-expand": extent = f; overlay = false; motion = elapsed
            case "circulate", "optional-hold": extent = 1; overlay = true; motion = elapsed
            case "optional-withdraw": extent = 1 - f; overlay = true; motion = elapsed
            default: return .gap
            }
            return Self(scene: .energyBall, phase: cue.phase, extent: reducedMotion ? (extent >= 0.5 ? 1 : 0) : extent, rebalOverlay: overlay, motionSeconds: reducedMotion ? 0 : motion, regions: [])
        default:
            // Stillwater is not the conversion-box, resonant-tuning or Paths
            // renderer. Preserve source phase and report the missing adapter.
            return Self(scene: .unsupported, phase: cue.phase, extent: 0, rebalOverlay: false, motionSeconds: 0, regions: [])
        }
    }
}
/// Exact sequence(fraction) + guidedRecordingBoxPosition from the reviewed
/// light-box runtime. Symbol choice is local, never inferred from words.
struct TVGuidedBoxState {
    let openness: Double
    let progresses: [Double]
    static func clamp(_ n:Double)->Double { min(1,max(0,n)) }
    static func ease(_ n:Double)->Double { let t=clamp(n); return t*t*(3-2*t) }
    static func frame(phase:String,progress:Double,count:Int,reduced:Bool)->Self {
        let n=Double(count),f=clamp(progress),p:Double
        switch phase { case "open": p=f;case "place":p=1+n*f;case "close":p=n+1+1.5*f;default:p=0 }
        let extent=ease(p)*(1-ease(p-n-1.15))
        return Self(openness: reduced ? (extent>0.5 ? 1 : 0) : extent,
                    progresses:(0..<count).map{clamp(p-1-Double($0))})
    }
}

#endif
