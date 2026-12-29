// SPDX-License-Identifier: Apache-2.0
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import SwiftUI
import UIKit

/// Source-held couch controls. This is the actual selected recording's native
/// position, not the separate manual TVVisualClock or an independent player.
@MainActor
struct TVGuidedOverlay: View {
    @ObservedObject var player: TVPlayback
    let payload: TVGuidedPayload
    let root: URL
    let record: TVGuidedPayload.Record
    let copy: TVContent
    let reduceMotion: Bool
    @Binding var volume: Int
    let close: () -> Void
    @State private var engine: TVGuidedSceneEngine?
    @AppStorage("ocftv.guided.pose") private var poseChoice = 3
    @AppStorage("ocftv.guided.yaw") private var yaw = 0.0
    @AppStorage("ocftv.guided.zoom") private var zoom = 1.0
    @State private var renderFailed = false
    @State private var preparationPlate:UIImage?
    @AppStorage("ocftv.guided.box.symbols") private var boxSelection = ""
    @State private var editingBox = false
    @FocusState private var focus: Int?
    private let poses=["seated","standing","supine"]
    private var local: [String] {
        ["en-US":["Guided visual meditation","Return to recording","No reviewed visual cue here","Detailed scene not yet available on Apple TV","Verified recording time","Rotate left","Rotate right","Change pose","Zoom out","Zoom in","Seated","Standing","Lying down","Detailed renderer unavailable","Recording body cue","Energy Ball cue","Automatic","Choose box symbols","Done","Restore defaults","Place concerns inside"],
         "es":["Meditación visual guiada","Volver a la grabación","No hay una indicación visual revisada aquí","La escena detallada aún no está disponible en Apple TV","Tiempo de grabación verificado","Girar a la izquierda","Girar a la derecha","Cambiar postura","Alejar","Acercar","Sentado","De pie","Tumbado","Renderizador detallado no disponible","Indicación corporal de la grabación","Indicación de la bola de energía","Automático","Elegir símbolos de la caja","Listo","Restaurar opciones predeterminadas","Coloca tus preocupaciones"],
         "pt-BR":["Meditação visual guiada","Voltar à gravação","Não há uma indicação visual revisada aqui","A cena detalhada ainda não está disponível na Apple TV","Tempo de gravação verificado","Girar à esquerda","Girar à direita","Mudar postura","Afastar","Aproximar","Sentado","Em pé","Deitado","Renderizador detalhado indisponível","Indicação corporal da gravação","Indicação da bola de energia","Automático","Escolher símbolos da caixa","Concluir","Restaurar padrões","Coloque suas preocupações"],
         "fr":["Méditation visuelle guidée","Retour à l’enregistrement","Aucun repère visuel vérifié ici","La scène détaillée n’est pas encore disponible sur Apple TV","Temps d’enregistrement vérifié","Tourner à gauche","Tourner à droite","Changer de posture","Dézoomer","Zoomer","Assis","Debout","Allongé","Rendu détaillé indisponible","Repère corporel de l’enregistrement","Repère de la boule d’énergie","Automatique","Choisir les symboles de la boîte","Terminé","Rétablir les valeurs par défaut","Déposez vos préoccupations"],
         "zh-Hans":["引导式视觉冥想","返回录音","此处没有已审核的视觉提示","Apple TV 尚不支持此详细场景","已验证的录音时间","向左旋转","向右旋转","切换姿势","缩小","放大","坐姿","站姿","躺姿","详细渲染器不可用","录音身体提示","能量球提示","自动","选择盒中符号","完成","恢复默认","放入烦恼"]][copy.locale] ?? ["Guided visual meditation","Return to recording","No reviewed visual cue here","Detailed scene not yet available on Apple TV","Verified recording time","Rotate left","Rotate right","Change pose","Zoom out","Zoom in","Seated","Standing","Lying down","Detailed renderer unavailable","Recording body cue","Energy Ball cue","Automatic","Choose box symbols","Done","Restore defaults","Place concerns inside"]
    }
    private var sample: TVGuidedSample {
        guard player.recordingActive, player.guidedVerifiedOffer.map({record.matches($0)}) == true,
              player.recordingDuration > 0,
              abs(player.recordingDuration-Double(record.durationMs)/1000) <= 0.1,
              !player.seeking else { return .gap }
        return .at(record,elapsed:player.elapsed,reducedMotion:reduceMotion)
    }
    private var symbols:[String] { payload.box.selection(boxSelection) }
    private func toggleSymbol(_ id:String) {
        var selected=symbols
        if let i=selected.firstIndex(of:id) { selected.remove(at:i) } else { selected.append(id) }
        boxSelection=selected.joined(separator:",")
    }
    private var selection: Int { (0...3).contains(poseChoice) ? poseChoice : 3 }
    private var actualPose: String { selection == 3 ? (sample.scene == .body ? "supine" : "seated") : poses[selection] }
    private var sceneLabel: String {
        if renderFailed || (sample.preparation && preparationPlate == nil) { return local[13] }
        if player.seeking { return copy["seeking"] }
        switch sample.scene {
        case .gap: return local[2]
        case .unsupported: return local[3]
        case .body: return local[14]
        case .conversionBox:
            if sample.phase=="open" { return payload.box.label("open_the_lid",locale:copy.locale) }
            if sample.phase=="close" { return payload.box.label("close_the_lid",locale:copy.locale) }
            let i=min(symbols.count-1,Int(sample.extent*Double(symbols.count)))
            return local[20]+": "+payload.box.label(symbols[max(0,i)],locale:copy.locale)
        case .energyBall, .rebal: return local[15]
        case .focusTen: return ["es":"Enfoque 10","pt-BR":"Foco 10","fr":"Focus 10","zh-Hans":"焦点 10"][copy.locale] ?? "Focus Ten"
        case .resonantTuning: return ["es":"Sintonización resonante","pt-BR":"Sintonia ressonante","fr":"Accord résonant","zh-Hans":"共振调谐"][copy.locale] ?? "Resonant tuning"
        }
    }
    private func control(_ label:String,_ id:Int,_ identifier:String,action:@escaping ()->Void)->some View {
        Button(action:action){Text(label).font(.system(size:27,weight:.semibold)).lineLimit(2)}
            .buttonStyle(.bordered).focused($focus,equals:id).accessibilityIdentifier(identifier)
    }
    private func toggle() {
        if player.transport == .playing { player.pause() }
        else if player.transport == .paused { player.resume() }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            HStack {
                Text(local[0]).font(.system(size:42,weight:.bold));Spacer()
                control(local[1],0,"guidedClose",action:close)
            }
            if editingBox {
                VStack(alignment:.leading,spacing:14) {
                    Text(local[17]).font(.system(size:36,weight:.semibold))
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:16),count:4),spacing:14) {
                        ForEach(Array(payload.box.symbols.enumerated()),id:\.element) { pair in
                            let id=pair.element
                            control((symbols.contains(id) ? "✓ " : "")+payload.box.label(id,locale:copy.locale),30+pair.offset,"guidedBoxSymbol-"+id){toggleSymbol(id)}
                        }
                    }
                    HStack {
                        control(local[19],44,"guidedBoxDefaults"){boxSelection=""}
                        control(local[18],45,"guidedBoxDone"){editingBox=false;focus=12}
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else if sample.preparation {
                if let plate=preparationPlate {
                    TVPreparationArtwork(sample:sample,plate:plate).accessibilityIdentifier("guidedPreparationArtwork").frame(maxWidth:.infinity,maxHeight:.infinity)
                } else { Text(local[13]).frame(maxWidth:.infinity,maxHeight:.infinity) }
            } else if let engine, !renderFailed {
                TVGuidedSceneSurface(engine:engine,sample:sample,pose:actualPose, yaw:yaw.isFinite ? yaw : 0, zoom:zoom.isFinite ? max(0.75,min(1.9,zoom)) : 1, symbols:symbols, reduced:reduceMotion, onFailure:{renderFailed=true})
                    .accessibilityIdentifier("guidedDetailedSurface")
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
            } else { Text(local[13]).frame(maxWidth:.infinity,maxHeight:.infinity) }
            HStack {
                Text(sceneLabel).font(.system(size:31,weight:.medium)).accessibilityIdentifier("guidedSourceScene")
                Spacer()
                Text("\(local[4]): \(Int(max(0,player.elapsed))/60):\(String(format:"%02d",Int(max(0,player.elapsed))%60))").font(.system(size:28,design:.monospaced))
                    .accessibilityIdentifier("guidedSourcePosition")
            }
            HStack(spacing:16) {
                control(copy[player.transport == .playing ? "pause" : "resume"],1,"guidedTransport",action:toggle)
                    .disabled(!player.recordingActive || player.seeking)
                control(copy["back10"],2,"guidedBack10"){player.seek(by:-10)}.disabled(!player.recordingActive || player.seeking)
                control(copy["forward10"],3,"guidedForward10"){player.seek(by:10)}.disabled(!player.recordingActive || player.seeking)
                control(copy["stop"],4,"guidedStop"){player.stop()}.disabled(!player.recordingActive)
                Text("\(copy["volume"]) \(volume)%").font(.system(size:27))
                control("−",5,"guidedVolumeDown"){volume=max(0,volume-5)}.disabled(volume==0)
                control("+",6,"guidedVolumeUp"){volume=min(100,volume+5)}.disabled(volume==100)
            }
            HStack(spacing:16) {
                control(local[7]+": "+(selection==3 ? local[16] : local[10+selection]),7,"guidedPose"){poseChoice=(selection+1)%4}.disabled(sample.preparation)
                control(local[5],8,"guidedRotateLeft"){yaw -= .pi/12}.disabled(sample.preparation)
                control(local[6],9,"guidedRotateRight"){yaw += .pi/12}.disabled(sample.preparation)
                control(local[17],12,"guidedBoxChoose"){editingBox=true;focus=30}
                control(local[8],10,"guidedZoomOut"){zoom=max(0.75,zoom-0.15)}.disabled(zoom<=0.75 || sample.preparation)
                control(local[9],11,"guidedZoomIn"){zoom=min(1.9,zoom+0.15)}.disabled(zoom>=1.9 || sample.preparation)
            }
        }
        .padding(.horizontal,90).padding(.vertical,42)
        .onAppear { preparationPlate=payload.preparationBuffer(root:root).flatMap { UIImage(data:$0) }; if engine==nil { engine=TVGuidedSceneEngine(payload:payload,root:root) };focus=0 }
        .onExitCommand { if editingBox {editingBox=false;focus=12} else {close()} }
        .onPlayPauseCommand { if !player.seeking { toggle() } }
    }
}
/// Native rendering of the approved PreparationArtPainter resonant/threshold
/// effects, using its exact bundled seated plate rather than a substitute body.
/// Source coordinates normalized to 1000 units; no breath countdown or inferred instruction.
private struct TVPreparationArtwork:View {
    let sample:TVGuidedSample;let plate:UIImage
    var body:some View {
        Canvas { ctx,size in
            let unit=min(size.width,size.height)/1000
            guard unit>0 else{return}
            var c=ctx;c.translateBy(x:size.width/2,y:size.height/2);c.scaleBy(x:unit,y:unit)
            let stage=PreparationStage(c:c,t:sample.motionSeconds,width:size.width/unit,plate:Image(uiImage:plate))
            if sample.scene == .resonantTuning {stage.resonate()} else {stage.threshold(TVGuidedBoxState.ease(sample.extent))}
        }.background(Color(red:6/255,green:18/255,blue:48/255)).clipped()
    }
}
private struct PreparationStage {
    var c:GraphicsContext;let t:Double;let width:Double;let plate:Image
    let ivory=Color(red:1,green:246/255,blue:219/255),honey=Color(red:1,green:189/255,blue:101/255),aqua=Color(red:105/255,green:234/255,blue:1),pink=Color(red:1,green:159/255,blue:221/255),violet=Color(red:166/255,green:152/255,blue:1)
    func mod(_ x:Double)->Double{x.truncatingRemainder(dividingBy:1)}
    var swell:Double{let u=mod(t/10.8);return TVGuidedBoxState.ease(u<0.42 ? u/0.42 : (1-u)/0.58)}
    func mix(_ u:Double)->Color{Color(red:(105+(255-105)*u)/255,green:(234+(159-234)*u)/255,blue:(255+(221-255)*u)/255)}
    func ellipse(_ x:Double,_ y:Double,_ w:Double,_ h:Double)->Path {Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))}
    func stroke(_ d:Path,_ color:Color,_ opacity:Double,_ weight:Double){c.stroke(d,with:.color(color.opacity(max(0,min(1,opacity)))),style:StrokeStyle(lineWidth:weight,lineCap:.round))}
    func glow(_ x:Double,_ y:Double,_ r:Double,_ color:Color,_ intensity:Double,aspect:Double=1){
        guard r>0,intensity>0 else{return};var local=c;local.translateBy(x:x,y:y);local.scaleBy(x:1,y:aspect)
        local.fill(ellipse(0,0,r*2,r*2),with:.radialGradient(Gradient(stops:[.init(color:color.opacity(intensity),location:0),.init(color:color.opacity(intensity*0.35),location:0.46),.init(color:color.opacity(0),location:1)]),center:.zero,startRadius:0,endRadius:r))
    }
    func spark(_ x:Double,_ y:Double,_ r:Double,_ color:Color,_ alpha:Double){glow(x,y,r*7,color,0.65*alpha);c.fill(ellipse(x,y,r*3.2,r*3.2),with:.color(color.opacity(0.45*alpha)));c.fill(ellipse(x,y,r*2,r*2),with:.color(ivory.opacity(alpha)))}
    func seated(_ h:Double,_ top:Double,_ hue:Color){
        glow(0,top+205*h/1000,440*h/1000,hue,0.1);glow(0,top+975*h/1000,535*h/1000,Color(red:103/255,green:205/255,blue:236/255),0.34,aspect:0.12)
        c.draw(plate,in:CGRect(x:-h/2,y:top,width:h,height:h))
    }
    func seatRings(_ floor:Double,_ color:Color,_ out:Double){glow(0,floor,446,color,0.31,aspect:0.23);for i in 0..<3{let u=mod(out+Double(i)/3),r=155+310*u;stroke(ellipse(0,floor,r*2,r*0.33),color,0.38*sin(.pi*u),2)}}
    func motes(_ color:Color,_ ground:Double){for i in 1...48{let u=mod(Double(i)*0.61803+t/Double(16+i%5));let side:Double=i%2==1 ? -1:1;let x=side*(Double(162+i*187%274)+37*sin(u*2*Double.pi+Double(i)));let y=ground-785*u,r=Double(i%4)+1.1;c.fill(ellipse(x,y,r*2,r*2),with:.color((i%3==0 ? ivory:color).opacity(0.82*sin(.pi*u))))}}
    func resonate(){
        let h=626.0,top = -280.0,y=top+275*h/1000,heart=top+427*h/1000,source=heart+(y-heart)*TVGuidedBoxState.ease(1-swell)
        glow(0,y,434,violet,0.33)
        for i in 0..<5{let u=mod(t/15+Double(i)/5),r=51+425*u,alpha=pow(sin(.pi*u),1.6);stroke(ellipse(0,y,r*2,r*2),mix(u),alpha*0.17,10);stroke(ellipse(0,y,r*2,r*2),mix(u),alpha*0.76,2)}
        seatRings(332,aqua,t/10);seated(h,top,aqua)
        for side in [-1.0,1.0]{for strand in 0..<6{let shape=Double(strand)/5;var path=Path();path.move(to:CGPoint(x:0,y:y));for i in 1...75{let u=Double(i)/75,dx=width*0.55*u,phase=dx*0.023-t*1.19+shape*2.6;let amp=(57+57*(1-swell))*sin(.pi*u);let dy=amp*(sin(phase)*0.67+sin(phase*2+shape)*0.34);path.addLine(to:CGPoint(x:side*dx,y:y+dy))};if strand==0 || strand==5{stroke(path,mix(shape),0.19,13)};stroke(path,mix(shape),0.69+shape*0.23,2.1)}}
        glow(0,source,106,aqua,0.54);spark(0,source,7.7,ivory,0.97);spark(0,y,8.7,aqua,0.9);motes(aqua,340)
    }
    func threshold(_ progress:Double){
        let h=480.0,top = -184.0,heart=top+427*h/1000,horizon=126.0
        glow(0,horizon,468,violet,0.48);glow(0,horizon,397,aqua,0.31);glow(0,horizon,width*0.6,aqua,0.63,aspect:32/(width*0.6))
        c.fill(Path(CGRect(x:-width/2,y:horizon-1.05,width:width,height:2.1)),with:.linearGradient(Gradient(colors:[aqua.opacity(0),ivory,aqua.opacity(0)]),startPoint:CGPoint(x:-width/2,y:0),endPoint:CGPoint(x:width/2,y:0)))
        for i in 0..<7{let u=mod(Double(i)/7+t/58),f=sin(.pi*u),w=97+411*u*u,cy=horizon-w*0.76;var arch=Path();arch.move(to:CGPoint(x:-w,y:horizon));arch.addLine(to:CGPoint(x:-w,y:cy));for j in 0...64{let a=Double.pi+Double(j)/64*Double.pi;arch.addLine(to:CGPoint(x:w*cos(a),y:cy+w*sin(a)))};arch.addLine(to:CGPoint(x:w,y:horizon));stroke(arch,violet,0.12*f,11);stroke(arch,mix(u),f*0.68,1.85)}
        let light = -321+32*progress;glow(0,light,170,ivory,0.46);glow(0,light,39,honey,0.64,aspect:3.95)
        for i in 0..<2{let r=50+14*Double(i)+9*swell;stroke(ellipse(0,light,r*2,r*2),ivory,0.82-Double(i)*0.27,1.85)};spark(0,light,17+6*progress,ivory,0.98)
        for i in 0..<30{let u=mod(Double(i)/30+t/51);let x=Double(i*157%253-126)*u,y=horizon+u*u*351;c.fill(ellipse(x,y,31+87*u,1.8+4*u),with:.color(aqua.opacity(0.42*sin(.pi*u))))}
        seatRings(290,violet,t/18);motes(violet,311);seated(h,top,violet);glow(0,heart,62+39*progress,honey,0.43+0.23*progress);spark(0,heart,5+5*progress,ivory,0.96)
        c.fill(Path(CGRect(x:-1.2,y:light,width:2.4,height:heart-light)),with:.linearGradient(Gradient(stops:[.init(color:ivory.opacity(0.8),location:0),.init(color:honey.opacity(0.24),location:0.55),.init(color:ivory.opacity(0.74),location:1)]),startPoint:CGPoint(x:0,y:light),endPoint:CGPoint(x:0,y:heart)))
        for i in 0..<3{let u=mod(Double(i)/3+t/16);spark(0,light+(heart-light)*u,3.7,ivory,0.8*sin(.pi*u))}
    }
}
#endif
