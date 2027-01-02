// SPDX-License-Identifier: Apache-2.0
// Held native qualification. The existing silent timer is intentionally separate.
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import Foundation
import CryptoKit
import CoreFoundation
import ImageIO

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
        func atFrame(_ frame:Int)->Cue?{guard frame>=0,frame<durationMs*48 else{return nil};return cues.first{$0.startMs*48<=frame && frame<$0.endMs*48}}
        func matches(_ offer: TVRecordingOffer) -> Bool {
            guard offer.duration.isFinite, offer.duration > 0, offer.duration <= 86400 else { return false }
            return assetId == offer.id && assetSha == offer.sha256 && publicationManifestSha == offer.manifestSHA256 && durationMs == Int((offer.duration * 1000).rounded())
        }
    }
    let schema: Int
    let source: String
    let previousSource:String
    let currentRegularSource:String
    let visualAudio:[TVVisualAudioOffer]
    let catalogSha: String
    let poses: [String: Pose]
    let box: Box
    struct PersonalBox:Decodable {
        struct Template:Decodable {let id:String;let names:[String];let body:String;let color:String;let label:[Double];let decor:String?}
        struct Contract:Decodable {struct Expected:Decodable {let ids:[String];let chosen:[Int];let shape:String?};struct Fixture:Decodable {let input:String;let expected:Expected?};let importSHA:String;let fixtures:[Fixture]}
        let contract:Contract;let noise:ModuleFiles.File;let groups:[BoxGroup];let bufferBytes:Int;let bufferSha:String;let templates:[Template];let skins:[[String]];let suggestions:[[String]];let labels:[String:[String:String]];let legacyCount:Int;let trayCapacity:Int;let personalCapacity:Int;let coinKernelSHA:String;let templateKernelSHA:String
        func template(_ id:String)->Template?{templates.first{$0.id==id} ?? templates.first{$0.id=="card"}}
        func label(_ id:String,locale:String)->String{labels[locale]?[id] ?? labels["en-US"]?[id] ?? id}
        func name(_ id:String,locale:String)->String{guard let t=template(id),t.names.count==5 else{return id};return t.names[["en-US","es","pt-BR","fr","zh-Hans"].firstIndex(of:locale) ?? 0]}
    }
    let personalBox:PersonalBox
    let modules:ModuleFiles
    let cueRecords: [Record]
    let preparationPlate:ModuleFiles.File
    struct RelaxationRing:Decodable {
        struct Trace:Decodable{let phase:String;let time:Double;let reach:Double;let waveHeights:[Double];let waveDepths:[Double];let spiralSparks:Int}
        let trace:[Trace];let source:String;let recoveredSource:String;let original:String;let originalFixtureSHA:String;let painterSHA:String;let originalPainterSHA:String;let clockSHA:String;let originalMotionSHA:String;let depths:[String:Double];let plate:ModuleFiles.File}
    let relaxationRing:RelaxationRing
    struct Paths:Decodable {
        struct Guide:Decodable {
            struct Step:Decodable {let id:String;let name:String;let weight:Int;let text:String
                init(from decoder:Decoder)throws{var c=try decoder.unkeyedContainer();id=try c.decode(String.self);name=try c.decode(String.self);weight=try c.decode(Int.self);text=try c.decode(String.self)}}
            struct Scene:Decodable {let name:String;let short:String;let walking:Bool;let text:String
                init(from decoder:Decoder)throws{var c=try decoder.unkeyedContainer();name=try c.decode(String.self);short=try c.decode(String.self);walking=try c.decode(Bool.self);text=try c.decode(String.self)}}
            let colors:[String:String];let defaults:[String:String];let arrival:[String:String];let steps:[Step];let scenes:[String:Scene]
        }
        let noise:ModuleFiles.File;let skyKernelSHA:String;let guide:Guide;let unsupportedScenes:[String];let copy:[String:[String]]
        func label(_ key:String,locale:String)->String{if key.hasPrefix("focus."){return "Focus "+String(key.dropFirst(6))};let i=["en-US","es","pt-BR","fr","zh-Hans"].firstIndex(of:locale) ?? 0;let row=copy[key];return row?.count==5 ? row![i]:key}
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

    static let manifestSHA = "5ee534e6f045cd56f44d8ae655f6b3a78c8fb5d3b126fdd221755720a3483022"
    static func digest(_ bytes: Data) -> String { SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined() }
    static func load(_ root: URL) -> TVGuidedPayload? {
        guard let data = try? Data(contentsOf: root.appendingPathComponent("Manifest.json")),
              data.count <= 384 * 1024, digest(data) == manifestSHA,
              let payload = try? JSONDecoder().decode(Self.self, from: data), payload.schema == 16,
              payload.source == "ba04111c766a362b9075165db6119d0afa85c87f",payload.previousSource == "20f97a09b816f167647a574cba9b3d7e72f18d5f",
              Set(payload.poses.keys) == Set(["seated", "standing", "supine"]),
              payload.modules.systems.count == 15, payload.modules.barRecords.count==12,
              payload.barBuffer(root:root) != nil, payload.preparationBuffer(root:root) != nil,payload.relaxationBuffer(root:root) != nil,payload.relaxationRing.source=="e6ab991f6f7e77339f2645d4cd07ebf8e4290fce",payload.currentRegularSource==payload.relaxationRing.source,payload.relaxationRing.recoveredSource=="0efa7a698eb68bc7c48fa24be1044db1a5a9fa8e",payload.relaxationRing.original=="ef10646b1c5ca598677c5988609e955d74872234",payload.relaxationRing.depths==TVRelaxationRing.depths, payload.pathsNoise(root:root) != nil,payload.fallsShader(root:root) != nil,payload.woodsShader(root:root) != nil,payload.woodsAtlas(root:root) != nil,Set(payload.woods.scenes.keys)==Set(["forest","meadow"]),payload.sea.files.keys.allSatisfy({payload.seaFile($0,root:root) != nil}),Set(payload.falls.scenes.keys)==Set(["cave","passage","falls"]), Set(payload.cosmos.keys)==Set(["stars","nebula","lightTunnel"]), payload.cosmos.keys.allSatisfy({payload.cosmic($0,root:root) != nil}),
              payload.cueRecords.count == 60,payload.visualAudio.count==18,payload.visualAudio.allSatisfy({$0.valid && ($0.origin != "official" || TVOfficialBedCatalog.resolve($0) != nil)}), payload.box.box.groups.count == 12, payload.box.tokens.groups.count == 13,
              Set(payload.box.symbols).count == 13,
              payload.boxBuffer("box",root:root) != nil,payload.personalBox.groups.count==10,payload.personalBox.templates.count==10,payload.personalBox.trayCapacity==13,payload.personalBox.personalCapacity==12,payload.personalBuffer(root:root) != nil,payload.boxNoise(root:root) != nil, payload.boxBuffer("tokens",root:root) != nil,
              payload.poses.keys.allSatisfy({ payload.buffer($0, root: root) != nil }) else { return nil }
        return payload
    }
    static var bundleRoot: URL? { Bundle.main.resourceURL?.appendingPathComponent("GuidedNative", isDirectory: true) }
    static let available: TVGuidedPayload? = bundleRoot.flatMap { load($0) }
    func buffer(_ name: String, root: URL) -> Data? {
        guard let p = poses[name], let data = try? Data(contentsOf: root.appendingPathComponent(name + ".bin"), options: .mappedIfSafe),
              data.count == p.bufferBytes, Self.digest(data) == p.bufferSha else { return nil }
        return data
    }
    func boxBuffer(_ name:String, root:URL) -> Data? {
        guard name=="box" || name=="tokens" else { return nil }
        let asset=name=="box" ? box.box : box.tokens
        guard let data=try? Data(contentsOf:root.appendingPathComponent(name+".bin"),options:.mappedIfSafe),
              data.count==asset.bufferBytes,Self.digest(data)==asset.bufferSha else { return nil }
        return data
    }
    func bodyMap(_ pose:String,_ mode:String,root:URL)->SystemArtwork? {
        let name="Systems-"+pose+"-"+mode+".json"
        guard let item=modules.systems[name],let data=try? Data(contentsOf:root.appendingPathComponent(name)),data.count==item.bytes,Self.digest(data)==item.sha else{return nil}
        return try? JSONDecoder().decode(SystemArtwork.self,from:data)
    }
    func barBuffer(root:URL)->Data? {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("EnergyBar.bin"),options:.mappedIfSafe),data.count==modules.barBytes,Self.digest(data)==modules.barSha else {return nil};return data
    }
    func preparationBuffer(root:URL)->Data? {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("PreparationSeated.webp")),data.count==preparationPlate.bytes,Self.digest(data)==preparationPlate.sha else{return nil};return data
    }
    func pathsNoise(root:URL)->Data? {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("PathsNoise.rgba")),data.count==512*512*4,data.count==paths.noise.bytes,Self.digest(data)==paths.noise.sha else{return nil};return data
    }
    func cosmic(_ name:String,root:URL)->(Data,CosmicField)? {
        guard let asset=cosmos[name],let plate=try? Data(contentsOf:root.appendingPathComponent("Cosmos-"+name+".webp")),let data=try? Data(contentsOf:root.appendingPathComponent("Cosmos-"+name+".bin")),plate.count==asset.plate.bytes,Self.digest(plate)==asset.plate.sha,data.count==asset.geometry.bytes,Self.digest(data)==asset.geometry.sha,let field=CosmicField.read(data,seed:asset.seed) else{return nil}
        return (plate,field)
    }
    func fallsShader(root:URL)->String? {
        guard let data=try? Data(contentsOf:root.appendingPathComponent("Paths-Falls.metal")),data.count==falls.shader.bytes,Self.digest(data)==falls.shader.sha else{return nil};return String(data:data,encoding:.utf8)
    }
    func fallsLayers(_ name:String,root:URL)->[(Data,Int)]? {
        guard let layers=falls.scenes[name],layers.count==3 else{return nil};var result=[(Data,Int)]()
        for (i,layer) in layers.enumerated(){guard layer.file=="Paths-"+name+"-"+String(i)+".bin",layer.vertices>0,layer.vertices%3==0,layer.bytes==layer.vertices*48,let data=try? Data(contentsOf:root.appendingPathComponent(layer.file),options:.mappedIfSafe),data.count==layer.bytes,Self.digest(data)==layer.sha else{return nil};result.append((data,layer.vertices))};return result
    }
    func seaFile(_ name:String,root:URL)->Data? {
        guard let asset=sea.files[name],let data=try? Data(contentsOf:root.appendingPathComponent(name)),data.count==asset.bytes,Self.digest(data)==asset.sha else{return nil};return data
    }
    func woodsShader(root:URL)->String?{guard let data=try? Data(contentsOf:root.appendingPathComponent("Paths-Woods.metal")),data.count==woods.shader.bytes,Self.digest(data)==woods.shader.sha else{return nil};return String(data:data,encoding:.utf8)}
    func woodsAtlas(root:URL)->Data?{guard let data=try? Data(contentsOf:root.appendingPathComponent("Paths-WoodsAtlas.json")),data.count==woods.atlas.bytes,Self.digest(data)==woods.atlas.sha else{return nil};return data}
    func woodsLayers(_ name:String,root:URL)->[(Data,Woods.Layer)]?{
        guard let layers=woods.scenes[name],layers.count==3 else{return nil};var result=[(Data,Woods.Layer)]()
        for (i,l) in layers.enumerated(){guard l.file=="Paths-"+name+"-"+String(i)+".bin",l.vertices>0,l.vertices%3==0,l.bytes==l.vertices*32,l.offsets.count==49,l.offsets.first==0,l.offsets.last==l.vertices,l.offsets==l.offsets.sorted(),let data=try? Data(contentsOf:root.appendingPathComponent(l.file),options:.mappedIfSafe),data.count==l.bytes,Self.digest(data)==l.sha else{return nil};result.append((data,l))};return result
    }
    func relaxationBuffer(root:URL)->Data?{guard let data=try? Data(contentsOf:root.appendingPathComponent("PreparationSupine.webp")),data.count==relaxationRing.plate.bytes,Self.digest(data)==relaxationRing.plate.sha else{return nil};return data}
    func boxNoise(root:URL)->Data?{guard let data=try? Data(contentsOf:root.appendingPathComponent("BoxNoise.rgba")),data.count==512*512*4,data.count==personalBox.noise.bytes,Self.digest(data)==personalBox.noise.sha else{return nil};return data}
    func personalBuffer(root:URL)->Data?{guard let data=try? Data(contentsOf:root.appendingPathComponent("PersonalBox.bin"),options:.mappedIfSafe),data.count==personalBox.bufferBytes,Self.digest(data)==personalBox.bufferSha else{return nil};return data}
    func reviewed(_ offer: TVRecordingOffer) -> Record? { cueRecords.first { $0.matches(offer) } }
}

