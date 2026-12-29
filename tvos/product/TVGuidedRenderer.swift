// SPDX-License-Identifier: Apache-2.0
// Native adapter for the already reviewed detailed Stillwater GLB geometry.
// No WebView/JS execution, hidden audio engine, or timer-derived recording cues.
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import SceneKit
import SwiftUI
import UIKit
import simd

@MainActor
final class TVGuidedSceneEngine {
    let scene = SCNScene()
    let camera = SCNNode()
    private let body = SCNNode(), sphere = SCNNode(), torus = SCNNode(), target = SCNNode()
    private let heart = SCNNode()
    private let boxRoot=SCNNode(), boxLid=SCNNode(), boxTokens=SCNNode()
    private let chakras=SCNNode(),systems=SCNNode(),bar=SCNNode(),barFilaments=SCNNode()
    private var chakraCache="",systemCache="",barCache=""
    private var barBytes:Data?
    private var boxLoaded=false
    private var tokenNodes:[String:SCNNode]=[:]
    private var chosenSymbols:[String]=[]
    private var loadedPose: String?
    private var pose: TVGuidedPayload.Pose?
    private var regions: [String] = []
    private let payload: TVGuidedPayload
    private let root: URL

    init(payload: TVGuidedPayload, root: URL) {
        self.payload = payload; self.root = root
        scene.background.contents = UIColor(red: 0.018, green: 0.028, blue: 0.075, alpha: 1)
        for node in [body,sphere,torus,target,heart,boxRoot,chakras,systems,bar,barFilaments,camera] { scene.rootNode.addChildNode(node) }
        boxRoot.addChildNode(boxLid);boxRoot.addChildNode(boxTokens);boxRoot.isHidden=true
        camera.camera = SCNCamera(); camera.camera?.usesOrthographicProjection = true
        camera.camera?.zNear = 0.01; camera.camera?.zFar = 30
        let aim = SCNNode(); aim.position = SCNVector3(0,0.5,0); scene.rootNode.addChildNode(aim)
        camera.constraints = [SCNLookAtConstraint(target: aim)]
        func light(_ position: SCNVector3, _ color: UIColor, _ intensity: CGFloat) {
            let node=SCNNode(); node.light=SCNLight(); node.light?.type = .omni
            node.light?.color=color; node.light?.intensity=intensity; node.position=position
            scene.rootNode.addChildNode(node)
        }
        light(SCNVector3(2,3,3), UIColor(white: 0.95,alpha: 1), 900)
        light(SCNVector3(-2,1,-3), UIColor(red: 0.45, green: 0.72, blue: 1, alpha: 1), 850)
        let ambient=SCNNode(); ambient.light=SCNLight(); ambient.light?.type = .ambient
        ambient.light?.color=UIColor(red: 0.35, green: 0.42, blue: 0.65, alpha: 1)
        ambient.light?.intensity=250; scene.rootNode.addChildNode(ambient)
        heart.geometry=SCNSphere(radius: 0.022); heart.geometry?.materials=[Self.glow(UIColor(red: 1,green: 0.74,blue: 0.41,alpha: 1),alpha: 0.75)]
    }

