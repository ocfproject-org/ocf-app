// SPDX-License-Identifier: Apache-2.0
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import SwiftUI
import UIKit
import ImageIO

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
    @State private var relaxationPlate:UIImage?
    @AppStorage("ocftv.guided.ambientChoice") private var ambientChoice="automatic"
    @AppStorage("ocftv.paths.map.private.v1") private var pathsStored=""
    private var effectiveReduced:Bool{reduceMotion || (pathsMap?.reduced ?? false)}
    private var pathsMap:TVPathsMap?{pathsStored.isEmpty ? TVPathsMap():TVPathsMap.decode(pathsStored)}
    private var prepSlot:String?{switch sample.scene{case .focusTen:return "part.focus-ten";case .resonantTuning:return "part.resonant-tuning";case .relaxation:return "part.relaxation";case .settle:return "part.body-comfort";default:return nil}}
    @State private var cosmicFields:[String:(UIImage,TVGuidedPayload.CosmicField)]=[:]
    private let ambientChoices=["automatic","stars","nebula","lightTunnel","preparation"]
    @State private var manualOrigin:Double?
    @AppStorage("ocftv.guided.preferRebal") private var preferRebal=false
    private var choiceIndex:Int{ambientChoices.firstIndex(of:ambientChoice) ?? 0}
    private var cosmicName:String? {
        guard player.recordingActive,!player.seeking,player.guidedVerifiedOffer.map({record.matches($0)})==true else{return nil}
        if choiceIndex != 0 && choiceIndex != 4 {return ambientChoices[choiceIndex]}
        return sample.scene == .gap ? "stars":nil
    }
    private var ambientNames:[String]{["es":["Auto","Campo estelar","Nebulosa","Túnel de luz","Ilustración de preparación","Visual ambiente · no sincronizado con la narración","Ilustración de preparación · no sincronizada con la narración","Reiniciar ilustración"],"pt-BR":["Auto","Campo estelar","Nebulosa","Túnel de luz","Ilustração de preparação","Visual ambiente · não sincronizado com a narração","Ilustração de preparação · não sincronizada com a narração","Reiniciar ilustração"],"fr":["Auto","Champ étoilé","Nébuleuse","Tunnel de lumière","Illustration de préparation","Visuel ambiant · non synchronisé à la narration","Illustration de préparation · non synchronisée à la narration","Recommencer l’illustration"],"zh-Hans":["自动","星空","星云","光之隧道","准备示意","环境画面 · 未与旁白同步","准备示意 · 未与旁白同步","重新开始示意"]][copy.locale] ?? ["Auto","Star field","Nebula","Light tunnel","Preparation illustration","Ambient visual · not synchronized to narration","Preparation illustration · not synchronized to narration","Restart illustration"]}
    private func loadCosmic(_ name:String){
        guard cosmicFields[name]==nil,let (data,field)=payload.cosmic(name,root:root),let source=CGImageSourceCreateWithData(data as CFData,nil),let image=CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:1152] as CFDictionary) else{return}
        cosmicFields[name]=(UIImage(cgImage:image),field)
    }
    private func cycleAmbient(){let next=(choiceIndex+1)%ambientChoices.count;ambientChoice=ambientChoices[next];manualOrigin=next==4 ? player.elapsed:nil;loadCosmic(next==0 || next==4 ? "stars":ambientChoices[next])}
    @AppStorage("ocftv.guided.box.symbols") private var boxSelection = ""
    @State private var editingBox = false
    @State private var boxDesign:TVBoxDesign?;@State private var invalidBox=false
    private func loadBox(){switch TVBoxDesignStore.read(payload){case .valid(let design):boxDesign=design;invalidBox=false;case .missing:boxDesign=TVBoxDesign.defaults(payload,symbols:symbols);invalidBox=false;case .invalid:boxDesign=nil;invalidBox=true}}
    private func saveBox(_ design:TVBoxDesign)->Bool{guard TVBoxDesignStore.save(design,payload:payload) else{return false};boxDesign=design;invalidBox=false;renderFailed=false;return true}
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
        if choiceIndex==4{return TVGuidedSample.illustrative(pathsMap ?? TVPathsMap(),elapsed:max(0,player.elapsed-(manualOrigin ?? player.elapsed)),reduced:effectiveReduced).applyingREBALPreference(preferRebal)}
        return TVGuidedSample.at(record,elapsed:player.elapsed,reducedMotion:effectiveReduced).applyingREBALPreference(preferRebal)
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
        if player.seeking { return copy["seeking"] }
        if let name=cosmicName {return cosmicFields[name]==nil ? local[13] : choiceIndex==0 ? local[2]+" · "+ambientNames[1] : choiceIndex==4 ? ambientNames[6]:ambientNames[5]}
        if renderFailed || (sample.scene == .conversionBox && invalidBox) || (sample.preparation && (sample.scene == .relaxation ? relaxationPlate == nil:preparationPlate == nil)) { return local[13] }
        if choiceIndex==4{return ambientNames[6]}
        switch sample.scene {
        case .gap: return local[2]
        case .unsupported: return local[3]
        case .body,.relaxation,.settle: return local[14]
        case .conversionBox:
            if sample.phase=="open" { return payload.box.label("open_the_lid",locale:copy.locale) }
            if sample.phase=="close" { return payload.box.label("close_the_lid",locale:copy.locale) }
            if let design=boxDesign,!design.chosen.isEmpty{let i=min(design.chosen.count-1,Int(sample.extent*Double(design.chosen.count))),item=design.catalog[design.chosen[i]];return local[20]+": "+(item.id=="personal" || item.customLabel ? item.label:payload.box.label(item.id,locale:copy.locale))}
            return local[20]
        case .energyBall, .rebal: return local[15]
        case .focusTen: return ["es":"Enfoque 10","pt-BR":"Foco 10","fr":"Focus 10","zh-Hans":"焦点 10"][copy.locale] ?? "Focus Ten"
        case .resonantTuning: return ["es":"Sintonización resonante","pt-BR":"Sintonia ressonante","fr":"Accord résonant","zh-Hans":"共振调谐"][copy.locale] ?? "Resonant tuning"
        }
    }
    @ViewBuilder private func preparationArt(_ plate:UIImage,transparent:Bool)->some View{
        if sample.scene == .relaxation{TVRelaxationArtwork(sample:sample,plate:plate,transparent:transparent)}
        else{TVPreparationArtwork(sample:sample,plate:plate,transparent:transparent)}
    }
    private func runtimePlate(_ data:Data?)->UIImage?{
        guard let data,let source=CGImageSourceCreateWithData(data as CFData,nil),let image=CGImageSourceCreateThumbnailAtIndex(source,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:896] as CFDictionary) else{return nil};return UIImage(cgImage:image)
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
                TVGuidedBoxEditor(payload:payload,copy:copy,initial:boxDesign,invalid:invalidBox,onSave:saveBox,close:{editingBox=false;focus=12})
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
            } else if sample.scene == .conversionBox && invalidBox {
                Text(local[13]).frame(maxWidth:.infinity,maxHeight:.infinity)
            } else if let name=cosmicName {
                if let (plate,field)=cosmicFields[name] {TVGuidedCosmicArtwork(name:name,seconds:effectiveReduced ? 0:player.elapsed,plate:plate,field:field).accessibilityIdentifier("guidedCosmicSurface").frame(maxWidth:.infinity,maxHeight:.infinity)}
                else {Text(local[13]).frame(maxWidth:.infinity,maxHeight:.infinity)}
            } else if sample.preparation {
                if let plate=(sample.scene == .relaxation ? relaxationPlate:preparationPlate) {
                    if let map=pathsMap,let slot=prepSlot,!map.off(slot) {
                        let recipe = map.view(slot)
                        let motion = !(reduceMotion || map.reduced)
                        let light = recipe.resolvedLight(slot,guide:payload.paths.guide).0
                        ZStack {
                            TVPathsSceneHost(payload:payload,root:root,recipe:recipe,slot:slot,seconds:motion ? player.elapsed*recipe.flow:0,distance:motion ? player.elapsed*recipe.speed:0,yaw:0,pitch:0,sway:motion && map.sway && recipe.speed>0,quality:map.resolution,unavailable:local[13]).id(recipe.scene+":"+light+(light=="custom" ? recipe.hex:"")).transition(.opacity)
                            preparationArt(plate,transparent:true)
                        }.animation(motion ? .easeInOut(duration:0.85):nil,value:recipe.scene+light).accessibilityIdentifier("guidedPreparationArtwork").frame(maxWidth:.infinity,maxHeight:.infinity)
                    }else{preparationArt(plate,transparent:false).accessibilityIdentifier("guidedPreparationArtwork").frame(maxWidth:.infinity,maxHeight:.infinity)}
                } else { Text(local[13]).frame(maxWidth:.infinity,maxHeight:.infinity) }
            } else if let engine, !renderFailed {
                TVGuidedSceneSurface(engine:engine,sample:sample,pose:actualPose, yaw:yaw.isFinite ? yaw : 0, zoom:zoom.isFinite ? max(0.75,min(1.9,zoom)) : 1, symbols:symbols,design:boxDesign, reduced:effectiveReduced, onFailure:{renderFailed=true})
                    .accessibilityIdentifier("guidedDetailedSurface")
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
            } else { Text(local[13]).frame(maxWidth:.infinity,maxHeight:.infinity) }
            HStack {
                Text(sceneLabel).font(.system(size:31,weight:.medium)).accessibilityIdentifier("guidedSourceScene")
                Spacer()
                control(ambientNames[choiceIndex],13,"guidedAmbientChoice",action:cycleAmbient)
                if choiceIndex==4{control(ambientNames[7],14,"guidedRestartIllustration"){manualOrigin=player.elapsed}}
                if sample.scene == .energyBall{control("REBAL"+(preferRebal ? " ✓":""),15,"guidedPreferREBAL"){preferRebal.toggle()}}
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
                control(local[7]+": "+(selection==3 ? local[16] : local[10+selection]),7,"guidedPose"){poseChoice=(selection+1)%4}.disabled(sample.preparation || cosmicName != nil)
                control(local[5],8,"guidedRotateLeft"){yaw -= .pi/12}.disabled(sample.preparation || cosmicName != nil)
                control(local[6],9,"guidedRotateRight"){yaw += .pi/12}.disabled(sample.preparation || cosmicName != nil)
                control(local[17],12,"guidedBoxChoose"){editingBox=true;focus=30}
                control(local[8],10,"guidedZoomOut"){zoom=max(0.75,zoom-0.15)}.disabled(zoom<=0.75 || sample.preparation || cosmicName != nil)
                control(local[9],11,"guidedZoomIn"){zoom=min(1.9,zoom+0.15)}.disabled(zoom>=1.9 || sample.preparation || cosmicName != nil)
            }
        }
        .padding(.horizontal,90).padding(.vertical,42)
        .onAppear { loadBox();loadCosmic("stars");if choiceIndex==4{manualOrigin=player.elapsed}else if choiceIndex != 0{loadCosmic(ambientChoices[choiceIndex])};preparationPlate=runtimePlate(payload.preparationBuffer(root:root));relaxationPlate=runtimePlate(payload.relaxationBuffer(root:root)); if engine==nil { engine=TVGuidedSceneEngine(payload:payload,root:root) };focus=0 }
        .onExitCommand { if !editingBox {close()} }
        .onPlayPauseCommand { if !player.seeking { toggle() } }
    }
}
/// Native rendering of the approved PreparationArtPainter resonant/threshold
/// effects, using its exact bundled seated plate rather than a substitute body.
/// Source coordinates normalized to 1000 units; no breath countdown or inferred instruction.
private struct TVPreparationArtwork:View {
    let sample:TVGuidedSample;let plate:UIImage;var transparent=false
    var body:some View {
        Canvas { ctx,size in
            let unit=min(size.width,size.height)/1000
            guard unit>0 else{return}
            if !transparent {let hue=sample.scene == .settle ? Color(red:1,green:189/255,blue:101/255):sample.scene == .resonantTuning ? Color(red:105/255,green:234/255,blue:1):Color(red:166/255,green:152/255,blue:1);TVPreparationSky.draw(ctx,size:size,hue:hue)}
            var c=ctx;c.translateBy(x:size.width/2,y:size.height/2);c.scaleBy(x:unit,y:unit)
            if transparent {
                // Exact original preparation painter's legibility wash. Native
                // Paths foreground composition for these source 2D scenes only.
                var wash=c;wash.scaleBy(x:1,y:623/619.0);let navy=Color(red:6/255,green:18/255,blue:48/255)
                wash.fill(Path(ellipseIn:CGRect(x:-619,y:-619,width:1238,height:1238)),with:.radialGradient(Gradient(stops:[.init(color:navy.opacity(0.62),location:0),.init(color:navy.opacity(0.52),location:0.61),.init(color:navy.opacity(0),location:1)]),center:.zero,startRadius:0,endRadius:619))
            }
            let stage=PreparationStage(c:c,t:sample.motionSeconds,width:size.width/unit,plate:Image(uiImage:plate))
            if sample.scene == .resonantTuning {stage.resonate()} else if sample.scene == .settle {stage.settle(sample.extent)} else {stage.threshold(TVGuidedBoxState.ease(sample.extent))}
        }.background(transparent ? Color.clear:Color(red:6/255,green:18/255,blue:48/255)).clipped()
    }
}
/// Exact source lightweight_art.dart practiceSky and _mist, drawn only when
/// the selected source map turns the Paths layer Off. Not an invented sky.
private enum TVPreparationSky {
    static func mist(_ c:GraphicsContext,_ p:CGPoint,_ radius:Double,_ hue:Color,_ opacity:Double){if radius<=0 || opacity<=0{return};c.fill(Path(ellipseIn:CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)),with:.radialGradient(Gradient(stops:[.init(color:hue.opacity(opacity),location:0),.init(color:hue.opacity(opacity*0.36),location:0.42),.init(color:hue.opacity(0),location:1)]),center:p,startRadius:0,endRadius:radius))}
    static func draw(_ c:GraphicsContext,size:CGSize,hue:Color){
        let u=min(size.width,size.height),center=CGPoint(x:size.width/2,y:size.height/2)
        c.fill(Path(CGRect(origin:.zero,size:size)),with:.radialGradient(Gradient(stops:[.init(color:Color(red:32/255,green:52/255,blue:101/255),location:0),.init(color:Color(red:11/255,green:29/255,blue:56/255),location:0.65),.init(color:Color(red:4/255,green:11/255,blue:25/255),location:1)]),center:center,startRadius:0,endRadius:u*0.73))
        mist(c,CGPoint(x:center.x-u*0.18,y:center.y-u*0.16),u*0.52,hue,0.09);mist(c,CGPoint(x:center.x+u*0.19,y:center.y+u*0.13),u*0.44,Color(red:128/255,green:108/255,blue:242/255),0.105)
        for i in 0..<86{let x=Double((i*367+71)%997)/997,y=Double((i*i*101+i*53+43)%991)/991,p=CGPoint(x:size.width*x,y:size.height*y),focus=i%13==0,a=focus ? 0.62:0.14+0.035*Double(i%7),r=max(0.38,u*(focus ? 0.002:0.0012)),color=i%4==0 ? Color(red:1,green:214/255,blue:150/255):Color(red:222/255,green:248/255,blue:1);c.fill(Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)),with:.color(color.opacity(a)));if focus{mist(c,p,u*0.013,hue,0.22)}}
    }
}
/// Exact recovered original Labs ring: authored supine runtime plate, original
/// three outer enclosure ellipses and five far/near moving arcs, source glows
/// and sparks, reviewed group positions only. No anchor highlight substitute.
private struct TVRelaxationArtwork:View {
    let sample:TVGuidedSample;let plate:UIImage;let transparent:Bool
    var body:some View {
        Canvas { ctx,size in
            let unit=min(size.width,size.height)/1000
            guard unit>0 else{return}
            let horizontal=size.width>=size.height,long=max(size.width,size.height)/unit,length=min(long*0.87,1810)
            if !transparent{TVPreparationSky.draw(ctx,size:size,hue:Color(red:112/255,green:1,blue:207/255))}
            var c=ctx;c.translateBy(x:size.width/2,y:size.height/2);c.scaleBy(x:unit,y:unit)
            let navy=Color(red:6/255,green:18/255,blue:48/255),mint=Color(red:112/255,green:1,blue:207/255)
            if transparent {
                var wash=c;if horizontal{wash.rotate(by:.radians(-Double.pi/2))};wash.scaleBy(x:1,y:min(long*0.51,1065)/460)
                wash.fill(Path(ellipseIn:CGRect(x:-460,y:-460,width:920,height:920)),with:.radialGradient(Gradient(stops:[.init(color:navy.opacity(0.62),location:0),.init(color:navy.opacity(0.52),location:0.61),.init(color:navy.opacity(0),location:1)]),center:.zero,startRadius:0,endRadius:460))
            }
            if horizontal{c.rotate(by:.radians(-Double.pi/2))};c.scaleBy(x:length/1000,y:length/1000);c.translateBy(x:0,y:-500)
            let ring=TVRelaxationRing(phase:sample.phase,time:sample.motionSeconds,illustrativeProgress:sample.phase=="illustrative" ? sample.extent:nil),r=ring.reach
            let stage=PreparationStage(c:c,t:ring.time,width:size.width/unit,plate:Image(uiImage:plate))
            func resting(){var image=c;image.rotate(by:.radians(Double.pi/2));image.draw(Image(uiImage:plate),in:CGRect(x:0,y:-1000/6.0,width:1000,height:1000/3.0))}
            stage.glow(0,490,r+50,stage.aqua,0.26,aspect:2.5);stage.glow(0,65,138,mint,0.42,aspect:0.76);stage.glow(0,490,114,navy,0.50,aspect:4.35)
            for i in 0..<3{let d=Double(i);stage.stroke(stage.ellipse(0,495,(r+d*21)*2,1008+d*23),mint,0.28-d*0.07,1.15)}
            guard let depth=ring.depth else{resting();return}
            func waves(front:Bool){
                for i in 0..<5{guard let d=ring.waveDepth(i) else{continue};let a=front ? 0.0:Double.pi;var path=Path();let transform=CGAffineTransform(translationX:0,y:d).scaledBy(x:r,y:ring.waveHeight(i)/2)
                    path.addArc(center:.zero,radius:1,startAngle:.radians(a),endAngle:.radians(a+Double.pi),clockwise:false,transform:transform)
                    stage.stroke(path,i==2 ? stage.ivory:mint,0.7-Double(abs(i-2))*0.27,i==2 ? 2.3:1.25)
                }
            }
            waves(front:false);resting()
            stage.glow(0,depth-52,r+50,mint,0.28,aspect:0.67);stage.glow(0,depth,r+43,mint,0.58,aspect:0.38);stage.glow(0,depth,r,stage.ivory,0.36,aspect:0.22);waves(front:true)
            for side in [-1.0,1.0]{stage.spark(r*side,depth,3.6,mint,0.96);for i in TVRelaxationRing.landmarks.indices{let strength=ring.strength(i);if abs(TVRelaxationRing.landmarks[i]-depth)<=145{stage.spark(side*TVRelaxationRing.widths[i],TVRelaxationRing.landmarks[i],5,stage.honey,strength)}}}
            stage.glow(-1,230,40+24*ring.breath,mint,0.49)
        }.background(transparent ? Color.clear:Color(red:6/255,green:18/255,blue:48/255)).clipped().accessibilityIdentifier("guidedOriginalRelaxationRing")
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
        TVPreparationSky.mist(c,CGPoint(x:0,y:top+205*h/1000),440*h/1000,hue,0.10)
        var foot=c;foot.translateBy(x:0,y:top+975*h/1000);foot.scaleBy(x:1,y:0.12);TVPreparationSky.mist(foot,.zero,535*h/1000,Color(red:103/255,green:205/255,blue:236/255),0.34)
        c.draw(plate,in:CGRect(x:-h/2,y:top,width:h,height:h))
    }
    func seatRings(_ floor:Double,_ color:Color,_ out:Double){glow(0,floor,446,color,0.31,aspect:0.23);for i in 0..<3{let u=mod(out+Double(i)/3),r=155+310*u;stroke(ellipse(0,floor,r*2,r*0.33),color,0.38*sin(.pi*u),2)}}
    func motes(_ color:Color,_ ground:Double,descending:Bool=false){for i in 1...48{let u=mod(Double(i)*0.61803+t/Double(16+i%5));let side:Double=i%2==1 ? -1:1;let x=side*(Double(162+i*187%274)+37*sin(u*2*Double.pi+Double(i)));let y=ground-785*(descending ? 1-u:u),r=Double(i%4)+1.1;c.fill(ellipse(x,y,r*2,r*2),with:.color((i%3==0 ? ivory:color).opacity(0.82*sin(.pi*u))))}}
    /// Actual original source seated lotus/flower arrival: front/back cubic
    /// petals, warm halo, body plate and breath arcs. No static body substitute.
    func settle(_ ease:Double){
        let h=645.0,top = -401+86*ease,floor=318+10*ease,pulse=swell,heart=top+427*h/1000,breath=heart+49*(1-pulse),halo=top+90
        glow(0,halo,335,honey,0.26+0.13*pulse);glow(0,halo,185,pink,0.2)
        for i in 0..<2{let r=125+Double(i)*15+19*pulse;stroke(ellipse(0,halo,r*2,r*2),ivory,0.54-Double(i)*0.25,1.55)}
        seatRings(floor,honey,t/13);petals(floor,ease,front:false);seated(h,top,honey);petals(floor,ease,front:true)
        glow(0,breath,72+52*pulse,honey,0.53+0.24*pulse);spark(0,breath,5+5*pulse,ivory,0.97)
        for side in [-1.0,1.0]{for i in 0..<3{let x=side*(48+Double(i)*19+23*pulse);var path=Path();path.move(to:CGPoint(x:side*8,y:breath+33));path.addQuadCurve(to:CGPoint(x:x,y:breath-7),control:CGPoint(x:x,y:breath+31));path.addQuadCurve(to:CGPoint(x:side*10,y:breath-53),control:CGPoint(x:x*0.97,y:breath-45));stroke(path,ivory,(0.6-0.15*Double(i))*(0.6+0.4*pulse),2)}}
        motes(honey,floor,descending:true)
    }
    func petals(_ floor:Double,_ ease:Double,front:Bool){
        let count=front ? 7:8
        func point(_ v:SIMD2<Double>)->CGPoint{CGPoint(x:v.x,y:v.y)}
        for i in 0..<count{let position=i%2==0 ? i/2:count-1-i/2,angle=(Double(position)+0.5)*Double.pi/Double(count),x=cos(angle)*(335+102*ease),d=sin(angle),dy=front ? -74+62*d:-182-106*d+23*ease
            let at=SIMD2(x,floor+dy),base=SIMD2(0.0,floor+66),delta=at-base,length=sqrt(delta.x*delta.x+delta.y*delta.y),along=delta/length
            let spread=SIMD2(-along.y,along.x)*(front ? 52+17*d:66+29*d),bend=SIMD2(0.0,front ? 32-24*d:65-27*d),mid=base+delta*0.42+bend,low=base+along*(length*0.25)+bend,high=at-along*(length*0.27)+bend*0.6
            var path=Path();path.move(to:point(base));path.addCurve(to:point(at),control1:point(low-spread),control2:point(high-spread*0.56));path.addCurve(to:point(base),control1:point(high+spread*0.56),control2:point(low+spread))
            let shade=front ? honey:Color(red:1,green:(159+(189-159)*0.52)/255,blue:(221+(101-221)*0.52)/255)
            c.fill(path,with:.linearGradient(Gradient(stops:[.init(color:ivory.opacity(front ? 0.76:0.56),location:0),.init(color:shade.opacity(front ? 0.34:0.25),location:0.47),.init(color:pink.opacity(front ? 0.38:0.17),location:1)]),startPoint:point(at),endPoint:point(base)))
            stroke(path,ivory,front ? 0.58:0.42,1.7);var vein=Path();vein.move(to:point(at));vein.addQuadCurve(to:point(base),control:point(mid));stroke(vein,honey,0.51,1.3);spark(at.x,at.y,front ? 2.5:3.2,honey,0.76)
        }
    }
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
/// Original CosmicArtPainter source fields and plates, sourced from the
/// approved runtime, with matching sampled transport time and depth geometry.
struct TVGuidedCosmicArtwork:View {
    let name:String;let seconds:Double;let plate:UIImage;let field:TVGuidedPayload.CosmicField
    var body:some View {
        Canvas { ctx,size in
            let t=seconds.isFinite ? max(0,seconds):0,long=max(size.width,size.height),short=min(size.width,size.height)
            guard long>0,short>0 else{return}
            let scale=min(2.6,max(0.70,sqrt(long*short)/530)),cx=size.width/2,cy=size.height/2,tunnel=name=="lightTunnel",nebula=name=="nebula"
            let center=CGPoint(x:cx+sin(t*0.017)*0.029*short,y:cy+sin(t*0.011-0.82)*0.029*short)
            let rotation=tunnel ? (t*0.017).truncatingRemainder(dividingBy:2*Double.pi) : 0.048*sin(t*0.011)
            let edge=tunnel ? sqrt(long*long+short*short)+0.10*short : long*abs(cos(rotation))+short*abs(sin(rotation))+0.10*short+0.038*long*(1+sin(t*0.009))
            var image=ctx;image.translateBy(x:center.x,y:center.y);image.rotate(by:.radians(rotation));image.draw(Image(uiImage:plate),in:CGRect(x:-edge/2,y:-edge/2,width:edge,height:edge))
            func mod(_ n:Double)->Double{n.truncatingRemainder(dividingBy:1)}
            func rgb(_ color:UInt32,mix:Double=0,alpha:Double?=nil)->Color{
                let r=Double((color>>16)&255)/255,g=Double((color>>8)&255)/255,b=Double(color&255)/255
                return Color(red:r+(1-r)*mix,green:g+(1-g)*mix,blue:b+(1-b)*mix,opacity:alpha ?? Double((color>>24)&255)/255)
            }
            func dot(_ p:CGPoint,_ r:Double,_ color:Color){ctx.fill(Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:r*2,height:r*2)),with:.color(color))}
            func line(_ p:CGPoint,_ q:CGPoint,_ color:Color,_ weight:Double){var path=Path();path.move(to:p);path.addLine(to:q);ctx.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:weight,lineCap:.round))}
            func glow(_ p:CGPoint,_ r:Double,_ color:UInt32,_ bright:Double){
                ctx.fill(Path(ellipseIn:CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)),with:.radialGradient(Gradient(stops:[.init(color:rgb(color,alpha:bright),location:0),.init(color:rgb(color,alpha:bright*0.42),location:0.15),.init(color:rgb(color,alpha:bright*0.10),location:0.46),.init(color:rgb(color,alpha:0),location:1)]),center:p,startRadius:0,endRadius:r))
            }
            func rays(_ p:CGPoint,_ r:Double,_ color:UInt32,_ alpha:Double){
                let points=[(0.0,-7.0),(0.40,-0.40),(11,0),(0.40,0.40),(0,7),(-0.40,0.40),(-11,0),(-0.40,-0.40)];var path=Path();for (i,v) in points.enumerated(){let xy=CGPoint(x:p.x+v.0*r,y:p.y+v.1*r);if i==0{path.move(to:xy)}else{path.addLine(to:xy)}};path.closeSubpath();ctx.fill(path,with:.color(rgb(color,mix:0.57,alpha:0.79*alpha)))
            }
            for (i,dust) in field.dust.enumerated(){
                let plane=Double(i),dx=sin(t*0.021+plane)*0.017*(plane+1)*long,dy=cos(t*0.014+plane)*0.017*(plane+1)*long,s=long*(1+0.04*sin(t*0.02+plane)),r=Double(dust.size)*scale/2
                var c=ctx;c.translateBy(x:center.x+dx,y:center.y+dy);if tunnel{c.rotate(by:.radians(((0.004+0.004*plane)*t).truncatingRemainder(dividingBy:2*Double.pi)))}
                var cloud=Path();for pt in dust.points{cloud.addEllipse(in:CGRect(x:Double(pt.x)*s-r,y:Double(pt.y)*s-r,width:2*r,height:2*r))};c.fill(cloud,with:.color(rgb(dust.argb)))
            }
            if tunnel {for star in field.stars.prefix(194){let u=mod(star.initial+t*0.047*star.rate),r=long*(0.026+0.76*u*u),angle=star.x*2*Double.pi+t*0.017+0.71*u,dx=cos(angle),dy=sin(angle),tail=r*(0.013+0.13*star.intensity*u),alpha=0.71*sin(.pi*u)*(0.24+0.76*star.intensity);let end=CGPoint(x:center.x+dx*r,y:center.y+dy*r);line(end,CGPoint(x:end.x-(dx-0.34*dy)*tail,y:end.y-(dy+0.34*dx)*tail),rgb(star.argb,mix:0.33,alpha:alpha),scale*(0.48+0.63*star.intensity));if star.intensity>0.64{dot(end,scale*(0.63+0.68*u),Color.white.opacity(alpha))}}}
            let speed=tunnel ? 0.031 : nebula ? 0.006 : 0.009,dx=sin(t*0.026)*short*0.015,dy=cos(t*0.019)*short*0.015,margin=30*scale
            for star in field.stars {
                let u=mod(star.initial+t*speed*star.rate),z=1.03-0.91*u,rx=(star.x*size.width+dx)/z,ry=(star.y*size.height+dy)/z,p=CGPoint(x:center.x+rx,y:center.y+ry)
                guard p.x >= -margin,p.x <= size.width+margin,p.y >= -margin,p.y <= size.height+margin else{continue}
                let fade=min(1,u*8,(1-u)*9),alpha=fade*(0.88+0.10*sin(2*Double.pi*star.initial+0.31*t)),r=scale*(0.52+star.intensity*star.intensity*0.97)/sqrt(z),strong=star.intensity>0.86
                if strong{glow(p,r*11,star.argb,0.55*alpha);glow(p,r*3.7,star.argb,0.78*alpha);if star.intensity>(tunnel ? 0.981:0.956){rays(p,r,star.argb,alpha)}}
                if tunnel{let x=rx*0.022*u/z,y=ry*0.022*u/z;if x*x+y*y>1{line(p,CGPoint(x:p.x-x,y:p.y-y),rgb(star.argb,alpha:0.33*alpha),scale*0.8)}}
                let opacity=alpha*(0.65+0.35*star.intensity);dot(p,r,strong ? Color.white.opacity(opacity):rgb(star.argb,mix:0.33,alpha:opacity))
            }
            if tunnel{glow(center,short*0.128,0xffffe9bf,0.58);rays(center,short*0.0048,0xfff9efff,0.92);let r=short*(0.125+0.015*sin(t*0.127));ctx.fill(Path(ellipseIn:CGRect(x:center.x-r,y:center.y-r,width:2*r,height:2*r)),with:.radialGradient(Gradient(stops:[.init(color:rgb(0x00cdefff),location:0),.init(color:rgb(0x13faffff),location:0.87),.init(color:rgb(0x0acdefff),location:0.89),.init(color:rgb(0x00cdefff),location:1)]),center:center,startRadius:0,endRadius:r))}
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.radialGradient(Gradient(stops:[.init(color:rgb(0x16040918),location:0),.init(color:rgb(0x18040918),location:0.54),.init(color:rgb(0x7b040918),location:1)]),center:CGPoint(x:cx,y:cy),startRadius:0,endRadius:0.54*sqrt(long*long+short*short)))
        }.background(Color(red:5/255,green:8/255,blue:26/255)).clipped()
    }
}
/// Source personal template editor, shared by independent practice and exact
/// recording cue renderer. No personal fields are printed, sent, or logged.
@MainActor
struct TVGuidedBoxEditor:View {
    let payload:TVGuidedPayload;let copy:TVContent;let initial:TVBoxDesign?;let invalid:Bool;let onSave:(TVBoxDesign)->Bool;let close:()->Void
    @State private var design:TVBoxDesign?;@State private var index=0;@State private var name="";@State private var shape="coin";@State private var inscription="";@State private var glyph="";@State private var tint="#3eafbf";@State private var recolor=false;@State private var suggestion=0;@State private var digit=0;@State private var paintField=0;@State private var skin=0;@State private var failed=false
    @FocusState private var focus:String?
    private var localized:Int{["en-US","es","pt-BR","fr","zh-Hans"].firstIndex(of:copy.locale) ?? 0}
    private func tr(_ key:String)->String{payload.personalBox.label(key,locale:copy.locale)}
    private func label(_ item:TVBoxDesign.Item)->String{item.id=="personal" || item.customLabel ? item.label:payload.box.label(item.id,locale:copy.locale)}
    private var item:TVBoxDesign.Item?{guard let design,design.catalog.indices.contains(index) else{return nil};return design.catalog[index]}
    private var personal:Bool{item?.id=="personal"}
    private var sourceShapeName:String{payload.personalBox.name(shape,locale:copy.locale)}
    private var pendingNote:String{["es":"Texturas y transferencia de fotos: falta verificar en Apple TV.","pt-BR":"Texturas e transferência de fotos: falta verificar na Apple TV.","fr":"Textures et transfert de photos : vérification Apple TV nécessaire.","zh-Hans":"纹理和照片传输仍需 Apple TV 验证。"][copy.locale] ?? "Native texture/shader quality and photo file transfer still require Apple TV verification."}
    private func control(_ title:String,_ id:String,action:@escaping()->Void)->some View {Button(action:action){Text(title).font(.system(size:25,weight:.semibold)).lineLimit(2)}.buttonStyle(.bordered).focused($focus,equals:id).accessibilityIdentifier("boxEditor-"+id)}
    private func load(_ i:Int){guard let design,design.catalog.indices.contains(i) else{return};index=i;let item=design.catalog[i];name=label(item);shape=item.shape ?? "coin";inscription=item.inscription ?? "";glyph=item.glyph ?? "";tint=item.color ?? "#3eafbf";recolor=item.color != nil;failed=false}
    private func commit()->Bool {
        guard var design,design.catalog.indices.contains(index),TVPathsRecipe.validHex(tint) else{failed=true;return false}
        var item=design.catalog[index];let trimmed=name.trimmingCharacters(in:.whitespacesAndNewlines),newName=trimmed.isEmpty ? (item.id=="personal" && !inscription.isEmpty ? inscription:item.label):trimmed;guard TVBoxDesign.validLabel(newName) else{failed=true;return false};if newName != label(item){item.label=newName;if item.id != "personal"{item.customLabel=true}}
        item.color=recolor ? tint:nil
        if item.id=="personal"{guard TVBoxDesign.validInscription(inscription),TVBoxDesign.validGlyph(glyph) else{failed=true;return false};item.shape=shape;item.inscription=inscription;item.glyph=glyph}
        design.catalog[index]=item;self.design=design;failed=false;return true
    }
    private func move(_ d:Int){guard let design,commit() else{return};load((index+d+design.catalog.count)%design.catalog.count);focus="item"}
    private func newPersonal(duplicate:Bool=false){guard var design,design.catalog.count<13+payload.personalBox.personalCapacity else{failed=true;return};if duplicate{guard personal,commit(),let item else{failed=true;return};design=self.design ?? design;design.appendPersonal(item)}else{design.appendPersonal(TVBoxDesign.Item(id:"personal",label:tr("personal_number")+" "+String(design.catalog.count-13+1),shape:"coin",inscription:"",glyph:"✦"))};self.design=design;load(design.catalog.count-1);focus="name"}
    private func remove(){guard var design else{return};design.remove(index,payload:payload);self.design=design;load(min(index,design.catalog.count-1));focus="item"}
    private func changeShape(){let a=payload.personalBox.templates.map{$0.id};let i=a.firstIndex(of:shape) ?? 0;shape=a[(i+1)%a.count]}
    private func applySuggestion(){let a=payload.personalBox.suggestions;guard !a.isEmpty,a[suggestion].count==6 else{return};let row=a[suggestion];shape=row[0];inscription=row[localized+1];suggestion=(suggestion+1)%a.count}
    private func changeHex(_ value:String,_ delta:Int)->String{var chars=Array(value.lowercased().dropFirst()),digits=Array("0123456789abcdef");guard chars.count==6 else{return value};let old=digits.firstIndex(of:chars[digit]) ?? 0;chars[digit]=digits[(old+delta+16)%16];return "#"+String(chars)}
    private var paintHex:String{guard let design else{return "#000000"};return [design.paint.shell,design.paint.metal,design.paint.inside][paintField]}
    private func changePaint(_ delta:Int){guard var design else{return};let next=changeHex(paintHex,delta);if paintField==0{design.paint.shell=next}else if paintField==1{design.paint.metal=next}else{design.paint.inside=next};design.paint.title="Custom";self.design=design}
    private func chooseSkin(){guard var design,!payload.personalBox.skins.isEmpty else{return};let row=payload.personalBox.skins[skin];guard row.count==5 else{return};design.paint=TVBoxDesign.Paint(title:row[0],shell:row[1],metal:row[2],inside:row[3],grain:row[4]);skin=(skin+1)%payload.personalBox.skins.count;self.design=design}
    private func save(){guard commit(),let design,onSave(design) else{failed=true;return};close()}
    private func reset(){design=TVBoxDesign.defaults(payload,symbols:payload.box.defaultSymbols);load(0);focus="item"}
    var body:some View {
        VStack(alignment:.leading,spacing:12){
            HStack{Text(tr("save_symbol")).font(.system(size:36,weight:.semibold));Spacer();control(payload.paths.label("done",locale:copy.locale),"done",action:save).disabled(design==nil);control(payload.paths.label("restart",locale:copy.locale),"reset",action:reset);control(copy["stop"],"cancel",action:close)}
            if let design {
                ScrollView {
                    VStack(alignment:.leading,spacing:18){
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:5),spacing:10){ForEach(design.catalog.indices,id:\.self){i in control((design.chosen.contains(i) ? "✓ ":"")+label(design.catalog[i]),"tray-\(i)"){var next=self.design!;next.toggle(i,capacity:payload.personalBox.trayCapacity);self.design=next}}}
                        HStack{Text("\(design.chosen.count) / 13").font(.system(size:26));control(tr("new_object"),"new"){newPersonal()}.disabled(design.catalog.count>=25);control(tr("duplicate"),"duplicate"){newPersonal(duplicate:true)}.disabled(!personal || design.catalog.count>=25);control(tr("remove"),"remove",action:remove)}
                        HStack{control("←","previous"){move(-1)};Text(label(design.catalog[index])).font(.system(size:29));control("→","item"){move(1)};Text("\(index+1) / \(design.catalog.count)").font(.system(size:24))}
                        HStack{Text(tr("label"));TextField(tr("label_hint"),text:$name).focused($focus,equals:"name").onSubmit{focus="commit"}.accessibilityIdentifier("boxEditor-name")}
                        if personal {
                            HStack{control(tr("object_shape")+": "+sourceShapeName,"shape",action:changeShape);control(payload.paths.label("extra",locale:copy.locale),"suggestion",action:applySuggestion);control(tr("use_label"),"useLabel"){inscription=name}}
                            HStack{Text(tr("text_on_object"));TextField(tr("text_on_object"),text:$inscription).focused($focus,equals:"inscription").onSubmit{focus="commit"}.accessibilityIdentifier("boxEditor-inscription");TextField("✦",text:$glyph).focused($focus,equals:"glyph").onSubmit{focus="commit"}.accessibilityIdentifier("boxEditor-glyph")}
                            if item?.image != nil{control(tr("remove_picture"),"removePicture"){var next=self.design!;next.catalog[index].image=nil;self.design=next}}
                        }
                        HStack{control(tr("symbol_color")+(recolor ? " ✓":""),"recolor"){recolor.toggle()};Text(tint);control("←","hexPrev"){digit=(digit+5)%6};Text("\(digit+1)/6");control("→","hexNext"){digit=(digit+1)%6};control("−","tintDown"){tint=changeHex(tint,-1);recolor=true};control("+","tintUp"){tint=changeHex(tint,1);recolor=true};control(tr("save_symbol"),"commit"){_ = commit()}}
                        HStack{control(tr("surface")+": "+design.paint.title,"skin",action:chooseSkin);control(tr("surface")+": "+design.paint.grain,"grain"){var d=self.design!;let a=d.paint.image.isEmpty ? ["lapis","wood","marble"]:["lapis","wood","marble","custom"],i=a.firstIndex(of:d.paint.grain) ?? 0;d.paint.grain=a[(i+1)%a.count];d.paint.title="Custom";self.design=d};control(tr("hex_label")+" \(paintField+1)","paintField"){paintField=(paintField+1)%3};Text(paintHex);control("−","paintDown"){changePaint(-1)};control("+","paintUp"){changePaint(1)}}
                        Text(pendingNote).font(.system(size:23)).lineLimit(2)
                    }.padding(.horizontal,10)
                }.focusSection()
            }else{Text(invalid ? tr("design_unsupported"):tr("no_private_design"));control(tr("reset"),"restoreInvalid",action:reset)}
            if failed{Text(tr("design_save_failed")).foregroundStyle(.secondary)}
        }.onAppear{design=initial;if initial != nil{load(0);focus="item"}else{focus="restoreInvalid"}}
        .onExitCommand{if ["name","inscription","glyph"].contains(focus ?? ""){focus="commit"}else{close()}}
    }
}
#endif