/// The renderer consumes the *selected verified encoding's* real native clock.
/// An uncovered cue is not replaced with a guessed timed exercise.
struct TVGuidedSample: Equatable {
    enum Scene: Equatable { case body, settle, relaxation, energyBall, rebal, conversionBox, focusTen, resonantTuning, unsupported, gap }
    let scene: Scene
    let phase: String
    let extent: Double
    let rebalOverlay: Bool
    let motionSeconds: Double
    let regions: [String]
    var cueDuration:Double = 0
    var preparation:Bool { scene == .focusTen || scene == .resonantTuning || scene == .relaxation || scene == .settle }
    static let gap = Self(scene: .gap, phase: "", extent: 0, rebalOverlay: false, motionSeconds: 0, regions: [])
    static func at(_ track: TVGuidedPayload.Record, elapsed: Double, reducedMotion: Bool) -> Self {
        guard elapsed.isFinite, elapsed >= 0, elapsed < Double(track.durationMs)/1000 else { return .gap }
        // Same native frame reconstitution as source GuidedPlaybackPlan.at:
        // round transport samples to 48kHz before deciding cue membership.
        let frame=Int((elapsed*48000).rounded())
        guard let cue=track.atFrame(frame) else{return .gap}
        let f=min(1,max(0,(elapsed*48000-Double(cue.startMs*48))/Double((cue.endMs-cue.startMs)*48)))
        switch cue.scene {
        case "settle":
            guard cue.phase=="settle" else{return .gap};let duration=Double(cue.endMs-cue.startMs)/1000,time=reducedMotion ? 0:min(duration,max(0,elapsed-Double(cue.startMs)/1000))
            return Self(scene:.settle,phase:cue.phase,extent:reducedMotion ? 1:TVGuidedBoxState.ease(time/min(duration*0.45,8)),rebalOverlay:false,motionSeconds:time,regions:[],cueDuration:duration)
        case "relaxation":
            // Exact restored source uses cue-local time, not recording-wide
            // motion, with depth fixed to the verified group. Unknown/overview
            // stays full-body neutral; never render a green anchor highlight.
            let duration=Double(cue.endMs-cue.startMs)/1000,time=reducedMotion ? 0:min(duration,max(0,elapsed-Double(cue.startMs)/1000))
            return Self(scene:.relaxation,phase:cue.phase,extent:reducedMotion ? 0.5:time/duration,rebalOverlay:false,motionSeconds:time,regions:[],cueDuration:duration)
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
            let position:Int;let motion:Double
            switch cue.phase {
            case "heart":position=0;motion=0
            case "expand":position=Int((3120+f*0.78*7800).rounded());motion=elapsed
            case "surround":position=Int((3120+0.78*7800).rounded());motion=elapsed
            case "breath-expand":position=Int((3120+(0.78+0.22*f)*7800).rounded());motion=elapsed
            case "optional-expand":position=Int((3120+f*7800).rounded());motion=elapsed
            case "circulate","optional-hold":position=10920;motion=elapsed
            case "optional-withdrawn":position=25480;motion=Double(cue.startMs)/1000
            case "optional-withdraw":position=Int((21320+f*4160).rounded());motion=elapsed
            default:return .gap
            }
            let ball=TVEnergyBallCycle.sample(position,reduced:reducedMotion)
            return Self(scene:.energyBall,phase:cue.phase,extent:ball.extent,rebalOverlay:ball.overlay,motionSeconds:reducedMotion ? 0:motion,regions:[])
        default:
            // Stillwater is not the conversion-box, resonant-tuning or Paths
            // renderer. Preserve source phase and report the missing adapter.
            return Self(scene: .unsupported, phase: cue.phase, extent: 0, rebalOverlay: false, motionSeconds: 0, regions: [])
        }
    }
    /// Source GuidedPlaybackPlan.illustrativePreparation, explicitly
    /// user-selected independent visual timing, never a recording receipt.
    func applyingREBALPreference(_ preferred:Bool)->Self{
        guard scene == .energyBall,!preferred,rebalOverlay else{return self}
        return Self(scene:scene,phase:phase,extent:extent,rebalOverlay:false,motionSeconds:motionSeconds,regions:regions,cueDuration:cueDuration)
    }
    static func illustrative(_ map:TVPathsMap,elapsed:Double,reduced:Bool)->Self {
        guard elapsed.isFinite,elapsed>=0,elapsed<=86400 else{return .gap};let total=Int((map.duration*48000).rounded()),weight=map.weights.reduce(0,+),frame=Int((elapsed*48000).rounded())
        guard frame<total,weight>0 else{return .gap};var start=0,cumulative=0
        for (i,slot) in TVPathsMap.prepSlots.enumerated(){cumulative+=map.weights[i];let end=total*cumulative/weight;if frame>=end{start=end;continue};guard end>start else{return .gap}
            let duration=Double(end-start)/48000,time=min(duration,max(0,elapsed-Double(start)/48000)),motion=reduced ? 0:time,f=min(1,max(0,time/duration))
            switch slot {
            case "part.body-comfort":return Self(scene:.settle,phase:"illustrative",extent:reduced ? 1:TVGuidedBoxState.ease(time/min(duration*0.45,8)),rebalOverlay:false,motionSeconds:motion,regions:[],cueDuration:duration)
            case "part.preparation":let phase=f<0.2 ? "open":f<0.75 ? "place":"close",progress=f<0.2 ? f/0.2:f<0.75 ? (f-0.2)/0.55:(f-0.75)/0.25;return Self(scene:.conversionBox,phase:phase,extent:progress,rebalOverlay:false,motionSeconds:motion,regions:[],cueDuration:duration)
            case "part.relaxation":return Self(scene:.relaxation,phase:"illustrative",extent:reduced ? 0.5:f,rebalOverlay:false,motionSeconds:motion,regions:[],cueDuration:duration)
            case "part.resonant-tuning":return Self(scene:.resonantTuning,phase:"illustrative",extent:reduced ? 0.5:f,rebalOverlay:false,motionSeconds:motion,regions:[],cueDuration:duration)
            case "part.energy-ball":let sample=TVEnergyBallCycle.sample(Int((f*26000).rounded()),reduced:reduced);return Self(scene:.energyBall,phase:"illustrative",extent:sample.extent,rebalOverlay:sample.overlay,motionSeconds:motion,regions:[],cueDuration:duration)
            case "part.focus-ten":return Self(scene:.focusTen,phase:"illustrative",extent:reduced ? 0.5:f,rebalOverlay:false,motionSeconds:motion,regions:[],cueDuration:duration)
            default:return .gap
            }
        };return .gap
    }
}
struct TVEnergyBallCycle {
    static func sample(_ position:Int,reduced:Bool)->(extent:Double,overlay:Bool){let ms=min(26000,max(0,position)),extent:Double,overlay:Bool
        if ms<3120 || ms>=25480{extent=0;overlay=false}else if ms<10920{extent=Double(ms-3120)/7800;overlay=false}else if ms<21320{extent=1;overlay=true}else{extent=1-Double(ms-21320)/4160;overlay=true};return (reduced ? (extent>=0.5 ? 1:0):extent,overlay)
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
/// Closed exact source Paths private-v1 map, or its authored bare kit v1.
/// No arbitrary URLs, audio references, HTML, scripts or files accepted.
struct TVRelaxationRing {
    static let depths:[String:Double]=["relax-face":70,"relax-jaw-neck":138,"relax-shoulders":190,"relax-arms":363,"relax-chest":238,"relax-abdomen-back":368,"relax-hips-thighs":565,"relax-lower-legs-feet":839]
    static let landmarks:[Double]=[47,120,192,257,329,386,464,560,719,862,958]
    static let widths:[Double]=[23,29,84,95,108,122,131,143,48,57,70]
    let time:Double;let depth:Double?
    init(phase:String,time:Double,illustrativeProgress:Double?=nil){self.time=max(0,time);if let progress=illustrativeProgress{let p=min(1,max(0,progress))*Double(Self.landmarks.count-1),i=min(Self.landmarks.count-2,Int(p.rounded(.down)));depth=Self.landmarks[i]+(Self.landmarks[i+1]-Self.landmarks[i])*(p-Double(i))}else{depth=Self.depths[phase]}}
    var breath:Double{let u=(time/10.8).truncatingRemainder(dividingBy:1);return TVGuidedBoxState.ease(u<0.42 ? u/0.42:(1-u)/0.58)}
    var reach:Double{196+12*breath}
    func waveHeight(_ i:Int)->Double{61+7*cos(time*0.6+Double(i)*0.4)}
    func waveDepth(_ i:Int)->Double?{depth.map{$0+Double(i-2)*14}}
    func strength(_ i:Int)->Double{guard let depth,Self.landmarks.indices.contains(i) else{return 0};let dist=abs(Self.landmarks[i]-depth);return dist<=145 ? TVGuidedBoxState.ease(1-dist/145):0}
    var sparkCount:Int{guard let depth else{return 0};return 2+2*Self.landmarks.filter{abs($0-depth)<=145}.count}
}
struct TVPathsRecipe:Equatable {
    static let scenes=["surf","beach","forest","meadow","cave","passage","falls","aurora"]
    static let walkingScenes:Set<String>=["beach","forest","meadow","cave","passage"]
    static let rainbowScenes:Set<String>=["cave","passage","falls","aurora"]
    static let colors:[String:String]=["red":"#ff363b","orange":"#ff821e","gold":"#ffb326","yellow":"#ffef43","green":"#34ea81","aqua":"#35e6e4","blue":"#337fff","indigo":"#5841eb","violet":"#af47f6","rose":"#ff93bd","white":"#fffaf2"]
    static let lights=Set(["natural","follow","custom","rainbow"]+Array(colors.keys))
    var scene="surf",speed=0.75,flow=1.0,light="natural",hex="#23dfbf"
    var walking:Bool{Self.walkingScenes.contains(scene)}
    func changingScene(_ id:String)->Self {
        guard Self.scenes.contains(id) else{return self};var next=self;next.scene=id
        if light=="rainbow" && !Self.rainbowScenes.contains(id){next.light="natural"}
        if id != scene && next.light=="natural" && ["falls","passage"].contains(id){next.light="rainbow"};return next
    }
    var json:[String:Any]{["id":scene,"speed":speed,"flow":flow,"light":light,"hex":hex]}
    static func validHex(_ hex:String)->Bool{hex.range(of:"^#[0-9a-fA-F]{6}$",options:.regularExpression) != nil}
    static func parse(_ value:Any)->Self?{
        guard let m=value as? [String:Any],Set(m.keys)==Set(["id","speed","flow","light","hex"]),let scene=m["id"] as? String,scenes.contains(scene),let speed=TVPathsMap.number(m["speed"],0,1.6),let flow=TVPathsMap.number(m["flow"],0,1.5),let light=m["light"] as? String,lights.contains(light),light != "rainbow" || rainbowScenes.contains(scene),let hex=m["hex"] as? String,validHex(hex) else{return nil}
        return Self(scene:scene,speed:speed,flow:flow,light:light,hex:hex)
    }
    static func defaultFor(_ slot:String)->Self{
        guard slot.hasPrefix("focus."),let n=Int(slot.dropFirst(6)),(1...49).contains(n) else{return Self()}
        let defaults=[1:"beach",3:"surf",10:"forest",11:"meadow",12:"aurora",15:"cave",16:"falls",17:"falls",18:"falls",19:"falls",20:"falls",21:"aurora",22:"cave",23:"passage",24:"forest",25:"cave",26:"beach",27:"meadow",34:"aurora",35:"aurora",42:"passage",49:"aurora"]
        return Self(scene:defaults[n] ?? ["surf","forest","aurora","meadow","beach","cave"][n%6],light:"follow")
    }
    func resolvedLight(_ slot:String,guide:TVGuidedPayload.Paths.Guide)->(String,String){
        var name=light
        if light=="follow" {if slot.hasPrefix("focus."),let n=Int(slot.dropFirst(6)){let special=[1:"gold",3:"aqua",10:"blue",11:"green",12:"indigo",23:"aqua",25:"violet",27:"gold",34:"aqua",35:"blue",42:"rose",49:"white"];let authored=["red","orange","gold","yellow","green","aqua","blue","indigo","violet","rose","white"];name=guide.arrival[String(n)] ?? special[n] ?? authored[n%authored.count]}else{name="natural"}}
        return (name,name=="custom" ? hex : guide.colors[name] ?? "#76d9ff")
    }
}
struct TVPathsMap:Equatable {
    static let prepSlots=["part.body-comfort","part.preparation","part.relaxation","part.resonant-tuning","part.energy-ball","part.focus-ten"]
    static let focusSlots=(1...49).map{"focus.\($0)"}
    static let slots=["free"]+prepSlots+focusSlots
    static let modes=slots+["prep","journey"]
    var last="free",duration=1200.0,loop=true,sway=false,reduced=false,guide=true,resolution="normal",weights=[10,15,30,20,15,10]
    var prepPin:TVPathsRecipe?,focusPin:TVPathsRecipe?,views=[String:TVPathsRecipe](),offSlots=Set<String>(),foreground=[String:String]()
    static func group(_ slot:String)->String?{prepSlots.contains(slot) ? "prep":focusSlots.contains(slot) ? "focus":nil}
    func pin(_ slot:String)->TVPathsRecipe?{switch Self.group(slot){case "prep":return prepPin;case "focus":return focusPin;default:return nil}}
    func view(_ slot:String)->TVPathsRecipe{pin(slot) ?? views[slot] ?? .defaultFor(slot)}
    func off(_ slot:String)->Bool{pin(slot)==nil && offSlots.contains(slot)}
    func foregroundChoice(_ slot:String)->String{foreground[slot] ?? "off"}
    func foregroundRecipe(_ slot:String)->TVPathsRecipe?{let choice=foregroundChoice(slot);if choice=="off"{return nil};if choice=="saved"{return off(slot) ? nil:view(slot)};return TVPathsRecipe.scenes.contains(choice) ? view(slot).changingScene(choice):nil}
    mutating func clearPin(_ slot:String){if Self.group(slot)=="prep"{prepPin=nil};if Self.group(slot)=="focus"{focusPin=nil}}
    mutating func assign(_ slot:String,_ recipe:TVPathsRecipe,editPin:Bool=true){guard Self.slots.contains(slot) else{return};if editPin,Self.group(slot)=="prep",prepPin != nil{prepPin=recipe;return};if editPin,Self.group(slot)=="focus",focusPin != nil{focusPin=recipe;return};views[slot]=recipe;offSlots.remove(slot)}
    mutating func setOff(_ slot:String){guard Self.slots.contains(slot) else{return};offSlots.insert(slot);clearPin(slot)}
    mutating func resetSlot(_ slot:String){views.removeValue(forKey:slot);offSlots.remove(slot);clearPin(slot)}
    mutating func setForeground(_ slot:String,_ choice:String){guard Self.slots.contains(slot),(["off","saved"]+TVPathsRecipe.scenes).contains(choice) else{return};foreground[slot]=choice}
    var kitJSON:[String:Any]{["version":1,"last":last,"duration":duration,"loop":loop,"sway":sway,"reduced":reduced,"guide":guide,"resolution":resolution,"weights":weights,"pins":["prep":prepPin.map{$0.json as Any} ?? NSNull(),"focus":focusPin.map{$0.json as Any} ?? NSNull()],"views":views.mapValues{$0.json}]}
    func encode()->String?{let envelope:[String:Any]=["schema":"ocf-paths-private-v1","map":kitJSON,"off":offSlots.sorted(),"foreground":foreground];guard let data=try? JSONSerialization.data(withJSONObject:envelope,options:[.sortedKeys]),data.count<=65536 else{return nil};return String(data:data,encoding:.utf8)}
    static func number(_ value:Any?,_ min:Double,_ max:Double)->Double?{guard let n=value as? NSNumber,CFGetTypeID(n) != CFBooleanGetTypeID() else{return nil};let v=n.doubleValue;return v.isFinite && v>=min && v<=max ? v:nil}
    static func bool(_ value:Any?)->Bool?{guard let n=value as? NSNumber,CFGetTypeID(n)==CFBooleanGetTypeID() else{return nil};return n.boolValue}
    static func integer(_ value:Any?,_ min:Int,_ max:Int)->Int?{guard let n=value as? NSNumber,CFGetTypeID(n) != CFBooleanGetTypeID(),String(cString:n.objCType) != "d",String(cString:n.objCType) != "f",n.intValue>=min,n.intValue<=max else{return nil};return n.intValue}
    static func decode(_ raw:String)->Self?{
        guard let data=raw.data(using:.utf8),data.count<=65536,var m=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any] else{return nil}
        var off=Set<String>(),foreground=[String:String]()
        if m["schema"] as? String=="ocf-paths-private-v1"{
            guard Set(m.keys)==Set(["schema","map","off","foreground"]),let list=m["off"] as? [String],list.count<=slots.count,Set(list).count==list.count,list.allSatisfy({slots.contains($0)}),let f=m["foreground"] as? [String:String],f.allSatisfy({slots.contains($0.key) && (["off","saved"]+TVPathsRecipe.scenes).contains($0.value)}),let map=m["map"] as? [String:Any] else{return nil};off=Set(list);foreground=f;m=map
        }
        guard Set(m.keys)==Set(["version","last","duration","loop","sway","reduced","guide","resolution","weights","pins","views"]),integer(m["version"],1,1)==1,let last=m["last"] as? String,modes.contains(last),let duration=number(m["duration"],15,10800),let loop=bool(m["loop"]),let sway=bool(m["sway"]),let reduced=bool(m["reduced"]),let guide=bool(m["guide"]),let resolution=m["resolution"] as? String,["eco","normal","high"].contains(resolution),let weights=m["weights"] as? [Any],weights.count==6,weights.allSatisfy({integer($0,1,999) != nil}),let pins=m["pins"] as? [String:Any],Set(pins.keys)==Set(["prep","focus"]),let rawViews=m["views"] as? [String:Any],rawViews.keys.allSatisfy({slots.contains($0)}) else{return nil}
        var result=Self(last:last,duration:duration,loop:loop,sway:sway,reduced:reduced,guide:guide,resolution:resolution,weights:weights.compactMap{integer($0,1,999)},offSlots:off,foreground:foreground)
        for (slot,value) in rawViews{guard let recipe=TVPathsRecipe.parse(value) else{return nil};result.views[slot]=recipe}
        for key in ["prep","focus"]{guard let value=pins[key] else{return nil};if value is NSNull{continue};guard let recipe=TVPathsRecipe.parse(value) else{return nil};if key=="prep"{result.prepPin=recipe}else{result.focusPin=recipe}}
        return result
    }
}
/// Exact source PathsClock: cumulative elapsed remains distinct from display
/// position. Local weighted/Journey slots are not narration marker timings.
struct TVPathsPlanClock {
    var map=TVPathsMap();private(set) var cumulative=0.0;private(set) var running=false
    var position:Double{map.loop ? cumulative.truncatingRemainder(dividingBy:map.duration):min(map.duration,max(0,cumulative))}
    mutating func advance(_ dt:Double){guard running,dt.isFinite,dt>=0 else{return};cumulative=min(1e7,cumulative+dt);if !map.loop && cumulative>=map.duration{cumulative=map.duration;running=false}}
    mutating func seek(_ value:Double){if value.isFinite{cumulative=min(map.duration,max(0,value))}}
    mutating func play(){if !map.loop && position>=map.duration{cumulative=0};running=true}
    mutating func pause(){running=false}
    mutating func change(_ next:TVPathsMap){if next.duration != map.duration{cumulative=position/map.duration*next.duration};map=next}
    func slot(_ override:String?=nil)->String{let mode=override ?? map.last;if mode=="journey"{return "focus.\(15+min(6,max(0,Int((position/map.duration*7).rounded(.down)))))"};if mode != "prep"{return TVPathsMap.slots.contains(mode) ? mode:"free"};let target=position/map.duration*Double(map.weights.reduce(0,+));var total=0;for (i,w) in map.weights.enumerated(){total+=w;if target<Double(total){return TVPathsMap.prepSlots[i]}};return TVPathsMap.prepSlots.last!}
}
/// Exact role metadata. Official beds may be explicitly acquired through the
/// pinned cache; managed tracks still require authorized on-device import.
struct TVVisualAudioOffer:Decodable,Equatable,Sendable,Identifiable {
    let key:String;let title:String;let role:String;let sha:String;let bytes:Int64;let seconds:Double;let origin:String
    var focusLevel:Int? = nil
    var displayTitle:String{focusLevel.map{"Focus \($0) · "+title} ?? title}
    var id:String{key}
    var lane:Int?{switch role{case "signalBed":return 0;case "narration":return 1;case "ambience":return 2;default:return nil}}
    var valid:Bool{key.range(of:"^[a-f0-9]{64}\\.(flac|mp3|wav)$",options:.regularExpression) != nil && key.hasPrefix(sha+".") && sha.count==64 && bytes>0 && seconds.isFinite && seconds>0 && (lane != nil || role=="completeRecording" && origin=="managed") && (focusLevel == nil || lane == 0 && (1...999).contains(focusLevel!)) && !title.isEmpty && title.count<=120 && ["official","bundledRain","managed"].contains(origin)}
}
struct TVVisualAudioPreferences:Equatable {
    var bed:String?,narration:String?,ambience:String?,bedGain=0.65,narrationGain=1.0,ambienceGain=0.25,masterGain:Double?,durationSeconds=300
    var hasAudio:Bool{bed != nil || narration != nil || ambience != nil}
    func key(_ lane:Int)->String?{lane==0 ? bed:lane==1 ? narration:ambience}
    func gain(_ lane:Int)->Double{lane==0 ? bedGain:lane==1 ? narrationGain:ambienceGain}
    mutating func setKey(_ lane:Int,_ key:String?){switch lane{case 0:bed=key;case 1:narration=key;case 2:ambience=key;default:break}}
    mutating func setGain(_ lane:Int,_ v:Double){let value=min(1,max(0,v));switch lane{case 0:bedGain=value;case 1:narrationGain=value;case 2:ambienceGain=value;default:masterGain=value}}
    func encode()->String?{let m:[String:Any]=["schema":2,"bed":bed.map{$0 as Any} ?? NSNull(),"narration":narration.map{$0 as Any} ?? NSNull(),"ambience":ambience.map{$0 as Any} ?? NSNull(),"bedGain":bedGain,"narrationGain":narrationGain,"ambienceGain":ambienceGain,"masterGain":masterGain.map{$0 as Any} ?? NSNull(),"durationSeconds":durationSeconds];guard let data=try? JSONSerialization.data(withJSONObject:m,options:.sortedKeys),data.count<=1024 else{return nil};return String(data:data,encoding:.utf8)}
    static func decode(_ raw:String)->Self?{
        guard raw.count<=1024,let data=raw.data(using:.utf8),let m=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],let schema=TVPathsMap.integer(m["schema"],1,2) else{return nil}
        let base=Set(["schema","bed","narration","bedGain","narrationGain"]),extra=Set(["ambience","ambienceGain","masterGain"]),keys=Set(m.keys),allowed=base.union(extra).union(["durationSeconds"])
        guard base.isSubset(of:keys),keys.isSubset(of:allowed),(schema==1 ? extra.isDisjoint(with:keys):Set(["ambience","ambienceGain"]).isSubset(of:keys)),let bedGain=TVPathsMap.number(m["bedGain"],0,1),let narrationGain=TVPathsMap.number(m["narrationGain"],0,1) else{return nil}
        var result=Self();result.bedGain=bedGain;result.narrationGain=narrationGain
        for (i,name) in ["bed","narration","ambience"].enumerated(){guard let value=m[name],!(value is NSNull) else{continue};guard let key=value as? String,key.range(of:"^[a-f0-9]{64}\\.(flac|mp3|wav)$",options:.regularExpression) != nil else{return nil};result.setKey(i,key)}
        if schema==2{guard let g=TVPathsMap.number(m["ambienceGain"],0,1) else{return nil};result.ambienceGain=g}
        if let m=m["masterGain"],!(m is NSNull){guard let g=TVPathsMap.number(m,0,1) else{return nil};result.masterGain=g}
        if let m=m["durationSeconds"],!(m is NSNull){guard let d=TVPathsMap.integer(m,60,3600) else{return nil};result.durationSeconds=d};return result
    }
}
struct TVVisualAudioLocal:Sendable {let offer:TVVisualAudioOffer;let url:URL}
struct TVVerifiedPrivateRecording:Sendable {let local:TVVisualAudioLocal;fileprivate init(_ local:TVVisualAudioLocal){self.local=local}}
struct TVVisualAudioVerified:Sendable {
    let bed:TVVisualAudioLocal?;let narration:TVVisualAudioLocal?;let ambience:TVVisualAudioLocal?;let duration:Double
}
enum TVVisualAudioLibrary {
    /// The native TV product has no managed-importer admission yet. This is
    /// a closed app-owned local receipt boundary, not arbitrary path access.
    static var root:URL?{FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first?.appendingPathComponent("OCFManagedVisualAudio-v2",isDirectory:true)}
    static func regular(_ url:URL,bytes:Int64)->Bool {guard let r=try? tvRecordingFreshResourceValues(url,forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]),r.isRegularFile==true,r.isSymbolicLink != true,let n=r.fileSize,Int64(n)==bytes else{return false};return true}
    static func catalog(_ payload:TVGuidedPayload)->[TVVisualAudioLocal]{
        var result=[TVVisualAudioLocal]();let managed=root
        for row in payload.visualAudio where row.valid {
            let url:URL?=row.origin=="bundledRain" ? Bundle.main.url(forResource:"rain",withExtension:"flac"):TVOfficialBedCache.defaultRoot?.appendingPathComponent(row.key)
            if let url,regular(url,bytes:row.bytes){result.append(TVVisualAudioLocal(offer:row,url:url))}
        }
        if let managed {for offer in managedMetadata(){let url=managed.appendingPathComponent(offer.key);if regular(url,bytes:offer.bytes){result.append(TVVisualAudioLocal(offer:offer,url:url))}}}
        // Duplicate role claims fail closed, never reclassify an existing asset.
        let groups=Dictionary(grouping:result,by:{$0.offer.key});return result.filter{groups[$0.offer.key]?.count==1}.sorted{$0.offer.displayTitle.localizedStandardCompare($1.offer.displayTitle) == .orderedAscending}
    }
    /// Small local metadata survives tvOS cache eviction. It is never used as
    /// proof that media bytes exist; only regular cached files enter catalog.
    static func managedMetadata(defaults:UserDefaults = .standard,rootOverride:URL?=nil)->[TVVisualAudioOffer]{
        guard let managed=rootOverride ?? root,let raw=TVManagedAudioStore.registryData(root:managed,defaults:defaults),raw.count<=65536,let m=(try? JSONSerialization.jsonObject(with:raw)) as? [String:Any],Set(m.keys)==Set(["schema","entries"]),["ocf-tvos-managed-visual-audio-v1","ocf-tvos-managed-visual-audio-v2"].contains(m["schema"] as? String ?? ""),let rows=m["entries"] as? [[String:Any]],rows.count<=500 else{return []}
        var result=[TVVisualAudioOffer]()
        let official=Set(TVOfficialBedCatalog.entries.map(\.key))
        for row in rows {
            let fields=Set(["key","title","role","sha","bytes","seconds","standalone","scriptedTake"]);guard fields.isSubset(of:Set(row.keys)),Set(row.keys).isSubset(of:fields.union(["focusLevel"])),TVPathsMap.bool(row["standalone"])==true,TVPathsMap.bool(row["scriptedTake"])==false,let key=row["key"] as? String,!official.contains(key),let title=row["title"] as? String,let role=row["role"] as? String,let sha=row["sha"] as? String,let bytes=TVPathsMap.number(row["bytes"],1,10_000_000_000),bytes.rounded()==bytes,let seconds=TVPathsMap.number(row["seconds"],0.001,86400) else{continue}
            let level=row["focusLevel"].flatMap{TVPathsMap.integer($0,1,999)};guard row["focusLevel"]==nil || level != nil else{continue}
            let offer=TVVisualAudioOffer(key:key,title:title,role:role,sha:sha,bytes:Int64(bytes),seconds:seconds,origin:"managed",focusLevel:level);if offer.valid{result.append(offer)}
        }
        let groups=Dictionary(grouping:result,by:{$0.key});return result.filter{groups[$0.key]?.count==1}
    }
    static func verifyAsset(_ item:TVVisualAudioLocal)->Bool{
        guard item.offer.valid,regular(item.url,bytes:item.offer.bytes),let file=try? FileHandle(forReadingFrom:item.url) else{return false}
        defer{try? file.close()};var hash=SHA256();var count:Int64=0
        do{while let chunk=try file.read(upToCount:1<<20),!chunk.isEmpty{count+=Int64(chunk.count);guard count<=item.offer.bytes else{return false};hash.update(data:chunk)}}catch{return false}
        return count==item.offer.bytes && hash.finalize().map({String(format:"%02x",$0)}).joined()==item.offer.sha && regular(item.url,bytes:item.offer.bytes)
    }
    static func verifyComplete(_ item:TVVisualAudioLocal)->TVVerifiedPrivateRecording?{guard item.offer.origin=="managed",item.offer.role=="completeRecording",verifyAsset(item) else{return nil};return TVVerifiedPrivateRecording(item)}
    static func verify(_ items:[TVVisualAudioLocal],preferences:TVVisualAudioPreferences,minimum:Double=26)->TVVisualAudioVerified?{
        guard preferences.hasAudio else{return nil};var selected=[TVVisualAudioLocal?](repeating:nil,count:3)
        for lane in 0..<3{guard let key=preferences.key(lane) else{continue};guard let source=items.first(where:{$0.offer.key==key && $0.offer.lane==lane}),regular(source.url,bytes:source.offer.bytes),let file=try? FileHandle(forReadingFrom:source.url) else{return nil}
            defer{try? file.close()};var hash=SHA256();var count:Int64=0
            do{while let chunk=try file.read(upToCount:1<<20),!chunk.isEmpty{hash.update(data:chunk);count+=Int64(chunk.count)}}catch{return nil}
            guard count==source.offer.bytes,hash.finalize().map({String(format:"%02x",$0)}).joined()==source.offer.sha,regular(source.url,bytes:source.offer.bytes) else{return nil};selected[lane]=source
        }
        let duration=max(Double(preferences.durationSeconds),selected[1]?.offer.seconds ?? 0);guard duration>=minimum,duration<=3600 else{return nil}
        return TVVisualAudioVerified(bed:selected[0],narration:selected[1],ambience:selected[2],duration:duration)
    }
}
/// Local source import sink shared by native Sources providers. Caller must
/// already possess an authorized app-owned staged file and its measured
/// decoded duration. No source link, remote node, or credential is persisted
/// with the resulting standalone library asset.
actor TVManagedAudioStore {
    static let budget:Int64 = 2_147_483_648
    static let shared = TVVisualAudioLibrary.root.map{TVManagedAudioStore(root:$0,durable:true)}
    static let durableRegistryKey="ocftv.managedAudioMetadata-v2"
    static func registryData(root:URL,defaults:UserDefaults)->Data?{defaults.data(forKey:durableRegistryKey) ?? (try? Data(contentsOf:root.appendingPathComponent("library.json")))}
    private let fm=FileManager.default
    private let root:URL
    private let durable:Bool;private let defaults:UserDefaults;private let domainName:String
    init(root:URL,durable:Bool=false,defaults:UserDefaults = .standard,domainName:String=Bundle.main.bundleIdentifier ?? "org.ocfproject.ocf.tvos"){self.root=root;self.durable=durable;self.defaults=defaults;self.domainName=domainName}
    private var registry:URL{root.appendingPathComponent("library.json")}
    private func prepare() throws {
        guard (try? fm.destinationOfSymbolicLink(atPath:root.path))==nil else{throw TVRecordingError.storage}
        try fm.createDirectory(at:root,withIntermediateDirectories:true)
        let r=try tvRecordingFreshResourceValues(root,forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
        guard r.isDirectory==true,r.isSymbolicLink==false else{throw TVRecordingError.storage}
    }
    private func size(_ url:URL) throws -> Int64 {
        let r=try tvRecordingFreshResourceValues(url,forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard r.isRegularFile==true,r.isSymbolicLink==false,let n=r.fileSize,n>=0 else{throw TVRecordingError.storage};return Int64(n)
    }
    private func read() throws -> [[String:Any]] {
        guard (try? fm.destinationOfSymbolicLink(atPath:registry.path))==nil else{throw TVRecordingError.storage}
        let bytes:Data
        if durable,let stored=defaults.data(forKey:Self.durableRegistryKey){bytes=stored}else{guard fm.fileExists(atPath:registry.path) else{return []};guard try size(registry)<=65536 else{throw TVRecordingError.identity};bytes=try Data(contentsOf:registry)}
        guard bytes.count<=65536,let m=try JSONSerialization.jsonObject(with:bytes) as? [String:Any],Set(m.keys)==Set(["schema","entries"]),["ocf-tvos-managed-visual-audio-v1","ocf-tvos-managed-visual-audio-v2"].contains(m["schema"] as? String ?? ""),let rows=m["entries"] as? [[String:Any]],rows.count<=500 else{throw TVRecordingError.identity}
        var keys=Set<String>()
        for row in rows{guard let key=row["key"] as? String,key.range(of:#"^[a-f0-9]{64}\.(flac|mp3|wav)$"#,options:.regularExpression) != nil,keys.insert(key).inserted,row["title"] is String else{throw TVRecordingError.identity}}
        return rows
    }
    private func write(_ rows:[[String:Any]]) throws {let data=try JSONSerialization.data(withJSONObject:["schema":"ocf-tvos-managed-visual-audio-v2","entries":rows],options:[.sortedKeys]);guard data.count<=65536,rows.count<=500 else{throw TVRecordingError.capacity};if durable{var prospective=defaults.persistentDomain(forName:domainName) ?? [:];prospective[Self.durableRegistryKey]=data;guard try PropertyListSerialization.data(fromPropertyList:prospective,format:.binary,options:0).count<=393216 else{throw TVRecordingError.capacity};defaults.set(data,forKey:Self.durableRegistryKey)}else{try data.write(to:registry,options:.atomic)}}
    private func cleaned(_ title:String)throws->String{let value=title.trimmingCharacters(in:.whitespacesAndNewlines);guard !value.isEmpty,value.count<=120,value.unicodeScalars.allSatisfy({!CharacterSet.controlCharacters.contains($0)}) else{throw TVRecordingError.identity};return value}
    private func duplicateTitle(_ rows:[[String:Any]],_ title:String,excluding key:String)->Bool{rows.contains{row in row["key"] as? String != key && (row["title"] as? String)?.caseInsensitiveCompare(title) == .orderedSame}}
    func save(input:URL,transferRoot:URL,title:String,role:String,format:String,seconds:Double,focusLevel:Int?=nil,expectedKey:String?=nil) throws ->TVVisualAudioLocal {
        guard input.isFileURL,transferRoot.isFileURL,input.resolvingSymlinksInPath().standardizedFileURL.path.hasPrefix(transferRoot.resolvingSymlinksInPath().standardizedFileURL.path+"/"),["signalBed","narration","ambience","completeRecording"].contains(role),["flac","wav","mp3"].contains(format),seconds.isFinite,seconds>0,seconds<=86400,focusLevel==nil || role=="signalBed" && (1...999).contains(focusLevel!) else{throw TVRecordingError.identity}
        try prepare();try Task.checkCancellation();let title=try cleaned(title);let inputBytes=try size(input)
        guard inputBytes>0,inputBytes<=Self.budget else{throw TVRecordingError.capacity}
        var used:Int64=0;for file in try fm.contentsOfDirectory(at:root,includingPropertiesForKeys:nil){let n=try size(file);guard used<=Self.budget-n else{throw TVRecordingError.capacity};used+=n}
        guard used<=Self.budget-inputBytes else{throw TVRecordingError.capacity}
        let partial=root.appendingPathComponent(UUID().uuidString+".part");guard fm.createFile(atPath:partial.path,contents:nil) else{throw TVRecordingError.storage};defer{try? fm.removeItem(at:partial)}
        let reader=try FileHandle(forReadingFrom:input);defer{try? reader.close()};let writer=try FileHandle(forWritingTo:partial);defer{try? writer.close()}
        var sha=SHA256();var actual:Int64=0
        while let data=try reader.read(upToCount:1<<20),!data.isEmpty{try Task.checkCancellation();actual+=Int64(data.count);guard actual<=inputBytes else{throw TVRecordingError.checksum};sha.update(data:data);try writer.write(contentsOf:data)}
        try writer.synchronize();let endInput=try size(input),endPartial=try size(partial);guard actual==inputBytes,endInput==actual,endPartial==actual else{throw TVRecordingError.checksum}
        let digest=sha.finalize().map{String(format:"%02x",$0)}.joined(),key=digest+"."+format
        guard expectedKey==nil || expectedKey==key else{throw TVRecordingError.identity}
        guard !TVOfficialBedCatalog.entries.contains(where:{$0.key==key}) else{throw TVRecordingError.identity}
        var rows=try read();guard !duplicateTitle(rows,title,excluding:key) else{throw TVRecordingError.identity}
        let target=root.appendingPathComponent(key)
        guard (try? fm.destinationOfSymbolicLink(atPath:target.path))==nil else{throw TVRecordingError.storage}
        if let existing=rows.first(where:{$0["key"] as? String==key}){
            guard existing["role"] as? String == role,existing["title"] as? String == title,existing["seconds"] as? Double == seconds,existing["bytes"] as? Int64 == inputBytes,existing["focusLevel"] as? Int == focusLevel else{throw TVRecordingError.identity}
            if !fm.fileExists(atPath:target.path){try Task.checkCancellation();try fm.moveItem(at:partial,to:target)}else{
            guard try size(target)==inputBytes else{throw TVRecordingError.checksum}
            let old=try FileHandle(forReadingFrom:target);defer{try? old.close()};var h=SHA256();var count:Int64=0
            while let chunk=try old.read(upToCount:1<<20),!chunk.isEmpty{try Task.checkCancellation();count+=Int64(chunk.count);guard count<=actual else{throw TVRecordingError.checksum};h.update(data:chunk)}
            guard count==actual,h.finalize().map({String(format:"%02x",$0)}).joined()==digest else{throw TVRecordingError.checksum}
            }
        } else {
            guard !fm.fileExists(atPath:target.path) else{throw TVRecordingError.storage}
            var row:[String:Any]=["key":key,"title":title,"role":role,"sha":digest,"bytes":actual,"seconds":seconds,"standalone":true,"scriptedTake":false];if let focusLevel{row["focusLevel"]=focusLevel};rows.append(row)
            try Task.checkCancellation();try fm.moveItem(at:partial,to:target);do{try write(rows)}catch{try? fm.removeItem(at:target);throw error}
        }
        return TVVisualAudioLocal(offer:TVVisualAudioOffer(key:key,title:title,role:role,sha:digest,bytes:actual,seconds:seconds,origin:"managed",focusLevel:focusLevel),url:target)
    }
    func edit(key:String,title:String,focusLevel:Int?) throws {
        try prepare();var rows=try read();let title=try cleaned(title)
        guard let i=rows.firstIndex(where:{$0["key"] as? String==key}),!duplicateTitle(rows,title,excluding:key),focusLevel==nil || rows[i]["role"] as? String=="signalBed" && (1...999).contains(focusLevel!) else{throw TVRecordingError.identity}
        rows[i]["title"]=title;if let focusLevel{rows[i]["focusLevel"]=focusLevel}else{rows[i].removeValue(forKey:"focusLevel")};try write(rows)
    }
}

/// Mirrors approved source guided route wake ownership: actual visible
/// active/playing visual practice, independent of moving pixels or reduced
/// motion. Genuine background/covered/ended/disposed routes release.
struct TVGuidedDisplayRetention {
    static func holds(foreground:Bool,visible:Bool,active:Bool,playing:Bool)->Bool{foreground && visible && active && playing}
}
/// Source-owned private conversion-box v2 design envelope. Decode only the
/// explicit design supplied by its owner; never read/log unrelated private designs.
struct TVBoxDesign:Equatable {
    struct Paint:Equatable {var title="Celestial",shell="#154862",metal="#edb65d",inside="#153c52",grain="lapis",image=""
        var json:[String:Any]{["title":title,"shell":shell,"metal":metal,"inside":inside,"grain":grain,"image":image]}}
    struct Item:Equatable {var id:String;var label:String;var color:String?;var customLabel=false;var shape:String?;var inscription:String?;var glyph:String?;var image:String?
        var json:[String:Any]{var m:[String:Any]=["id":id,"label":label,"color":color.map{$0 as Any} ?? NSNull()];if customLabel{m["customLabel"]=true};if let shape{m["shape"]=shape};if let inscription{m["inscription"]=inscription};if let glyph{m["glyph"]=glyph};if let image{m["image"]=image};return m}}
    var paint=Paint();var catalog:[Item];var chosen:[Int]
    static func defaults(_ payload:TVGuidedPayload,symbols:[String])->Self {let entries=payload.box.symbols.map{Item(id:$0,label:payload.box.label($0,locale:"en-US"))};return Self(catalog:entries,chosen:symbols.compactMap{key in entries.firstIndex{$0.id==key}})}
    static func validImage(_ raw:String,maxDimension:Int)->Bool{
        if raw.isEmpty{return true};guard raw.utf8.count<=5_000_000,raw.range(of:"^data:image/(webp|png);base64,[a-z0-9+/]+=*$",options:[.regularExpression,.caseInsensitive]) != nil,let comma=raw.firstIndex(of:","),let bytes=Data(base64Encoded:String(raw[raw.index(after:comma)...])),let source=CGImageSourceCreateWithData(bytes as CFData,nil),CGImageSourceGetCount(source)==1,let props=CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [CFString:Any],let width=props[kCGImagePropertyPixelWidth] as? NSNumber,let height=props[kCGImagePropertyPixelHeight] as? NSNumber,width.intValue>0,height.intValue>0,width.intValue<=16384,height.intValue<=16384,Int64(width.intValue)*Int64(height.intValue)<=64_000_000 else{return false}
        let options=[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:maxDimension] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source,0,options) != nil
    }
    static func validLabel(_ s:String)->Bool{!s.isEmpty && s.utf16.count<=32}
    static func validInscription(_ s:String)->Bool{s.utf16.count<=32 && !s.unicodeScalars.contains{$0.value<32}}
    static func validGlyph(_ s:String)->Bool{s.utf16.count<=4}
    func encode()->String? {let m:[String:Any]=["version":2,"paint":paint.json,"catalog":catalog.map{$0.json},"chosen":chosen];guard let data=try? JSONSerialization.data(withJSONObject:m,options:.sortedKeys),data.count<16*1024*1024 else{return nil};return String(data:data,encoding:.utf8)}
    static func decode(_ raw:String,payload:TVGuidedPayload)->Self?{
        guard let data=raw.data(using:.utf8),data.count<16*1024*1024,let m=(try? JSONSerialization.jsonObject(with:data)) as? [String:Any],let version=TVPathsMap.integer(m["version"],1,2),let p=m["paint"] as? [String:Any],let array=m["catalog"] as? [[String:Any]],let indices=m["chosen"] as? [Any],let shell=p["shell"] as? String,let metal=p["metal"] as? String,let inside=p["inside"] as? String,[shell,metal,inside].allSatisfy(TVPathsRecipe.validHex),let grain=p["grain"] as? String,["lapis","wood","marble","custom"].contains(grain) else{return nil}
        let base=payload.box.symbols,builtins=version==1 ? payload.personalBox.legacyCount:base.count,capacity=version==1 ? payload.personalBox.legacyCount:payload.personalBox.trayCapacity
        guard array.count>=builtins,array.count<=builtins+payload.personalBox.personalCapacity,indices.count<=capacity,indices.allSatisfy({TVPathsMap.integer($0,0,array.count-1) != nil}) else{return nil}
        var chosen=indices.compactMap{TVPathsMap.integer($0,0,array.count-1)};guard Set(chosen).count==chosen.count else{return nil};var items=[Item]()
        for (i,row) in array.enumerated(){guard let id=row["id"] as? String,id==(i<builtins ? base[i]:"personal"),let label=row["label"] as? String,validLabel(label) else{return nil};var item=Item(id:id,label:label)
            if let c=row["color"],!(c is NSNull){guard let hex=c as? String,TVPathsRecipe.validHex(hex) else{return nil};item.color=hex};item.customLabel=TVPathsMap.bool(row["customLabel"])==true
            if let shape=row["shape"]{guard version==2,i>=builtins,let v=shape as? String,v.range(of:"^[a-z][a-z0-9_-]{0,31}$",options:.regularExpression) != nil else{return nil};item.shape=v}
            if let inscription=row["inscription"]{guard version==2,i>=builtins,let v=inscription as? String,validInscription(v) else{return nil};item.inscription=v}
            if i>=builtins{guard let glyph=row["glyph"] as? String,validGlyph(glyph) else{return nil};item.glyph=glyph;if let image=row["image"],!(image is NSNull){guard let v=image as? String,validImage(v,maxDimension:320) else{return nil};if !v.isEmpty{item.image=v}}};items.append(item)
        }
        if version==1{items.insert(contentsOf:base.dropFirst(builtins).map{Item(id:$0,label:payload.box.label($0,locale:"en-US"))},at:builtins);chosen=chosen.map{$0<builtins ? $0:$0+base.count-builtins}}
        if let raw=p["image"],!(raw is NSNull),!(raw is String){return nil}
        let image=p["image"] as? String ?? "",title=p["title"] as? String ?? "Saved design"
        guard validImage(image,maxDimension:1024),grain != "custom" || !image.isEmpty else{return nil}
        return Self(paint:Paint(title:title.utf16.count<=64 ? title:"Saved design",shell:shell,metal:metal,inside:inside,grain:grain,image:image),catalog:items,chosen:chosen)
    }
    mutating func toggle(_ i:Int,capacity:Int=13){guard catalog.indices.contains(i) else{return};if let n=chosen.firstIndex(of:i){chosen.remove(at:n)}else if chosen.count<capacity{chosen.append(i)}}
    mutating func appendPersonal(_ item:Item,capacity:Int=13,personalCapacity:Int=12){guard item.id=="personal",catalog.count<13+personalCapacity else{return};catalog.append(item);if chosen.count<capacity{chosen.append(catalog.count-1)}}
    mutating func remove(_ i:Int,payload:TVGuidedPayload){guard catalog.indices.contains(i) else{return};chosen.removeAll{$0==i};if i<payload.box.symbols.count{let id=payload.box.symbols[i];catalog[i]=Item(id:id,label:payload.box.label(id,locale:"en-US"))}else{catalog.remove(at:i);chosen=chosen.map{$0>i ? $0-1:$0}}}
}
/// App-private owner-controlled design persistence. Only the explicit Save
/// action writes; no personal text/images are included in diagnostics.
enum TVBoxDesignStore {
    enum Read {case missing,invalid,valid(TVBoxDesign)}
    static func file()->URL?{FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask).first?.appendingPathComponent("OCFVisualDesign",isDirectory:true).appendingPathComponent("conversion-box.json")}
    static func read(_ payload:TVGuidedPayload)->Read{guard let url=file() else{return .invalid};guard FileManager.default.fileExists(atPath:url.path) else{return .missing};guard let f=try? url.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]),f.isRegularFile==true,f.isSymbolicLink != true,let n=f.fileSize,n<16*1024*1024,let data=try? Data(contentsOf:url),let raw=String(data:data,encoding:.utf8),let design=TVBoxDesign.decode(raw,payload:payload) else{return .invalid};return .valid(design)}
    static func save(_ design:TVBoxDesign,payload:TVGuidedPayload)->Bool{guard let file=file(),let raw=design.encode(),TVBoxDesign.decode(raw,payload:payload)==design,let data=raw.data(using:.utf8) else{return false};do{let directory=file.deletingLastPathComponent();try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700]);try data.write(to:file,options:.atomic);try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:file.path);return true}catch{return false}}
}
#endif
