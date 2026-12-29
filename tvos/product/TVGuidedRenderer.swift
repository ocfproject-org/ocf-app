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
    private var loadedPose: String?
    private var pose: TVGuidedPayload.Pose?
    private var regions: [String] = []
    private let payload: TVGuidedPayload
    private let root: URL

    init(payload: TVGuidedPayload, root: URL) {
        self.payload = payload; self.root = root
        scene.background.contents = UIColor(red: 0.018, green: 0.028, blue: 0.075, alpha: 1)
        for node in [body,sphere,torus,target,heart,camera] { scene.rootNode.addChildNode(node) }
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
        material.metalness.contents=mesh.material.metallicFactor; material.roughness.contents=mesh.material.roughnessFactor
        geometry.materials=[material]; let node=SCNNode(geometry:geometry); node.name=mesh.name; return node
    }
    private func selectPose(_ name: String) -> Bool {
        if loadedPose==name { return pose != nil }
        loadedPose=nil; pose=nil; regions=[]
        for node in [body,sphere,torus,target] { Self.clear(node) }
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
    func render(_ sample:TVGuidedSample, pose name:String, yaw:Double, zoom:Double) -> Bool {
        let visible=sample.scene == .body || sample.scene == .energyBall || sample.scene == .rebal
        for node in [body,sphere,torus,target,heart] { node.isHidden = true }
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
    let onFailure: () -> Void
    func makeUIView(context: Context) -> SCNView {
        let v=SCNView(frame:.zero);v.scene=engine.scene;v.pointOfView=engine.camera
        v.rendersContinuously=false;v.isPlaying=false;v.antialiasingMode = .multisampling4X
        v.allowsCameraControl=false;v.isUserInteractionEnabled=false;return v
    }
    func updateUIView(_ view:SCNView,context:Context) {
        if !engine.render(sample,pose:pose,yaw:yaw,zoom:zoom) { DispatchQueue.main.async(execute:onFailure) };view.setNeedsDisplay()
    }
}
#endif
