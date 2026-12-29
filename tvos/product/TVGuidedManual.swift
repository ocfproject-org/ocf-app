// SPDX-License-Identifier: Apache-2.0
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import SwiftUI
import SceneKit

struct TVGuidedManualSurface:UIViewRepresentable {
    let engine:TVGuidedSceneEngine
    let mode:String;let pose:String;let seconds:Double;let duration:Double
    let chakra:String;let system:String;let region:String;let hand:String;let closeup:Bool
    let yaw:Double;let zoom:Double;let symbols:[String];let reduced:Bool
    let failure:()->Void
    func makeUIView(context:Context)->SCNView {
        let v=SCNView(frame:.zero);v.scene=engine.scene;v.pointOfView=engine.camera
        v.rendersContinuously=false;v.isPlaying=false;v.antialiasingMode = .multisampling4X
        v.isUserInteractionEnabled=false;return v
    }
    func updateUIView(_ view:SCNView,context:Context){
        if !engine.renderManual(mode:mode,pose:pose,seconds:seconds,duration:duration,chakra:chakra,system:system,region:region,hand:hand,closeup:closeup,yaw:yaw,zoom:zoom,symbols:symbols,reduced:reduced){DispatchQueue.main.async(execute:failure)}
        view.setNeedsDisplay()
    }
}