    private static func vec(_ v: [Double]) -> SIMD3<Float> { SIMD3(Float(v[0]),Float(v[1]),Float(v[2])) }
    private static func color(_ rgba: [Double]) -> UIColor { UIColor(red: CGFloat(rgba[0]),green: CGFloat(rgba[1]),blue: CGFloat(rgba[2]),alpha: CGFloat(rgba[3])) }
    private static func glow(_ color: UIColor, alpha: CGFloat) -> SCNMaterial {
        let m=SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents=color.withAlphaComponent(alpha)
        m.emission.contents=color.withAlphaComponent(alpha); m.blendMode = .add
        m.writesToDepthBuffer=false; m.isDoubleSided=true; return m
    }
    private static func clear(_ node: SCNNode) { node.childNodes.forEach { $0.removeFromParentNode() } }
    private func meshNode(_ mesh: TVGuidedPayload.Mesh, bytes: Data) -> SCNNode? {
        func source(_ r: TVGuidedPayload.BufferRange, _ semantic: SCNGeometrySource.Semantic) -> SCNGeometrySource? {
            guard r.count > 0, r.count <= 300_000, r.offset >= 0, r.offset + r.count*12 <= bytes.count else { return nil }
            return SCNGeometrySource(data: bytes, semantic: semantic, vectorCount: r.count,
                                     usesFloatComponents: true, componentsPerVector: 3,
                                     bytesPerComponent: 4, dataOffset: r.offset, dataStride: 12)
        }
        guard let p=source(mesh.position,.vertex), let n=source(mesh.normal,.normal),
              mesh.indices.count>0, mesh.indices.count%3 == 0, mesh.indices.offset>=0,
              mesh.indices.offset+mesh.indices.count*2<=bytes.count else { return nil }
        var sources=[p,n]
        if let r=mesh.color { guard let c=source(r,.color) else { return nil }; sources.append(c) }
        let indices=bytes.subdata(in: mesh.indices.offset..<(mesh.indices.offset+mesh.indices.count*2))
        let geometry=SCNGeometry(sources: sources,elements:[SCNGeometryElement(data:indices,primitiveType:.triangles,primitiveCount:mesh.indices.count/3,bytesPerIndex:2)])
        let material=SCNMaterial(); material.lightingModel = .physicallyBased
        material.diffuse.contents=Self.color(mesh.material.baseColorFactor)
        material.metalness.contents=mesh.material.metallicFactor; material.roughness.contents=mesh.material.roughnessFactor; material.isDoubleSided=true
        geometry.materials=[material]; let node=SCNNode(geometry:geometry); node.name=mesh.name; return node
    }
    private func selectPose(_ name: String) -> Bool {
        if loadedPose==name { return pose != nil }
        loadedPose=nil; pose=nil; regions=[]
        for node in [body,sphere,torus,target,chakras,systems,barFilaments] { Self.clear(node) };chakraCache="";systemCache="";barCache=""
        guard let data=payload.buffer(name,root:root),let p=payload.poses[name] else { return false }
        let models=p.meshes.compactMap { meshNode($0,bytes:data) }
        guard models.count==4 else { return false }
        for model in models { body.addChildNode(model) }
        pose=p; loadedPose=name
        makeSphere(); makeREBAL(p)
        return true
    }
    private static func lineGeometry(_ paths: [[SIMD3<Float>]], tint: UIColor, alpha: CGFloat) -> SCNGeometry {
        var verts=[SCNVector3](), indices=[UInt32]()
        for path in paths where path.count>1 {
            let start=UInt32(verts.count)
            verts.append(contentsOf:path.map { SCNVector3($0.x,$0.y,$0.z) })
            for i in 1..<path.count { indices.append(start+UInt32(i-1)); indices.append(start+UInt32(i)) }
        }
        let data=indices.withUnsafeBufferPointer { Data(buffer:$0) }
        let g=SCNGeometry(sources:[SCNGeometrySource(vertices:verts)],elements:[SCNGeometryElement(data:data,primitiveType:.line,primitiveCount:indices.count/2,bytesPerIndex:4)])
        g.materials=[glow(tint,alpha:alpha)];return g
    }
    private func makeSphere() {
        // Same 88 strands, 108 segments and angular basis as the reviewed
        // Detailed runtime. Unit geometry scales with source ballEnvelope.
        var gold=[[SIMD3<Float>]](), pearl=[[SIMD3<Float>]]()
        for i in 0..<88 {
            let angle=Double(i)*2.39996, e=cos(Double(i)*4.81)
            let a=SIMD3(Float(cos(angle)),0,Float(sin(angle)))
            let b=SIMD3(Float(-sin(angle)*sin(e)),Float(cos(e)),Float(cos(angle)*sin(e)))
            let path=(0...108).map { j -> SIMD3<Float> in
                let theta=Double(j)*2*Double.pi/108; return a*Float(cos(theta))+b*Float(sin(theta))
            }
            if i%4==0 { pearl.append(path) } else { gold.append(path) }
        }
        sphere.addChildNode(SCNNode(geometry:Self.lineGeometry(gold,tint:UIColor(red:1,green:0.73,blue:0.34,alpha:1),alpha:0.055)))
        sphere.addChildNode(SCNNode(geometry:Self.lineGeometry(pearl,tint:UIColor(red:0.84,green:0.95,blue:1,alpha:1),alpha:0.06)))
    }
    private func makeREBAL(_ p: TVGuidedPayload.Pose) {
        // Source Detailed rebal(): 42 strands x 106 segments. Frame axes
        // come from the actual posture, so lying does not use a standing ring.
        guard let center=p.points["rebal-center"],let ret=p.points["rebal-return"] else { return }
        let origin=Self.vec(center.position),height=Double(simd_length(Self.vec(ret.position)-origin))
        let a=Self.vec(p.frame.leftBody),b=Self.vec(p.frame.upBody),c=Self.vec(p.frame.frontBody)
        func noise(_ n:Double)->Double { let v=sin(n*735.81+2.1)*32653.46; return v-floor(v) }
        var paths=[[SIMD3<Float>]]()
        for i in 0..<42 {
            let t=noise(Double(i)*33+7),k=noise(Double(i)*89.2)
            let angle=2*Double.pi*Double(i)/42, radius=p.frame.fieldRadius*(0.886+0.114*t), rise=0.159+0.050*t
            let path=(0...106).map { j -> SIMD3<Float> in
                let u=0.9*Double(j)/106; let y:Double,r:Double
                if u<0.15 || u>0.75 {
                    let d=u<0.15 ? u/0.15 : (0.9-u)/0.15, h=d*Double.pi/2
                    y=(u<0.15 ? 1 : -1)*(height+rise*sin(h)); r=radius*(0.004+0.376*(1-cos(h)))
                } else {
                    let h=(u-0.15)/0.60*Double.pi
                    r=radius*(0.38+0.62*sin(h)); y=(height+rise)*cos(h)
                }
                let theta=angle+0.43*u+0.07*sin(9*u+6*k)
                let x=r*cos(theta),z=r*sin(theta)-0.011*pow(1-u,12)
                return a*Float(x)+b*Float(y)+c*Float(z)
            }
            paths.append(path)
        }
        torus.simdPosition=origin
        torus.addChildNode(SCNNode(geometry:Self.lineGeometry(paths,tint:UIColor(red:0.25,green:0.92,blue:0.85,alpha:1),alpha:0.12)))
    }
    private func setRegions(_ ids:[String],pose:TVGuidedPayload.Pose) {
        if regions==ids {return}; regions=ids; Self.clear(target)
        for id in ids {
            guard let point=pose.points[id] else { continue }
            let shape=SCNSphere(radius:0.055);shape.materials=[Self.glow(UIColor(red:0.42,green:0.95,blue:0.83,alpha:1),alpha:0.32)]
            let node=SCNNode(geometry:shape);node.simdPosition=Self.vec(point.position);target.addChildNode(node)
        }
    }
    private func prepareBox() -> Bool {
        if boxLoaded { return true }
        guard let bytes=payload.boxBuffer("box",root:root),let tokenBytes=payload.boxBuffer("tokens",root:root) else { return false }
        // Source chamber(): translate to real hinge, rotate -105°, translate back.
        let pivot=SIMD3<Float>(0,1.16,-1.01)
        boxLid.simdPosition=pivot
        for group in payload.box.box.groups {
            for mesh in group.meshes {
                guard let node=meshNode(mesh,bytes:bytes) else {return false}
                if group.id.hasPrefix("Lid") { node.simdPosition = -pivot;boxLid.addChildNode(node) }
                else { boxRoot.addChildNode(node) }
            }
        }
        // Native instances preserve each exact symbol's source mesh materials,
        // center and extent (no approximate proxy icons). Reuse nodes on seeks.
        for group in payload.box.tokens.groups {
            let node=SCNNode()
            for mesh in group.meshes {
                guard let part=meshNode(mesh,bytes:tokenBytes) else { return false }
                part.simdPosition = -Self.vec(group.center);node.addChildNode(part)
            }
            tokenNodes[group.id]=node
        }
        boxLoaded=true;return true
    }
    private func renderBox(_ sample:TVGuidedSample, symbols:[String], yaw:Double,zoom:Double,reduced:Bool)->Bool {
        guard prepareBox() else { return false };boxRoot.isHidden=false
        let choice=symbols.isEmpty ? payload.box.defaultSymbols : symbols
        guard choice.count<=13,Set(choice).count==choice.count,choice.allSatisfy({tokenNodes[$0] != nil}) else { return false }
        if chosenSymbols != choice {
            Self.clear(boxTokens); chosenSymbols=choice
            for id in choice { if let node=tokenNodes[id] { boxTokens.addChildNode(node) } }
        }
        let frame=TVGuidedBoxState.frame(phase:sample.phase,progress:sample.extent,count:choice.count,reduced:reduced)
        boxLid.eulerAngles.x=Float(-frame.openness*105*Double.pi/180)
        for (i,id) in choice.enumerated() {
            guard let node=tokenNodes[id],let group=payload.box.tokens.groups.first(where:{$0.id==id}) else { return false }
            let t=frame.progresses[i];node.isHidden=t<=0
            if t<=0 {continue}
            let x=i<8 ? [-0.31,0.31,-0.93,0.93][i%4] : [-0.54,0.54,-1.08,1.08,0][i-8]
            let z=i<4 ? -0.48 : i<8 ? 0 : 0.48
            let fly=reduced ? 1 : TVGuidedBoxState.ease((t-0.40)/0.60)
            let size=(0.87+(0.381-0.87)*fly)*(reduced ? 1 : TVGuidedBoxState.ease(t/0.24))
            let factor=Float(Swift.max(0.0001,size)/(group.extent.max() ?? 1))
            node.simdPosition=SIMD3(Float(x*fly),Float(1.93+(group.rest-1.93)*fly+0.09*sin(fly*Double.pi)),Float(0.37+(z-0.37)*fly))
            node.simdScale=SIMD3(repeating:factor)
            let turn=Float(-yaw*(1-fly)-0.34*sin(2*Double.pi*t)*(1-fly))
            node.simdOrientation=simd_quatf(angle:turn,axis:SIMD3(0,1,0))*simd_quatf(angle:Float(-0.23-0.42*fly),axis:SIMD3(1,0,0))
        }
        let angle=yaw-0.36,here=1-pow(1-frame.openness,2),center=SIMD3<Float>(0,Float(1+0.47*here),0)
        camera.constraints?.forEach { ($0 as? SCNLookAtConstraint)?.target?.simdPosition=center }
        camera.simdPosition=center+SIMD3(Float(sin(angle)*6),3.0,Float(cos(angle)*6))
        camera.camera?.orthographicScale=(4.8+here)/zoom
        return true
    }
    private static func tint(_ rgb:[Double])->UIColor { UIColor(red:CGFloat(rgb[0]),green:CGFloat(rgb[1]),blue:CGFloat(rgb[2]),alpha:1) }
    private static func hex(_ value:String)->UIColor {
        let n=UInt32(value.dropFirst(),radix:16) ?? 0xFFFFFF
        return UIColor(red:CGFloat((n>>16)&255)/255,green:CGFloat((n>>8)&255)/255,blue:CGFloat(n&255)/255,alpha:1)
    }
    private func showMap(pose name:String,mode:String,region:String)->Bool {
        guard let p=pose else{return false};systems.isHidden=false
        let key=name+":"+mode
        if systemCache != key {
            guard let art=payload.bodyMap(name,mode,root:root) else{return false}
            Self.clear(systems)
            // Keep exact source lines and alpha/colors; group identical
            // materials so native draw calls do not scale with every path.
            var paths:[String:[[SIMD3<Float>]]]=[:],palette:[String:TVGuidedPayload.SystemArtwork.Line]=[:]
            for line in art.lines {
                let k="\(line.color)-\(line.alpha)"; paths[k,default:[]].append(line.path.map(Self.vec));palette[k]=line
            }
            for k in paths.keys.sorted() {
                if let value=paths[k],let material=palette[k] {systems.addChildNode(SCNNode(geometry:Self.lineGeometry(value,tint:Self.tint(material.color),alpha:CGFloat(material.alpha))))}
            }
            for light in art.lights {
                let marker=SCNSphere(radius:CGFloat(light.size*0.13));marker.segmentCount=8
                marker.materials=[Self.glow(Self.tint(light.color),alpha:CGFloat(light.alpha))]
                let node=SCNNode(geometry:marker);node.simdPosition=Self.vec(light.p);systems.addChildNode(node)
            }
            systemCache=key
        }
        setRegions(region=="all" ? [] : [region],pose:p);target.isHidden=region=="all"
        return true
    }
    private func showChakras(pose name:String,selected:String,seconds:Double,reduced:Bool)->Bool {
        guard let p=pose else{return false};chakras.isHidden=false
        let ids=["chakra-root","chakra-sacral","chakra-solar-plexus","chakra-heart","chakra-throat","chakra-third-eye","chakra-crown"]
        let key=name+":"+selected
        if chakraCache != key {
            Self.clear(chakras)
            for id in ids where selected=="all" || selected==id {
                guard let c=p.points[id],let display=c.display,let axis=c.axis,let color=c.color else{return false}
                let solo=selected==id, size=solo ? 0.061 : id=="chakra-third-eye" ? 0.024 : 0.032
                let a=Self.vec(axis),u=Self.vec(p.frame.leftBody),v=simd_cross(a,u),tint=Self.hex(color)
                let node=SCNNode();node.name=id;node.simdPosition=Self.vec(solo && (id=="chakra-root" || id=="chakra-crown") ? c.position : display)
                var curves=[[SIMD3<Float>]]()
                if solo {
                    // Original 13 outward spirals / 39 samples and axis-aligned funnel.
                    for i in 0..<13 {
                        curves.append((0...39).map{j in let t=Double(j)/39,angle=Double(i)*2*Double.pi/13-4.4*t,r=size*pow(t,1.46)
                            return u*Float(r*cos(angle))+v*Float(r*sin(angle))+a*Float(size*1.75*t)
                        })
                    }
                } else {
                    let radius=size*0.61
                    curves=[(0...40).map{j in let angle=2*Double.pi*Double(j)/40,k=radius*(0.91+0.09*cos(angle*8));return SIMD3(Float(cos(angle)*k),Float(sin(angle)*k),0)}]
                    node.constraints=[SCNBillboardConstraint()]
                }
                node.addChildNode(SCNNode(geometry:Self.lineGeometry(curves,tint:tint,alpha:solo ? 0.5 : 0.48)))
                let glowShape=SCNSphere(radius:CGFloat(size*0.66));glowShape.materials=[Self.glow(tint,alpha:0.7)]
                let light=SCNNode(geometry:glowShape);light.simdPosition=Self.vec(display)-node.simdPosition
                node.addChildNode(light);chakras.addChildNode(node)
            }
            chakraCache=key
        }
        let t=reduced ? 0 : seconds
        for node in chakras.childNodes {
            let scale=Float(1+0.052*sin(t*1.75));node.simdScale=SIMD3(repeating:scale)
            if selected != "all",let id=node.name,let c=p.points[id],let axis=c.axis {node.simdOrientation=simd_quatf(angle:Float(t*0.79),axis:simd_normalize(Self.vec(axis)))}
        }
        return true
    }
    private func showBar(pose name:String,hand:String,seconds:Double,reduced:Bool,closeup:Bool,yaw:Double,zoom:Double)->Bool {
        if barBytes==nil {barBytes=payload.barBuffer(root:root)}
        guard let data=barBytes,let record=payload.modules.barRecords[name+":"+hand+":"+(reduced ? "still" : "motion")],
              let sample=TVGuidedPayload.BarSample.read(data,record:record,seconds:seconds) else{return false}
        let key=name+":"+hand+":"+String(Int((seconds*30).rounded()))+":"+String(reduced)
        bar.isHidden=sample.live<=0;barFilaments.isHidden=bar.isHidden
        if barCache != key {
            barCache=key;Self.clear(barFilaments)
            // Exact authored mesh topology and normal attributes; transform
            // from source capsule local coordinates at the source 30fps frame.
            let mesh=payload.modules.barMesh;var points=[SCNVector3](),normals=[SCNVector3]()
            for i in stride(from:0,to:mesh.pos.count,by:3) {
                let n=sample.axis*mesh.normal[i]+sample.up*mesh.normal[i+1]+sample.forward*mesh.normal[i+2]
                let p=sample.center+sample.axis*(mesh.pos[i]*sample.half)+n*sample.radius
                points.append(SCNVector3(p.x,p.y,p.z));normals.append(SCNVector3(n.x,n.y,n.z))
            }
            let index=mesh.indices.withUnsafeBufferPointer{Data(buffer:$0)}
            let geom=SCNGeometry(sources:[SCNGeometrySource(vertices:points),SCNGeometrySource(normals:normals)],elements:[SCNGeometryElement(data:index,primitiveType:.triangles,primitiveCount:mesh.indices.count/3,bytesPerIndex:4)])
            let color=UIColor(red:CGFloat(sample.color.x),green:CGFloat(sample.color.y),blue:CGFloat(sample.color.z),alpha:1)
            geom.materials=[Self.glow(color,alpha:CGFloat(sample.power))];bar.geometry=geom
            let tau=Float(2*Double.pi)
            func point(_ f:Float,_ r:Float,_ a:Float)->SIMD3<Float> {sample.center+sample.axis*((f*2-1)*sample.half)+sample.up*(r*cos(a))+sample.forward*(r*sin(a))}
            if sample.stretch>0.04 {
                var paths=[[SIMD3<Float>]]()
                for j in 0..<10 {paths.append((0...72).map{i in let u=Float(i)/72,theta=(u*(1.3+sample.accel*0.75)+Float(j)/10+sample.stream*0.24)*tau,r=sample.radius*(1.07+0.14*sin(u*8+Float(j)*2))+0.0015;return point(u,r,theta)})}
                barFilaments.addChildNode(SCNNode(geometry:Self.lineGeometry(paths,tint:color,alpha:CGFloat(sample.power*(0.095+0.08*sample.accel)*sample.form))))
            }
            func noise(_ i:Double)->Double {let v=sin(47.57*i+2.8)*8354.22;return v-floor(v)}
            let t=Double(sample.referenceTime),field=TVGuidedBoxState.ease((t-57)/2.3)*(1-TVGuidedBoxState.ease((t-64.5)/2.5))
            if field>0 {
                var paths=[[SIMD3<Float>]]()
                for j in 0..<21 {paths.append((0...80).map{i in let u=Float(i)/80,r=sample.radius+Float(0.012+0.019*noise(Double(j*5)))*sin(Float.pi*u),theta=tau*Float(j)/21+tau*(u*1.44-sample.stream*0.34);return point(u,r,theta)})}
                barFilaments.addChildNode(SCNNode(geometry:Self.lineGeometry(paths,tint:color,alpha:CGFloat(0.22*field))))
            }
            if sample.release>0 {
                var paths=[[SIMD3<Float>]]()
                for j in 0..<7 {let rate=(Float(j)/7+sample.stream*0.055).truncatingRemainder(dividingBy:1),r=0.025+rate*0.16
                    paths.append((0...68).map{i in let u=tau*Float(i)/68;return sample.center+sample.axis*(sample.half*1.1*cos(u))+sample.up*(r*sin(u))+sample.forward*(0.5*r*cos(u))})}
                barFilaments.addChildNode(SCNNode(geometry:Self.lineGeometry(paths,tint:color,alpha:CGFloat(0.15*sample.release))))
            }
        }
        if closeup && sample.cameraMix>0 {
            let mix=sample.cameraMix
            camera.constraints?.forEach{c in if let look=c as? SCNLookAtConstraint,let target=look.target{target.simdPosition=target.simdPosition*(1-mix)+sample.center*mix}}
            camera.camera?.orthographicScale=(camera.camera?.orthographicScale ?? 2)*(1-Double(mix)*0.7)
        }
        return true
    }
    func renderManual(mode:String, pose name:String, seconds:Double, duration:Double, chakra:String, system:String, region:String, hand:String, closeup:Bool, yaw:Double,zoom:Double,symbols:[String],reduced:Bool)->Bool {
        let t=reduced ? 0 : seconds
        var sample=TVGuidedSample(scene:.body,phase:"manual",extent:0,rebalOverlay:false,motionSeconds:t,regions:[])
        if mode=="rebal" {sample=TVGuidedSample(scene:.rebal,phase:"manual",extent:0,rebalOverlay:false,motionSeconds:t,regions:[])}
        if mode=="ball" {
            let p=min(26000,max(0,seconds/duration*26000));let extent:Double,overlay:Bool
            if p<3120 || p>=25480{extent=0;overlay=false}else if p<10920{extent=(p-3120)/7800;overlay=false}else if p<21320{extent=1;overlay=true}else{extent=1-(p-21320)/4160;overlay=true}
            sample=TVGuidedSample(scene:.energyBall,phase:"manual",extent:reduced ? (extent>=0.5 ? 1:0):extent,rebalOverlay:overlay,motionSeconds:t,regions:[])
        }
        if mode=="box" {
            let p=min(1,max(0,seconds/duration))*Double(symbols.count+2)+min(1,max(0,seconds/duration))*0.5
            let n=Double(symbols.count);let phase=p<1 ? "open" : p<n+1 ? "place":"close";let progress=phase=="open" ? p:phase=="place" ? (p-1)/n:(p-n-1)/1.5
            sample=TVGuidedSample(scene:.conversionBox,phase:phase,extent:progress,rebalOverlay:false,motionSeconds:t,regions:[])
        }
        guard render(sample,pose:name,yaw:yaw,zoom:zoom,symbols:symbols,reduced:reduced) else{return false}
        if mode=="map" {return showMap(pose:name,mode:system,region:region)}
        if mode=="chakras" {return showChakras(pose:name,selected:chakra,seconds:seconds,reduced:reduced)}
        if mode=="bar" {return showBar(pose:name,hand:hand,seconds:seconds,reduced:reduced,closeup:closeup,yaw:yaw,zoom:zoom)}
        return true
    }
    func render(_ sample:TVGuidedSample, pose name:String, yaw:Double, zoom:Double, symbols:[String], reduced:Bool) -> Bool {
        let visible=sample.scene == .body || sample.scene == .energyBall || sample.scene == .rebal
        for node in [body,sphere,torus,target,heart,boxRoot,chakras,systems,bar,barFilaments] { node.isHidden = true }
        if sample.scene == .conversionBox { return renderBox(sample,symbols:symbols,yaw:yaw,zoom:zoom,reduced:reduced) }
        guard visible else { return true }
        guard selectPose(name),let p=pose else { return false }
        body.isHidden=false; setRegions(sample.regions,pose:p);target.isHidden=sample.regions.isEmpty
        let lo=Self.vec(p.boundsMin),hi=Self.vec(p.boundsMax), center=(lo+hi)*0.5
        let dimension=Double(simd_length(hi-lo)); let radius=max(p.frame.sphereRadius,p.sphereBound*1.10)
        camera.constraints?.forEach { constraint in (constraint as? SCNLookAtConstraint)?.target?.simdPosition=center }
        camera.simdPosition=center + SIMD3(Float(sin(yaw)*4),1.5,Float(cos(yaw)*4))
        camera.camera?.orthographicScale=Swift.max(dimension,radius*2.7)*1.15/zoom
        if sample.scene == .energyBall,let seed=p.points["energy-ball-seed"],let centerPoint=p.points["energy-ball-center"] {
            let t=sample.extent,first=Swift.min(1,t/0.78),finalRadius=radius*1.18
            let r=t<=0.78 ? 0.041+first*(radius-0.041) : radius+(t-0.78)/0.22*(finalRadius-radius)
            sphere.simdPosition=Self.vec(seed.position)*(1-Float(first))+Self.vec(centerPoint.position)*Float(first)
            sphere.simdScale=SIMD3(repeating:Float(r));sphere.eulerAngles.y=Float(-sample.motionSeconds*0.093)
            sphere.opacity=CGFloat(0.11+0.89*t);sphere.isHidden=false
            heart.simdPosition=Self.vec(seed.position);heart.isHidden=false
        }
        if sample.scene == .rebal || sample.rebalOverlay {
            torus.isHidden=false;torus.simdOrientation=simd_quatf(angle:Float(-2*Double.pi*sample.motionSeconds/p.frame.loopSeconds),axis:simd_normalize(Self.vec(p.frame.upBody)))
        }
        return true
    }
}

struct TVGuidedSceneSurface: UIViewRepresentable {
    let engine: TVGuidedSceneEngine
    let sample: TVGuidedSample
    let pose: String
    let yaw: Double
    let zoom: Double
    let symbols: [String]
    let reduced: Bool
    let onFailure: () -> Void
    func makeUIView(context: Context) -> SCNView {
        let v=SCNView(frame:.zero);v.scene=engine.scene;v.pointOfView=engine.camera
        v.rendersContinuously=false;v.isPlaying=false;v.antialiasingMode = .multisampling4X
        v.allowsCameraControl=false;v.isUserInteractionEnabled=false;return v
    }
    func updateUIView(_ view:SCNView,context:Context) {
        if !engine.render(sample,pose:pose,yaw:yaw,zoom:zoom,symbols:symbols,reduced:reduced) { DispatchQueue.main.async(execute:onFailure) };view.setNeedsDisplay()
    }
}
#endif
