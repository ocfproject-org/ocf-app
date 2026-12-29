// SPDX-License-Identifier: Apache-2.0
// Native adapter for the already reviewed detailed Stillwater GLB geometry.
// No WebView/JS execution, hidden audio engine, or timer-derived recording cues.
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import SceneKit
import SwiftUI
import UIKit
import ImageIO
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
    private var chosenSymbols:[String]=[]
    private var designNodes=[String:SCNNode](),designGroups=[String:TVGuidedPayload.BoxGroup]()
    private var boxMaterials=[String:[SCNMaterial]]()
    private var lastDesign:TVBoxDesign?
    private var lastPaint:TVBoxDesign.Paint?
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
    private func meshNode(_ mesh: TVGuidedPayload.Mesh, bytes: Data,uvMode:String?=nil) -> SCNNode? {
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
        if let mode=uvMode {
            let coordinates=bytes.withUnsafeBytes{(raw:UnsafeRawBufferPointer)->[CGPoint] in
                func f(_ offset:Int)->Double{Double(Float(bitPattern:UInt32(littleEndian:raw.loadUnaligned(fromByteOffset:offset,as:UInt32.self))))}
                return (0..<mesh.position.count).map{ i in let a=mesh.position.offset+i*12,b=mesh.normal.offset+i*12,x=f(a),y=f(a+4),z=f(a+8),nx=f(b),ny=f(b+4)
                    if mode=="stamp"{return CGPoint(x:x+0.5,y:0.5-y)}
                    if abs(ny)>0.62{return CGPoint(x:x/3.14+0.5,y:(ny>=0 ? z:-z)/1.94+0.5)}
                    if abs(nx)>0.68{return CGPoint(x:z/1.94+0.5,y:-(y-0.63)+0.5)}
                    return CGPoint(x:x/3.14+0.5,y:-(y-0.63)+0.5)
                }
            };sources.append(SCNGeometrySource(textureCoordinates:coordinates))
            if mode=="skin"{let baseCoordinates=bytes.withUnsafeBytes{(raw:UnsafeRawBufferPointer)->[CGPoint] in
                func f(_ offset:Int)->Double{Double(Float(bitPattern:UInt32(littleEndian:raw.loadUnaligned(fromByteOffset:offset,as:UInt32.self))))}
                return (0..<mesh.position.count).map{i in let a=mesh.position.offset+i*12,b=mesh.normal.offset+i*12,x=f(a),y=f(a+4),z=f(a+8),nx=f(b),ny=f(b+4);let v=abs(ny)>0.62 ? SIMD2(x,z):abs(nx)>0.68 ? SIMD2(z,y):SIMD2(x,y);return CGPoint(x:v.x/4+0.5,y:v.y/4+0.5)}
            };sources.append(SCNGeometrySource(textureCoordinates:baseCoordinates))}
        }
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
        guard let bytes=payload.boxBuffer("box",root:root) else { return false }
        // Source chamber(): translate to real hinge, rotate -105°, translate back.
        let pivot=SIMD3<Float>(0,1.16,-1.01)
        boxLid.simdPosition=pivot
        for group in payload.box.box.groups {
            for mesh in group.meshes {
                guard let node=meshNode(mesh,bytes:bytes,uvMode:(["shell","inset"].contains(mesh.name.lowercased()) ? "skin":nil)) else {return false}
                if let material=node.geometry?.firstMaterial{boxMaterials[group.id,default:[]].append(material)}
                if group.id.hasPrefix("Lid") { node.simdPosition = -pivot;boxLid.addChildNode(node) }
                else { boxRoot.addChildNode(node) }
            }
        }
        boxLoaded=true;return true
    }
    private func configureDesign(_ design:TVBoxDesign)->Bool {
        if lastDesign==design{return true}
        guard prepareBox(),let tokens=payload.boxBuffer("tokens",root:root),let personal=payload.personalBuffer(root:root) else{return false}
        designNodes.removeAll();designGroups.removeAll();Self.clear(boxTokens);chosenSymbols=[]
        if lastPaint != design.paint {
            let custom=design.paint.grain=="custom" ? TVBoxStamp.customSkin(design.paint):nil
            if design.paint.grain=="custom" && custom==nil{return false}
            guard let noise=payload.boxNoise(root:root) else{return false}
            let shell=custom==nil ? TVBoxStamp.finish(design.paint,noise:noise,inset:false):custom
            let inset=custom==nil ? TVBoxStamp.finish(design.paint,noise:noise,inset:true):TVBoxStamp.customSkin(design.paint,shade:0.78)
            guard let shell,let inset else{return false}
            for (key,materials) in boxMaterials {
                for material in materials {
                    if key.lowercased().contains("shell") || key.lowercased().contains("inset"){material.diffuse.contents=key.lowercased().contains("inset") ? inset:shell;material.diffuse.mappingChannel=custom==nil ? 1:0}
                    else if key.lowercased().contains("lining"){material.diffuse.contents=Self.hex(design.paint.inside)}
                    else if key.lowercased().contains("gold"){material.diffuse.contents=Self.hex(design.paint.metal)}
                }
            };lastPaint=design.paint
        }
        for i in design.chosen {
            guard design.catalog.indices.contains(i) else{return false};let item=design.catalog[i],key="design-"+String(i),node=SCNNode()
            let source:TVGuidedPayload.BoxGroup?,bytes:Data,template:TVGuidedPayload.PersonalBox.Template?
            if item.id=="personal"{template=payload.personalBox.template(item.shape ?? "coin");source=payload.personalBox.groups.first{$0.id==template?.id};bytes=personal}else{template=nil;source=payload.box.tokens.groups.first{$0.id==item.id};bytes=tokens}
            guard let source else{return false}
            for mesh in source.meshes {
                let stamp=mesh.name=="stamp" && item.id=="personal"
                guard let part=meshNode(mesh,bytes:bytes,uvMode:stamp ? "stamp":nil) else{return false};part.simdPosition = -Self.vec(source.center)
                if let material=part.geometry?.firstMaterial {
                    if let color=item.color,!mesh.name.lowercased().contains("gold"),mesh.name != "Ink" {
                        let base=mesh.material.baseColorFactor;let tint=Self.hex(color);var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=0;tint.getRed(&r,green:&g,blue:&b,alpha:&a);let f=item.id=="personal" ? 1.0:0.78
                        material.diffuse.contents=UIColor(red:base[0]*(1-f)+r*f,green:base[1]*(1-f)+g*f,blue:base[2]*(1-f)+b*f,alpha:1)
                    }
                    if stamp{guard let template,let image=TVBoxStamp.make(item,template:template,base:material.diffuse.contents as? UIColor ?? Self.color(mesh.material.baseColorFactor)) else{return false};material.diffuse.contents=image}
                }
                node.addChildNode(part)
            }
            designNodes[key]=node;designGroups[key]=source
        }
        lastDesign=design;return true
    }
    private func renderBox(_ sample:TVGuidedSample, symbols:[String], design:TVBoxDesign?=nil, yaw:Double,zoom:Double,reduced:Bool)->Bool {
        guard prepareBox() else { return false };boxRoot.isHidden=false
        let current=design ?? TVBoxDesign.defaults(payload,symbols:symbols.isEmpty ? payload.box.defaultSymbols:symbols)
        guard configureDesign(current) else{return false}
        let choice=current.chosen.map{"design-"+String($0)}
        guard choice.count<=13,Set(choice).count==choice.count,choice.allSatisfy({designNodes[$0] != nil}) else{return false}
        if chosenSymbols != choice {
            Self.clear(boxTokens); chosenSymbols=choice
            for id in choice { if let node=designNodes[id] { boxTokens.addChildNode(node) } }
        }
        let frame=TVGuidedBoxState.frame(phase:sample.phase,progress:sample.extent,count:choice.count,reduced:reduced)
        boxLid.eulerAngles.x=Float(-frame.openness*105*Double.pi/180)
        for (i,id) in choice.enumerated() {
            guard let node=designNodes[id],let group=designGroups[id] else{return false}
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
    func renderManual(mode:String, pose name:String, seconds:Double, duration:Double, chakra:String, system:String, region:String, hand:String, closeup:Bool, yaw:Double,zoom:Double,symbols:[String],design:TVBoxDesign?=nil,reduced:Bool)->Bool {
        let t=reduced ? 0 : seconds
        var sample=TVGuidedSample(scene:.body,phase:"manual",extent:0,rebalOverlay:false,motionSeconds:t,regions:[])
        if mode=="rebal" {sample=TVGuidedSample(scene:.rebal,phase:"manual",extent:0,rebalOverlay:false,motionSeconds:t,regions:[])}
        if mode=="ball" {
            let p=min(26000,max(0,seconds/duration*26000));let extent:Double,overlay:Bool
            if p<3120 || p>=25480{extent=0;overlay=false}else if p<10920{extent=(p-3120)/7800;overlay=false}else if p<21320{extent=1;overlay=true}else{extent=1-(p-21320)/4160;overlay=true}
            sample=TVGuidedSample(scene:.energyBall,phase:"manual",extent:reduced ? (extent>=0.5 ? 1:0):extent,rebalOverlay:overlay,motionSeconds:t,regions:[])
        }
        if mode=="box" {
            let n=Double(design?.chosen.count ?? symbols.count),p=min(1,max(0,seconds/duration))*(n+2.5)
            let phase=p<1 ? "open" : p<n+1 ? "place":"close";let progress=phase=="open" ? p:phase=="place" ? (p-1)/n:(p-n-1)/1.5
            sample=TVGuidedSample(scene:.conversionBox,phase:phase,extent:progress,rebalOverlay:false,motionSeconds:t,regions:[])
        }
        guard render(sample,pose:name,yaw:yaw,zoom:zoom,symbols:symbols,design:design,reduced:reduced) else{return false}
        if mode=="map" {return showMap(pose:name,mode:system,region:region)}
        if mode=="chakras" {return showChakras(pose:name,selected:chakra,seconds:seconds,reduced:reduced)}
        if mode=="bar" {return showBar(pose:name,hand:hand,seconds:seconds,reduced:reduced,closeup:closeup,yaw:yaw,zoom:zoom)}
        return true
    }
    func render(_ sample:TVGuidedSample, pose name:String, yaw:Double, zoom:Double, symbols:[String], design:TVBoxDesign?=nil,reduced:Bool) -> Bool {
        let visible=sample.scene == .body || sample.scene == .energyBall || sample.scene == .rebal
        for node in [body,sphere,torus,target,heart,boxRoot,chakras,systems,bar,barFilaments] { node.isHidden = true }
        if sample.scene == .conversionBox { return renderBox(sample,symbols:symbols,design:design,yaw:yaw,zoom:zoom,reduced:reduced) }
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
    var design:TVBoxDesign?=nil
    let reduced: Bool
    let onFailure: () -> Void
    func makeUIView(context: Context) -> SCNView {
        let v=SCNView(frame:.zero);v.scene=engine.scene;v.pointOfView=engine.camera
        v.rendersContinuously=false;v.isPlaying=false;v.antialiasingMode = .multisampling4X
        v.allowsCameraControl=false;v.isUserInteractionEnabled=false;return v
    }
    func updateUIView(_ view:SCNView,context:Context) {
        if !engine.render(sample,pose:pose,yaw:yaw,zoom:zoom,symbols:symbols,design:design,reduced:reduced) { DispatchQueue.main.async(execute:onFailure) };view.setNeedsDisplay()
    }
}
/// Source objectSurface 512-square stamp, preserving safe area and original
/// motif/ink/text/image semantics. Native font/raster and SceneKit light
/// rendering may differ; original custom GL shading remains unqualified.
private enum TVBoxStamp {
    static func color(_ hex:String)->UIColor{let n=UInt32(hex.dropFirst(),radix:16) ?? 0xFFFFFF;return UIColor(red:CGFloat((n>>16)&255)/255,green:CGFloat((n>>8)&255)/255,blue:CGFloat(n&255)/255,alpha:1)}
    static func image(_ raw:String,max:Int)->UIImage?{guard !raw.isEmpty,TVBoxDesign.validImage(raw,maxDimension:max),let comma=raw.firstIndex(of:","),let data=Data(base64Encoded:String(raw[raw.index(after:comma)...])),let src=CGImageSourceCreateWithData(data as CFData,nil),let cg=CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:max] as CFDictionary) else{return nil};return UIImage(cgImage:cg)}
    static func make(_ item:TVBoxDesign.Item,template:TVGuidedPayload.PersonalBox.Template,base:UIColor)->UIImage?{
        guard template.label.count==4 else{return nil};let picture=item.image.flatMap{image($0,max:320)},inkBase=color(item.color ?? template.color);var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=0;inkBase.getRed(&r,green:&g,blue:&b,alpha:&a)
        if item.image != nil && picture==nil{return nil}
        let light=picture != nil || 0.213*r+0.715*g+0.072*b<0.57,ink=color(light ? "#fff8e6":"#12283b"),format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=true
        return UIGraphicsImageRenderer(size:CGSize(width:512,height:512),format:format).image{out in
            let c=out.cgContext;base.setFill();c.fill(CGRect(x:0,y:0,width:512,height:512))
            if let picture{let k=512/min(picture.size.width,picture.size.height);picture.draw(in:CGRect(x:(512-k*picture.size.width)/2,y:(512-k*picture.size.height)/2,width:k*picture.size.width,height:k*picture.size.height))}
            else{
                c.saveGState();c.setFillColor(ink.cgColor);c.setStrokeColor(ink.cgColor);c.setLineWidth(5);c.setLineCap(.round);c.setLineJoin(.round)
                func circle(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ color:UIColor){c.setFillColor(color.cgColor);c.fillEllipse(in:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))}
                switch template.decor {
                case "eyelet":circle(91,256,24,color("#ffda90"));circle(91,256,14,color("#162433"))
                case "list":c.fill(CGRect(x:188,y:41,width:136,height:22));for y in [148.0,244,340]{c.stroke(CGRect(x:102,y:y,width:32,height:32));c.beginPath();c.move(to:CGPoint(x:111,y:y+14));c.addLine(to:CGPoint(x:120,y:y+24));c.addLine(to:CGPoint(x:140,y:y-6));c.strokePath()}
                case "bricks":c.setAlpha(0.25);for i in 0..<5{let y=66+i*95;c.fill(CGRect(x:0,y:y,width:512,height:5));for x in stride(from:(i%2)*85,to:512,by:170){c.fill(CGRect(x:x,y:y,width:5,height:95))}}
                case "moon":circle(256,111,47,color("#ffdc94"));circle(277,93,39,base);for (x,y,r) in [(331.0,125.0,6.0),(306,82,4),(177,154,5),(171,118,3),(268,429,4)]{circle(x,y,r,color("#ffdc94"))}
                default:break
                };c.restoreGState()
            }
            let inscription=item.inscription?.trimmingCharacters(in:.whitespacesAndNewlines) ?? "",text=inscription.isEmpty ? (picture==nil ? item.glyph ?? "✦":""):inscription
            if text.isEmpty{return}
            let w=template.label[2]*512,h=template.label[3]*512,cx=256+template.label[0]*512,cy=256-template.label[1]*512
            func width(_ text:String,_ font:UIFont)->Double{(text as NSString).size(withAttributes:[.font:font]).width}
            var lines=[text],font=UIFont.boldSystemFont(ofSize:12),spacing=14.0,found=false
            for split in [false,true] {
                if found{break};for size in stride(from:min(150,Int(floor(h*0.85))),through:split ? 8:32,by:-2){let f=UIFont.boldSystemFont(ofSize:CGFloat(size));var candidates=[String](),line="",failed=false
                    for word in text.split(whereSeparator:{$0.isWhitespace}).map(String.init){let joined=line.isEmpty ? word:line+" "+word;if width(joined,f)<=w{line=joined;continue};if !line.isEmpty{candidates.append(line)};if width(word,f)<=w{line=word;continue};if !split{failed=true;break};line="";for glyph in word{let next=line+String(glyph);if !line.isEmpty && width(next,f)>w{candidates.append(line);line=""};line+=String(glyph)}}
                    if !line.isEmpty{candidates.append(line)};if !failed && candidates.count<=3 && Double(candidates.count*size)*1.17<=h{lines=candidates;font=f;spacing=Double(size)*1.17;found=true;break}
                }
            }
            if picture != nil{UIColor(red:5/255,green:15/255,blue:30/255,alpha:0.78).setFill();out.cgContext.fill(CGRect(x:cx-w/2-4,y:cy-spacing*Double(lines.count)/2-6,width:w+8,height:spacing*Double(lines.count)+12))}
            let shadow=NSShadow();shadow.shadowColor=light ? UIColor.black.withAlphaComponent(0.65):UIColor.white.withAlphaComponent(0.35);shadow.shadowBlurRadius=4;shadow.shadowOffset=CGSize(width:0,height:2)
            for (i,line) in lines.enumerated(){let attrs:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:ink,.shadow:shadow],measured=(line as NSString).size(withAttributes:attrs),y=cy+(Double(i)-Double(lines.count-1)/2)*spacing;let drawWidth=min(w,measured.width);c.saveGState();c.translateBy(x:cx-drawWidth/2,y:y-measured.height/2);if measured.width>0{c.scaleBy(x:drawWidth/measured.width,y:1)};(line as NSString).draw(at:.zero,withAttributes:attrs);c.restoreGState()}
        }
    }
    /// Actual authored finish() albedo equations sampled on native material
    /// UV grid with the exact original 512×512 noise. CPU level-zero grid
    /// sampling replaces WebGL derivative-selected mip levels; full native
    /// shading/pixel equivalence remains a device gate.
    static func finish(_ paint:TVBoxDesign.Paint,noise:Data,inset:Bool)->UIImage?{
        guard noise.count==512*512*4,["lapis","wood","marble"].contains(paint.grain) else{return nil};let side=512
        func rgb(_ hex:String)->SIMD3<Double>{let n=UInt32(hex.dropFirst(),radix:16) ?? 0xffffff;return SIMD3(Double((n>>16)&255)/255,Double((n>>8)&255)/255,Double(n&255)/255)}
        let albedo=rgb(paint.shell),metal=rgb(paint.metal),shade=inset ? 0.78:1.0
        let values=noise.withUnsafeBytes{(p:UnsafeRawBufferPointer)->[UInt8] in
            func sample(_ x:Double,_ y:Double)->SIMD4<Double>{let xx=x*512-0.5,yy=y*512-0.5,ix=Int(floor(xx)),iy=Int(floor(yy)),fx=xx-floor(xx),fy=yy-floor(yy);func at(_ x:Int,_ y:Int)->SIMD4<Double>{let offset=((y%512+512)%512*512+(x%512+512)%512)*4;return SIMD4(Double(p[offset]),Double(p[offset+1]),Double(p[offset+2]),Double(p[offset+3]))/255};let a=at(ix,iy)*(1-fx)+at(ix+1,iy)*fx,b=at(ix,iy+1)*(1-fx)+at(ix+1,iy+1)*fx;return a*(1-fy)+b*fy}
            func smooth(_ edge0:Double,_ edge1:Double,_ n:Double)->Double{let t=min(1,max(0,(n-edge0)/(edge1-edge0)));return t*t*(3-2*t)}
            var out=[UInt8]();out.reserveCapacity(side*side*4)
            for iy in 0..<side{for ix in 0..<side{let x=(Double(ix)+0.5)/Double(side)*4-2,y=(Double(iy)+0.5)/Double(side)*4-2,f=sample(x*0.234+0.29,y*0.234+0.29),g=sample(x*0.41+0.07*f.x,y*0.41+0.07*f.z);var c:SIMD3<Double>
                if paint.grain=="lapis"{let lapis=pow(abs(f.x-0.52)*1.89,2),star=smooth(0.91,0.985,g.w+0.024*f.y);c=albedo*(0.68+0.65*f.y+0.41*lapis)+star*metal*0.49}
                else if paint.grain=="wood"{let gy=y*0.71+0.035*f.x+0.067*f.z+0.013*g.x,a=sample(x*0.04,gy),ring=sin(gy*139+a.y*5+g.z*2);c=albedo*(0.6+0.67*a.x+0.21*a.w+0.094*ring)+SIMD3(repeating:0.026*f.x)}
                else{let vein=abs(sin(3.6*x+y*4+f.z*4+g.x*2.2+0.3*f.w));c=albedo*(0.73+0.44*f.x+0.19*g.x)+0.23*metal*exp(-vein*12)}
                for v in [c.x,c.y,c.z]{out.append(UInt8((min(1,max(0,v*shade))*255).rounded()))};out.append(255)
            }};return out
        }
        guard let source=CGDataProvider(data:Data(values) as CFData),let cs=CGColorSpace(name:CGColorSpace.sRGB),let image=CGImage(width:side,height:side,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:side*4,space:cs,bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue),provider:source,decode:nil,shouldInterpolate:true,intent:.defaultIntent) else{return nil};return UIImage(cgImage:image)
    }
    static func customSkin(_ paint:TVBoxDesign.Paint,shade:CGFloat=1)->UIImage?{guard let picture=image(paint.image,max:1024) else{return nil};let format=UIGraphicsImageRendererFormat();format.scale=1;format.opaque=true;return UIGraphicsImageRenderer(size:CGSize(width:1024,height:1024),format:format).image{out in color(paint.shell).setFill();out.cgContext.fill(CGRect(x:0,y:0,width:1024,height:1024));let k=1024/min(picture.size.width,picture.size.height);picture.draw(in:CGRect(x:(1024-k*picture.size.width)/2,y:(1024-k*picture.size.height)/2,width:k*picture.size.width,height:k*picture.size.height));if shade<1{UIColor.black.withAlphaComponent(1-shade).setFill();out.cgContext.fill(CGRect(x:0,y:0,width:1024,height:1024))}}}
}
#endif