@MainActor
struct TVGuidedManualView:View {
    let payload:TVGuidedPayload;let root:URL;let copy:TVContent;let reduced:Bool;let close:()->Void
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("ocftv.manualDetailed.mode") private var storedMode=0
    @AppStorage("ocftv.manualDetailed.pose") private var storedPose=0
    @AppStorage("ocftv.manualDetailed.minutes") private var storedMinutes=5
    @AppStorage("ocftv.manualDetailed.repeat") private var repeating=false
    @AppStorage("ocftv.manualDetailed.chakra") private var storedChakra=0
    @AppStorage("ocftv.manualDetailed.system") private var storedSystem=0
    @AppStorage("ocftv.manualDetailed.region") private var storedRegion="all"
    @AppStorage("ocftv.manualDetailed.leftHand") private var leftHand=false
    @AppStorage("ocftv.manualDetailed.closeup") private var closeup=true
    @AppStorage("ocftv.guided.box.symbols") private var boxSelection=""
    @State private var clock=TVGuidedManualClock()
    @State private var engine:TVGuidedSceneEngine?
    @State private var failed=false
    @State private var yaw=0.0
    @State private var zoom=1.0
    @State private var editSymbols=false
    @FocusState private var focus:Int?
    private let modes=["rebal","ball","chakras","map","bar","box"]
    private let poses=["seated","standing","supine"]
    private let chakraIDs=["all","chakra-root","chakra-sacral","chakra-solar-plexus","chakra-heart","chakra-throat","chakra-third-eye","chakra-crown"]
    private let layers=["nerves","circulation","muscles-bones","organs-glands","combined"]
    private let layerLabels=["Nerves · Blue","Circulation · Red","Muscles & bones · Orange","Organs & glands · Yellow","Combined · White"]
    private var mode:Int{modes.indices.contains(storedMode) ? storedMode:0}
    private var pose:Int{poses.indices.contains(storedPose) ? storedPose:0}
    private var chakra:Int{chakraIDs.indices.contains(storedChakra) ? storedChakra:0}
    private var system:Int{layers.indices.contains(storedSystem) ? storedSystem:0}
    private var duration:Double{mode==4 ? payload.modules.barLesson.duration:Double([5,10,20,30].contains(storedMinutes) ? storedMinutes:5)*60}
    private var now:Double{ProcessInfo.processInfo.systemUptime}
    private var symbols:[String]{payload.box.selection(boxSelection)}
    private var regions:[String]{["all"]+(payload.poses[poses[pose]]?.points.filter{$0.key.hasPrefix("body-")}.keys.sorted() ?? [])}
    private var region:String{regions.contains(storedRegion) ? storedRegion:"all"}
    private var local:[String]{
        ["en-US":["Detailed visual practice","Independent visual timer · not synchronized to audio","Return","REBAL","Energy Ball","Chakras","Living Body Map","Energy Bar Tool","Conversion Box","Seated","Standing","Lying down","All centers","All regions","Mode","Pose","Region","Left hand","Right hand","Close-up","Rotate","Zoom","Repeat","Choose symbols","Done","Detailed renderer unavailable"],
         "es":["Práctica visual detallada","Temporizador visual independiente · no sincronizado con el audio","Volver","REBAL","Esfera de energía","Chakras","Mapa del cuerpo vivo","Barra de energía","Caja de conversión","Sentado","De pie","Acostado","Todos los centros","Todas las regiones","Modo","Postura","Región","Mano izquierda","Mano derecha","Primer plano","Girar","Zoom","Repetir","Elegir símbolos","Listo","Renderizador detallado no disponible"],
         "pt-BR":["Prática visual detalhada","Temporizador visual independente · não sincronizado com o áudio","Voltar","REBAL","Esfera de energia","Chakras","Mapa do corpo vivo","Barra de energia","Caixa de conversão","Sentado","Em pé","Deitado","Todos os centros","Todas as regiões","Modo","Postura","Região","Mão esquerda","Mão direita","Aproximação","Girar","Zoom","Repetir","Escolher símbolos","Concluir","Renderizador detalhado indisponível"],
         "fr":["Pratique visuelle détaillée","Minuteur visuel indépendant · non synchronisé à l’audio","Retour","REBAL","Boule d’énergie","Chakras","Carte du corps vivant","Barre d’énergie","Boîte de conversion","Assis","Debout","Allongé","Tous les centres","Toutes les régions","Mode","Posture","Région","Main gauche","Main droite","Gros plan","Tourner","Zoom","Répéter","Choisir les symboles","Terminé","Rendu détaillé indisponible"],
         "zh-Hans":["详细视觉练习","独立视觉计时器 · 不与音频同步","返回","REBAL","能量球","脉轮","活体身体图","能量棒工具","能量转换盒","坐姿","站姿","躺姿","所有中心","所有区域","模式","姿势","区域","左手","右手","特写","旋转","缩放","循环","选择符号","完成","详细渲染器不可用"]][copy.locale] ?? ["Detailed visual practice","Independent visual timer · not synchronized to audio","Return","REBAL","Energy Ball","Chakras","Living Body Map","Energy Bar Tool","Conversion Box","Seated","Standing","Lying down","All centers","All regions","Mode","Pose","Region","Left hand","Right hand","Close-up","Rotate","Zoom","Repeat","Choose symbols","Done","Detailed renderer unavailable"]
    }
    private var activeCue:TVGuidedPayload.ModuleFiles.BarLesson.Cue?{payload.modules.barLesson.cues.last{$0.start<=clock.elapsed}}
    private var cueCopy:[String]{guard let cue=activeCue else{return []};return payload.modules.barCopy[copy.locale]?[cue.id] ?? [cue.title,cue.text]}
    private var chakraLabel:String {
        chakra==0 ? local[12] : payload.modules.label(payload.poses[poses[pose]]?.points[chakraIDs[chakra]]?.label ?? chakraIDs[chakra],locale:copy.locale)
    }
    private var regionLabel:String {region=="all" ? local[13] : payload.poses[poses[pose]]?.points[region]?.label ?? region}
    private func control(_ title:String,_ id:Int,_ key:String,action:@escaping()->Void)->some View {
        Button(action:action){Text(title).font(.system(size:26,weight:.semibold)).lineLimit(2)}
            .buttonStyle(.bordered).focused($focus,equals:id).accessibilityIdentifier(key)
    }
    private func cycleMode(){clock.reset();storedMode=(mode+1)%modes.count;failed=false;editSymbols=false}
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {Text(local[0]).font(.system(size:42,weight:.bold));Spacer();control(local[2],0,"manualDetailedClose",action:close)}
            Text(local[1]).font(.system(size:26)).foregroundStyle(.secondary)
            if editSymbols {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:12),count:4),spacing:12){
                    ForEach(Array(payload.box.symbols.enumerated()),id:\.offset){ pair in
                        control((symbols.contains(pair.element) ? "✓ ":"")+payload.box.label(pair.element,locale:copy.locale),30+pair.offset,"manualDetailedSymbol-"+pair.element){
                            var chosen=symbols;if let i=chosen.firstIndex(of:pair.element){chosen.remove(at:i)}else{chosen.append(pair.element)};boxSelection=chosen.joined(separator:",")
                        }
                    }
                }
                control(local[24],44,"manualDetailedSymbolDone"){editSymbols=false;focus=18}
            } else if let engine,!failed {
                TVGuidedManualSurface(engine:engine,mode:modes[mode],pose:poses[pose],seconds:clock.elapsed,duration:duration,chakra:chakraIDs[chakra],system:layers[system],region:region,hand:leftHand ? "left":"right",closeup:closeup,yaw:yaw,zoom:zoom,symbols:symbols,reduced:reduced,failure:{failed=true})
                    .accessibilityIdentifier("manualDetailedSurface").frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {Text(local[25]).frame(maxWidth:.infinity,maxHeight:.infinity)}
            if mode==4,cueCopy.count==2 {
                Text(cueCopy[0]).font(.system(size:32,weight:.semibold)).accessibilityIdentifier("manualEnergyBarCue")
                Text(cueCopy[1]).font(.system(size:25)).lineLimit(2)
            } else if mode==2 {
                let names=chakra==0 ? chakraIDs.dropFirst().map{payload.modules.label(payload.poses[poses[pose]]?.points[$0]?.label ?? $0,locale:copy.locale)} : [chakraLabel]
                Text(names.joined(separator:" · ")).font(.system(size:26)).accessibilityIdentifier("manualChakraLabels")
            }
            HStack(spacing:15){
                control(local[14]+": "+local[3+mode],1,"manualDetailedMode",action:cycleMode)
                control(local[15]+": "+local[9+pose],2,"manualDetailedPose"){storedPose=(pose+1)%poses.count;failed=false}
                control(local[20],3,"manualDetailedRotate"){yaw += .pi/12}
                control(local[21]+" −",4,"manualDetailedZoomOut"){zoom=max(0.75,zoom-0.15)}.disabled(zoom<=0.75)
                control(local[21]+" +",5,"manualDetailedZoomIn"){zoom=min(1.9,zoom+0.15)}.disabled(zoom>=1.9)
            }
            HStack(spacing:15){
                control(copy[clock.running ? "pause":"start"],6,"manualDetailedTransport"){clock.toggle(now,duration:duration,repeating:repeating)}
                control(copy["back10"],7,"manualDetailedBack10"){clock.seek(clock.elapsed-10,now:now,duration:duration)}
                control(copy["forward10"],8,"manualDetailedForward10"){clock.seek(clock.elapsed+10,now:now,duration:duration)}
                control(copy["stop"],9,"manualDetailedStop"){clock.reset()}
                if mode != 4 { control("\(Int(duration/60)) min",10,"manualDetailedDuration"){let a=[5,10,20,30];storedMinutes=a[((a.firstIndex(of:storedMinutes) ?? 0)+1)%a.count];clock.reset()}.disabled(clock.running) }
                control(local[22]+(repeating ? " ✓":""),11,"manualDetailedRepeat"){repeating.toggle()}
                Text("\(Int(clock.elapsed))/\(Int(duration)) s").font(.system(size:27,design:.monospaced)).accessibilityIdentifier("manualDetailedTime")
            }
            HStack(spacing:15){
                if mode==2 {control(chakraLabel,13,"manualDetailedChakra"){storedChakra=(chakra+1)%chakraIDs.count}}
                if mode==3 {
                    control(payload.modules.label(layerLabels[system],locale:copy.locale),14,"manualDetailedBodySystem"){storedSystem=(system+1)%layers.count}
                    control(local[16]+": "+regionLabel,15,"manualDetailedBodyRegion"){let r=regions;storedRegion=r[((r.firstIndex(of:region) ?? 0)+1)%r.count]}
                }
                if mode==4 {
                    control(local[leftHand ? 17:18],16,"manualEnergyBarHand"){leftHand.toggle()}
                    control(local[19]+(closeup ? " ✓":""),17,"manualEnergyBarCloseup"){closeup.toggle()}
                }
                if mode==5 {control(local[23],18,"manualDetailedChooseBoxSymbols"){editSymbols=true;focus=30}}
            }
        }
        .padding(.horizontal,84).padding(.vertical,38)
        .onAppear{if engine==nil{engine=TVGuidedSceneEngine(payload:payload,root:root)};focus=1}
        .task {
            while !Task.isCancelled {
                if clock.running {clock.refresh(now,duration:duration,repeating:repeating)}
                do{try await Task.sleep(nanoseconds:clock.running ? 33_333_333 : 200_000_000)}catch{break}
            }
        }
        .onChange(of:scenePhase){_,phase in if phase != .active {clock.pause(now,duration:duration,repeating:repeating)}}
        .onExitCommand {if editSymbols{editSymbols=false;focus=18}else{close()}}
        .onPlayPauseCommand {clock.toggle(now,duration:duration,repeating:repeating)}
    }
}
#endif
