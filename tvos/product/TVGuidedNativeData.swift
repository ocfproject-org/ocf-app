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
    struct Point: Decodable {
        let kind: String; let position: [Double]; let label:String?
        let axis:[Double]?; let display:[Double]?; let color:String?
    }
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
    struct SystemArtwork:Decodable {
        struct Line:Decodable { let path:[[Double]];let color:[Double];let alpha:Double }
        struct Light:Decodable { let p:[Double];let size:Double;let alpha:Double;let color:[Double] }
        let lines:[Line];let lights:[Light]
    }
    struct ModuleFiles:Decodable {
        struct File:Decodable { let sha:String;let bytes:Int }
        struct BarRecord:Decodable { let offset:Int;let frames:Int;let stride:Int }
        struct BarMesh:Decodable { let pos:[Float];let normal:[Float];let indices:[UInt32] }
        struct BarLesson:Decodable {
            struct Cue:Decodable { let id:String;let start:Double;let title:String;let text:String }
            let duration:Double;let cues:[Cue]
        }
        let systems:[String:File];let labels:[String:[String:String]]
        let barSha:String;let barBytes:Int;let barRecords:[String:BarRecord]
        let barMesh:BarMesh;let barLesson:BarLesson;let barCopy:[String:[String:[String]]]
        func label(_ key:String,locale:String)->String { labels[locale]?[key] ?? labels["en-US"]?[key] ?? key }
    }
    struct BarSample {
        let center:SIMD3<Float>;let axis:SIMD3<Float>;let up:SIMD3<Float>;let forward:SIMD3<Float>
        let half:Float;let radius:Float;let color:SIMD3<Float>;let power:Float;let live:Float
        let accel:Float;let form:Float;let stretch:Float;let release:Float;let stream:Float;let cameraMix:Float;let referenceTime:Float;let cueIndex:Int
        static func read(_ data:Data,record:ModuleFiles.BarRecord,seconds:Double)->Self? {
            guard seconds.isFinite,record.frames==2401,record.stride==108 else {return nil}
            let frame=Int((min(80,max(0,seconds))*30).rounded()),start=record.offset+frame*record.stride
            guard start>=0,start+108<=data.count else {return nil}
            let values=data.withUnsafeBytes{ raw in (0..<27).map { i in Float(bitPattern:UInt32(littleEndian:raw.loadUnaligned(fromByteOffset:start+i*4,as:UInt32.self))) } }
            guard values.allSatisfy({$0.isFinite}), values[26]>=0,values[26]<16 else {return nil}
            func v(_ i:Int)->SIMD3<Float>{SIMD3(values[i],values[i+1],values[i+2])}
            return Self(center:v(0),axis:v(3),up:v(6),forward:v(9),half:values[12],radius:values[13],color:v(14),power:values[17],live:values[18],accel:values[19],form:values[20],stretch:values[21],release:values[22],stream:values[23],cameraMix:values[24],referenceTime:values[25],cueIndex:Int(values[26]))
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
    let modules:ModuleFiles
    let cueRecords: [Record]
    let preparationPlate:ModuleFiles.File
    struct Paths:Decodable {
        struct Guide:Decodable {let colors:[String:String];let defaults:[String:String];let arrival:[String:String]}
        let noise:ModuleFiles.File;let skyKernelSHA:String;let guide:Guide;let unsupportedScenes:[String]
    }
    let paths:Paths
    struct CosmicAsset:Decodable {let seed:Int;let plate:ModuleFiles.File;let geometry:ModuleFiles.File}
    let cosmos:[String:CosmicAsset]
    struct Falls:Decodable {
        struct Layer:Decodable {let file:String;let sha:String;let bytes:Int;let vertices:Int}
        let shader:ModuleFiles.File;let sourceSHA:String;let scenes:[String:[Layer]]
    }
    let falls:Falls
    struct Sea:Decodable {
        struct Sample:Decodable{let count:Int;let patches:Int;let distant:Int;let floraSHA:String;let shadeSHA:String}
        let sourceSHA:String;let files:[String:ModuleFiles.File];let vertices:Int;let indices:Int;let samples:[String:Sample]
    }
    let sea:Sea
    struct Woods:Decodable {
        struct Layer:Decodable {let file:String;let sha:String;let bytes:Int;let vertices:Int;let offsets:[Int];let range:Double;let near:Double}
        struct Atlas:Decodable {let sha:String;let bytes:Int;let operations:Int}
        let sourceSHA:String;let shader:ModuleFiles.File;let atlas:Atlas;let scenes:[String:[Layer]]
    }
    let woods:Woods
    struct CosmicField {
        struct Dust {let points:[SIMD2<Float>];let size:Float;let argb:UInt32}
        struct Star {let x:Double;let y:Double;let initial:Double;let rate:Double;let intensity:Double;let argb:UInt32}
        let dust:[Dust];let stars:[Star]
        static func read(_ bytes:Data,seed:Int)->Self? {
            bytes.withUnsafeBytes{(raw:UnsafeRawBufferPointer)->Self? in
                var i=0
                func word()->UInt32?{guard i+4<=raw.count else{return nil};defer{i+=4};return UInt32(littleEndian:raw.loadUnaligned(fromByteOffset:i,as:UInt32.self))}
                func double()->Double?{guard i+8<=raw.count else{return nil};defer{i+=8};let value=Double(bitPattern:UInt64(littleEndian:raw.loadUnaligned(fromByteOffset:i,as:UInt64.self)));return value.isFinite ? value:nil}
                guard word()==UInt32(seed) else{return nil};var dust=[Dust](),stars=[Star]()
                for count in [1330,440,220] {
                    guard word()==UInt32(count),let sizeBits=word(),let color=word() else{return nil};let size=Float(bitPattern:sizeBits);guard size.isFinite,size>0 else{return nil};var points=[SIMD2<Float>]()
                    for _ in 0..<count {guard let x=word(),let y=word() else{return nil};let a=Float(bitPattern:x),b=Float(bitPattern:y);guard a.isFinite,b.isFinite,abs(a)<=0.67,abs(b)<=0.67 else{return nil};points.append(SIMD2(a,b))}
                    dust.append(Dust(points:points,size:size,argb:color))
                }
                guard word()==385 else{return nil}
                for _ in 0..<385 {guard let x=double(),let y=double(),let initial=double(),let rate=double(),let intensity=double(),let color=word(),abs(x)<=0.53,abs(y)<=0.53,initial>=0,initial<1,rate>=0.8,rate<=1.15,intensity>=0,intensity<1 else{return nil};stars.append(Star(x:x,y:y,initial:initial,rate:rate,intensity:intensity,argb:color))}
                guard i==raw.count else{return nil};return Self(dust:dust,stars:stars)
            }
        }
    }

    static let manifestSHA = "4333d81f399f36a004489faf0f33de04d57f89e0bfd9e6a1250aefefbe5ae18b"
    static func digest(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
    static func load(_ root: URL) -> TVGuidedPayload? {
        guard let data = try? Data(contentsOf: root.appendingPathComponent("Manifest.json")),
              data.count <= 384 * 1024, digest(data) == manifestSHA,
              let payload = try? JSONDecoder().decode(Self.self, from: data), payload.schema == 9,
              payload.source == "20f97a09b816f167647a574cba9b3d7e72f18d5f",
              Set(payload.poses.keys) == Set(["seated", "standing", "supine"]),
              payload.modules.systems.count == 15, payload.modules.barRecords.count==12,
              payload.barBuffer(root:root) != nil, payload.preparationBuffer(root:root) != nil, payload.pathsNoise(root:root) != nil,payload.fallsShader(root:root) != nil,payload.woodsShader(root:root) != nil,payload.woodsAtlas(root:root) != nil,Set(payload.woods.scenes.keys)==Set(["forest","meadow"]),payload.sea.files.keys.allSatisfy({payload.seaFile($0,root:root) != nil}),Set(payload.falls.scenes.keys)==Set(["cave","passage","falls"]), Set(payload.cosmos.keys)==Set(["stars","nebula","lightTunnel"]), payload.cosmos.keys.allSatisfy({payload.cosmic($0,root:root) != nil}),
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
    func bodyMap(_ pose:String,_ mode:String,root:URL)->SystemArtwork? {
        let name="Systems-"+pose+"-"+mode+".json"
        guard let item=modules.systems[name],let data=try? Data(contentsOf:root.appendingPathComponent(name)),data.count==item.bytes,digest(data)==item.sha else{return nil}
        return try? JSONDecoder().decode(SystemArtwork.self,from:data)
    }
    func barBuffer(root:URL)->Data? {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("EnergyBar.bin"),options:.mappedIfSafe),data.count==modules.barBytes,digest(data)==modules.barSha else {return nil};return data
    }
    func preparationBuffer(root:URL)->Data? {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("PreparationSeated.webp")),data.count==preparationPlate.bytes,digest(data)==preparationPlate.sha else{return nil};return data
    }
    func pathsNoise(root:URL)->Data? {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("PathsNoise.rgba")),data.count==512*512*4,data.count==paths.noise.bytes,digest(data)==paths.noise.sha else{return nil};return data
    }
    func cosmic(_ name:String,root:URL)->(Data,CosmicField)? {
        guard let asset=cosmos[name],let plate=try? Data(contentsOf:root.appendingPathComponent("Cosmos-"+name+".webp")),let data=try? Data(contentsOf:root.appendingPathComponent("Cosmos-"+name+".bin")),plate.count==asset.plate.bytes,digest(plate)==asset.plate.sha,data.count==asset.geometry.bytes,digest(data)==asset.geometry.sha,let field=CosmicField.read(data,seed:asset.seed) else{return nil}
        return (plate,field)
    }
    func fallsShader(root:URL)->String? {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("Paths-Falls.metal")),data.count==falls.shader.bytes,digest(data)==falls.shader.sha else{return nil};return String(data:data,encoding:.utf8)
    }
    func fallsLayers(_ name:String,root:URL)->[(Data,Int)]? {
        guard let layers=falls.scenes[name],layers.count==3 else{return nil};var result=[(Data,Int)]()
        for (i,layer) in layers.enumerated(){guard layer.file=="Paths-"+name+"-"+String(i)+".bin",layer.vertices>0,layer.vertices%3==0,layer.bytes==layer.vertices*48,let data=try? Data(contentsOf:root.appendingPathComponent(layer.file),options:.mappedIfSafe),data.count==layer.bytes,digest(data)==layer.sha else{return nil};result.append((data,layer.vertices))};return result
    }
    func seaFile(_ name:String,root:URL)->Data? {
        guard let asset=sea.files[name],let data=try? Data(contentsOf:root.appendingPathComponent(name)),data.count==asset.bytes,digest(data)==asset.sha else{return nil};return data
    }
    func woodsShader(root:URL)->String?{guard let data=try? Data(contentsOf:root.appendingPathComponent("Paths-Woods.metal")),data.count==woods.shader.bytes,digest(data)==woods.shader.sha else{return nil};return String(data:data,encoding:.utf8)}
    func woodsAtlas(root:URL)->Data?{guard let data=try? Data(contentsOf:root.appendingPathComponent("Paths-WoodsAtlas.json")),data.count==woods.atlas.bytes,digest(data)==woods.atlas.sha else{return nil};return data}
    func woodsLayers(_ name:String,root:URL)->[(Data,Woods.Layer)]?{
        guard let layers=woods.scenes[name],layers.count==3 else{return nil};var result=[(Data,Woods.Layer)]()
        for (i,l) in layers.enumerated(){guard l.file=="Paths-"+name+"-"+String(i)+".bin",l.vertices>0,l.vertices%3==0,l.bytes==l.vertices*32,l.offsets.count==49,l.offsets.first==0,l.offsets.last==l.vertices,l.offsets==l.offsets.sorted(),let data=try? Data(contentsOf:root.appendingPathComponent(l.file),options:.mappedIfSafe),data.count==l.bytes,digest(data)==l.sha else{return nil};result.append((data,l))};return result
    }
    func reviewed(_ offer: TVRecordingOffer) -> Record? { cueRecords.first { $0.matches(offer) } }
}

/// The renderer consumes the *selected verified encoding's* real native clock.
/// An uncovered cue is not replaced with a guessed timed exercise.
struct TVGuidedSample: Equatable {
    enum Scene: Equatable { case body, energyBall, rebal, conversionBox, focusTen, resonantTuning, unsupported, gap }
    let scene: Scene
    let phase: String
    let extent: Double
    let rebalOverlay: Bool
    let motionSeconds: Double
    let regions: [String]
    var cueDuration:Double = 0
    var preparation:Bool { scene == .focusTen || scene == .resonantTuning }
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
        case "focusTen", "resonantTuning":
            let expected=cue.scene=="focusTen" ? "entry" : "tuning"
            guard cue.phase==expected || cue.phase=="hold" else{return .gap}
            let duration=Double(cue.endMs-cue.startMs)/1000
            // Exact PreparationArtPainter timing: hold freezes at cue end;
            // reduced motion fixes time at 0 and visual progress at .5.
            let time=reducedMotion ? 0 : cue.phase=="hold" ? duration : min(duration,max(0,elapsed-Double(cue.startMs)/1000))
            return Self(scene:cue.scene=="focusTen" ? .focusTen : .resonantTuning,phase:cue.phase,extent:reducedMotion ? 0.5 : time/duration,rebalOverlay:false,motionSeconds:time,regions:[],cueDuration:duration)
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

/// Separate visual-only clock for native detailed self-paced practice. Never
/// drives a recording or changes the underlying audio lesson.
struct TVGuidedManualClock {
    private(set) var elapsed=0.0
    private(set) var running=false
    private var anchor:Double?
    private var base=0.0
    mutating func refresh(_ now:Double,duration:Double,repeating:Bool){
        guard running,let anchor, now.isFinite else{return}
        let total=base+max(0,now-anchor)
        if total>=duration {if repeating {elapsed=total.truncatingRemainder(dividingBy:duration);base=elapsed;self.anchor=now}else{elapsed=duration;base=duration;running=false;self.anchor=nil}}
        else{elapsed=total}
    }
    mutating func toggle(_ now:Double,duration:Double,repeating:Bool){
        if running{refresh(now,duration:duration,repeating:repeating);running=false;base=elapsed;anchor=nil}
        else {if elapsed>=duration {elapsed=0};base=elapsed;anchor=now;running=true}
    }
    mutating func pause(_ now:Double,duration:Double,repeating:Bool){if running{toggle(now,duration:duration,repeating:repeating)}}
    mutating func seek(_ target:Double,now:Double,duration:Double){elapsed=min(duration,max(0,target));base=elapsed;anchor=running ? now:nil;if elapsed>=duration{running=false;anchor=nil}}
    mutating func reset(){elapsed=0;base=0;running=false;anchor=nil}
}

/// Exact Paths wind integration: loop preserves accumulated motion; seeking
/// re-anchors at elapsed*flow. No motion accrues in reduced mode.
struct TVPathsWind {
    private(set) var seconds=0.0
    mutating func advance(before:Double,after:Double,duration:Double,flow:Double,reduced:Bool,limit:Double=1.5){
        guard !reduced,before.isFinite,after.isFinite,duration.isFinite,duration>0,flow.isFinite else{return}
        let dt=after>=before ? after-before : duration-before+after
        seconds+=max(0,dt)*min(limit,max(0,flow))
    }
    mutating func seek(_ elapsed:Double,flow:Double,reduced:Bool,limit:Double=1.5){seconds=reduced || !elapsed.isFinite || !flow.isFinite ? 0 : max(0,elapsed)*min(limit,max(0,flow))}
}
#endif
