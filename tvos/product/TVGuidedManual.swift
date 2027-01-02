// SPDX-License-Identifier: Apache-2.0
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import SwiftUI
import SceneKit
import MetalKit
import JavaScriptCore

struct TVGuidedManualSurface:UIViewRepresentable {
    let engine:TVGuidedSceneEngine
    let mode:String;let pose:String;let seconds:Double;let duration:Double
    let chakra:String;let system:String;let region:String;let hand:String;let closeup:Bool
    let yaw:Double;let zoom:Double;let symbols:[String];var design:TVBoxDesign?=nil;var preferRebal=false;let reduced:Bool
    let failure:()->Void
    func makeUIView(context:Context)->SCNView {
        let v=SCNView(frame:.zero);v.scene=engine.scene;v.pointOfView=engine.camera
        v.rendersContinuously=false;v.isPlaying=false;v.antialiasingMode = .multisampling4X
        v.isUserInteractionEnabled=false;return v
    }
    func updateUIView(_ view:SCNView,context:Context){
        if !engine.renderManual(mode:mode,pose:pose,seconds:seconds,duration:duration,chakra:chakra,system:system,region:region,hand:hand,closeup:closeup,yaw:yaw,zoom:zoom,symbols:symbols,design:design,preferRebal:preferRebal,reduced:reduced){DispatchQueue.main.async(execute:failure)}
        view.setNeedsDisplay()
    }
}

@MainActor
struct TVGuidedManualView:View {
    let payload:TVGuidedPayload;let root:URL;let copy:TVContent;let reduced:Bool
    @ObservedObject var player:TVPlayback;@Binding var volume:Int;let visualActivity:(Bool)->Void;let close:()->Void
    @State private var audioPresented=false
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("ocftv.manualDetailed.mode") private var storedMode=0
    @AppStorage("ocftv.manualDetailed.pose") private var storedPose=0
    @AppStorage("ocftv.manualDetailed.minutes") private var storedMinutes=5
    @AppStorage("ocftv.manualDetailed.repeat") private var repeating=false
    @AppStorage("ocftv.manualDetailed.chakra") private var storedChakra=0
    @AppStorage("ocftv.manualDetailed.system") private var storedSystem=0
    @AppStorage("ocftv.manualDetailed.region") private var storedRegion="all"
    @AppStorage("ocftv.manualDetailed.leftHand") private var leftHand=false
    @AppStorage("ocftv.manualDetailed.preferRebal") private var preferRebal=false
    @AppStorage("ocftv.manualDetailed.closeup") private var closeup=true
    @AppStorage("ocftv.guided.box.symbols") private var boxSelection=""
    @State private var clock=TVGuidedManualClock()
    @AppStorage("ocftv.paths.aurora.flow") private var auroraFlow=1.0
    @AppStorage("ocftv.paths.aurora.light") private var auroraLight="natural"
    @AppStorage("ocftv.paths.aurora.yaw") private var auroraYaw=0.0
    @AppStorage("ocftv.paths.aurora.pitch") private var auroraPitch=0.0
    @State private var aurora:TVGuidedAuroraRenderer?
    @State private var wind=TVPathsWind()
    @State private var distance=TVPathsWind()
    @AppStorage("ocftv.paths.speed") private var pathsSpeed=0.75
    @AppStorage("ocftv.paths.sway") private var pathsSway=false
    @State private var falls:TVGuidedFallsRenderer?
    @State private var sea:TVGuidedSeaRenderer?
    @State private var woods:TVGuidedWoodsRenderer?
    @State private var engine:TVGuidedSceneEngine?
    @State private var failed=false
    @State private var yaw=0.0
    @State private var zoom=1.0
    @State private var editSymbols=false
    @State private var boxDesign:TVBoxDesign?;@State private var invalidBox=false
    private func loadBox(){switch TVBoxDesignStore.read(payload){case .valid(let design):boxDesign=design;invalidBox=false;case .missing:boxDesign=TVBoxDesign.defaults(payload,symbols:symbols);invalidBox=false;case .invalid:boxDesign=nil;invalidBox=true}}
    private func saveBox(_ design:TVBoxDesign)->Bool{guard TVBoxDesignStore.save(design,payload:payload) else{return false};boxDesign=design;invalidBox=false;failed=false;return true}
    @FocusState private var focus:Int?
    private let modes=["rebal","ball","chakras","map","bar","box","aurora","cave","passage","falls","surf","beach","forest","meadow","paths-map"]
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
    private var pathsMode:Bool{mode>=6}
    private var pathsWalking:Bool{mode==7 || mode==8 || [11,12,13].contains(mode)}
    private var pathsLabel:String {
        if mode==6{return auroraLabel}
        if mode==14{return "Paths"}
        if mode>=12{return (["es":["Bosque iluminado","Prado de flores silvestres"],"pt-BR":["Floresta ensolarada","Prado de flores silvestres"],"fr":["Forêt ensoleillée","Prairie de fleurs sauvages"],"zh-Hans":["阳光森林","野花草甸"]][copy.locale] ?? ["Sunlit forest","Wildflower meadow"])[min(1,mode-12)]}
        if mode>=10{return (["es":["Oleaje del océano","Línea de marea"],"pt-BR":["Ondas do oceano","Linha da maré"],"fr":["Houle de l’océan","Ligne de marée"],"zh-Hans":["海浪","潮线"]][copy.locale] ?? ["Ocean surf","Tide line"])[min(1,mode-10)]}
        let labels=["es":["Cueva de cristal","Paso tras el velo","Gruta de cascadas"],"pt-BR":["Caverna de cristal","Passagem pelo véu","Gruta da cachoeira"],"fr":["Grotte de cristal","Traversée du voile","Grotte de la cascade"],"zh-Hans":["水晶洞穴","穿过水帘","瀑布洞穴"]][copy.locale] ?? ["Crystal cave","Through the veil","Waterfall grotto"]
        return labels[max(0,min(2,mode-7))]
    }
    private var auroraLabel:String{["es":"Lago de auroras","pt-BR":"Lago de auroras","fr":"Lac d’aurores","zh-Hans":"极光湖"][copy.locale] ?? "Aurora lake"}
    private var auroraLights:[String]{(mode>=10 ? ["natural"]:["natural","rainbow"])+payload.paths.guide.colors.keys.sorted()}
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
    // SwiftUI's long-lived task must not retain the mode/settings from the
    // initial SceneKit view. A scene change, flow/rate change or motion setting
    // starts a new task with the exact current source inputs, while the existing
    // monotonic clock and accumulated wind remain in State.
    private struct MotionConfig:Equatable {
        let mode:Int;let duration:Double;let repeating:Bool;let paths:Bool;let walking:Bool
        let flow:Double;let speed:Double;let reduced:Bool
    }
    private var motionConfig:MotionConfig{MotionConfig(mode:mode,duration:duration,repeating:repeating,paths:pathsMode,walking:pathsWalking,flow:auroraFlow,speed:pathsSpeed,reduced:reduced)}
    private func syncWind(_ before:Double,config:MotionConfig){if config.paths{wind.advance(before:before,after:clock.elapsed,duration:config.duration,flow:config.flow,reduced:config.reduced);if config.walking{distance.advance(before:before,after:clock.elapsed,duration:config.duration,flow:config.speed,reduced:config.reduced,limit:1.6)}}}
    private func refreshClock(_ config:MotionConfig){let before=clock.elapsed;clock.refresh(now,duration:config.duration,repeating:config.repeating);syncWind(before,config:config)}
    private var clockLabel:String{"\(Int(clock.elapsed))/\(Int(duration)) s"}
    private var clockAccessibilityLabel:String{
        // Exact synthetic native witness only; never expose debug values in
        // the ordinary user-facing display or accessibility announcement.
        guard ProcessInfo.processInfo.arguments.contains("-ocf-tv-guided-clock-witness"),pathsMode else{return clockLabel}
        return "\(clockLabel)|wind=\(wind.seconds)|distance=\(distance.seconds)"
    }
    private func resetClock(){clock.reset();wind.seek(0,flow:auroraFlow,reduced:reduced);distance.seek(0,flow:pathsSpeed,reduced:reduced,limit:1.6)}
    private func toggleClock(){let before=clock.elapsed,wasRunning=clock.running;clock.toggle(now,duration:duration,repeating:repeating);if wasRunning{syncWind(before,config:motionConfig)}else if clock.elapsed<before{wind.seek(clock.elapsed,flow:auroraFlow,reduced:reduced);distance.seek(clock.elapsed,flow:pathsSpeed,reduced:reduced,limit:1.6)}}
    private func seekClock(_ t:Double){clock.seek(t,now:now,duration:duration);wind.seek(clock.elapsed,flow:auroraFlow,reduced:reduced);distance.seek(clock.elapsed,flow:pathsSpeed,reduced:reduced,limit:1.6)}
    private func cycleMode(){resetClock();storedMode=(mode+1)%modes.count;failed=false;editSymbols=false;preparePaths()}
    private func preparePaths(){
        if mode==14 {falls=nil;sea=nil;woods=nil;return}
        if mode>=12 {
            falls=nil;sea=nil;if auroraLight=="rainbow"{auroraLight="natural"}
            guard woods?.name != modes[mode] else{return}
            if let shader=payload.woodsShader(root:root),let atlas=payload.woodsAtlas(root:root),let noise=payload.pathsNoise(root:root),let layers=payload.woodsLayers(modes[mode],root:root){woods=TVGuidedWoodsRenderer(name:modes[mode],shader:shader,atlas:atlas,operations:payload.woods.atlas.operations,noise:noise,layers:layers)}else{woods=nil};return
        }
        woods=nil
        if mode>=10 {
            falls=nil;if auroraLight=="rainbow"{auroraLight="natural"}
            guard sea?.name != modes[mode] else{return}
            if let noise=payload.pathsNoise(root:root),let shader=payload.seaFile("Paths-Sea.metal",root:root),let script=payload.seaFile("Paths-Coast.js",root:root),let grid=payload.seaFile("Paths-SeaGrid.bin",root:root),let indices=payload.seaFile("Paths-SeaIndex.bin",root:root){sea=TVGuidedSeaRenderer(name:modes[mode],noise:noise,shader:shader,script:script,grid:grid,indices:indices,proof:payload.sea)}else{sea=nil};return
        }
        sea=nil
        guard mode>=7 else{falls=nil;return}
        if falls?.name==modes[mode]{return}
        if let shader=payload.fallsShader(root:root),let noise=payload.pathsNoise(root:root),let layers=payload.fallsLayers(modes[mode],root:root){falls=TVGuidedFallsRenderer(name:modes[mode],shader:shader,noise:noise,layers:layers)}else{falls=nil}
    }
    var body:some View {
        if audioPresented {
            TVGuidedAudioPanel(payload:payload,copy:copy,player:player,volume:$volume,scene:mode==4 ? "energyBar":mode==5 ? "conversionBox3D":"stillwater",close:{audioPresented=false})
        }else if mode==14 {
            TVGuidedPathsStudio(payload:payload,root:root,copy:copy,reduced:reduced,player:player,volume:$volume,visualActivity:visualActivity,close:{storedMode=6})
        }else{
        VStack(alignment:.leading,spacing:12) {
            Text(local[0]).font(.system(size:42,weight:.bold))
            Text(local[1]).font(.system(size:26)).foregroundStyle(.secondary)
            if editSymbols {
                TVGuidedBoxEditor(payload:payload,copy:copy,initial:boxDesign,invalid:invalidBox,onSave:saveBox,close:{editSymbols=false;focus=18})
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
            } else if mode==5 && invalidBox {
                Text(local[25]).frame(maxWidth:.infinity,maxHeight:.infinity)
            } else if mode==6 {
                if let aurora,!failed {
                    TVGuidedAuroraSurface(renderer:aurora,seconds:reduced ? 0 : wind.seconds,yaw:auroraYaw,pitch:auroraPitch,light:auroraLight,tint:payload.paths.guide.colors[auroraLight] ?? "#76d9ff").id(ObjectIdentifier(aurora)).accessibilityIdentifier("manualPathsAuroraSurface").frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {Text(local[25]).frame(maxWidth:.infinity,maxHeight:.infinity)}
            } else if mode>=12 {
                if let woods,!failed {
                    TVGuidedWoodsSurface(renderer:woods,seconds:reduced ? 0:wind.seconds,distance:reduced ? 0:distance.seconds,yaw:auroraYaw,pitch:auroraPitch,sway:pathsSway && !reduced && pathsSpeed>0,light:auroraLight,tint:payload.paths.guide.colors[auroraLight] ?? "#76d9ff").id(ObjectIdentifier(woods)).accessibilityIdentifier("manualPathsWoodsSurface").frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {Text(local[25]).frame(maxWidth:.infinity,maxHeight:.infinity)}
            } else if mode>=10 {
                if let sea,!failed {
                    TVGuidedSeaSurface(renderer:sea,seconds:reduced ? 0:wind.seconds,distance:reduced ? 0:distance.seconds,yaw:auroraYaw,pitch:auroraPitch,sway:pathsSway && !reduced && pathsSpeed>0,light:auroraLight,tint:payload.paths.guide.colors[auroraLight] ?? "#76d9ff",failure:{failed=true}).id(ObjectIdentifier(sea)).accessibilityIdentifier("manualPathsSeaSurface").frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {Text(local[25]).frame(maxWidth:.infinity,maxHeight:.infinity)}
            } else if mode>=7 {
                if let falls,!failed {
                    TVGuidedFallsSurface(renderer:falls,seconds:reduced ? 0:wind.seconds,distance:reduced ? 0:distance.seconds,yaw:auroraYaw,pitch:auroraPitch,sway:pathsSway && !reduced && pathsSpeed>0,light:auroraLight,tint:payload.paths.guide.colors[auroraLight] ?? "#76d9ff").id(ObjectIdentifier(falls)).accessibilityIdentifier("manualPathsFallsSurface").frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {Text(local[25]).frame(maxWidth:.infinity,maxHeight:.infinity)}
            } else if let engine,!failed {
                TVGuidedManualSurface(engine:engine,mode:modes[mode],pose:poses[pose],seconds:clock.elapsed,duration:duration,chakra:chakraIDs[chakra],system:layers[system],region:region,hand:leftHand ? "left":"right",closeup:closeup,yaw:yaw,zoom:zoom,symbols:symbols,design:boxDesign,preferRebal:preferRebal,reduced:reduced,failure:{failed=true})
                    .accessibilityIdentifier("manualDetailedSurface").frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {Text(local[25]).frame(maxWidth:.infinity,maxHeight:.infinity)}
            if mode==4,cueCopy.count==2 {
                Text(cueCopy[0]).font(.system(size:32,weight:.semibold)).accessibilityIdentifier("manualEnergyBarCue")
                Text(cueCopy[1]).font(.system(size:25)).lineLimit(2)
            } else if mode==2 {
                let names=chakra==0 ? chakraIDs.dropFirst().map{payload.modules.label(payload.poses[poses[pose]]?.points[$0]?.label ?? $0,locale:copy.locale)} : [chakraLabel]
                Text(names.joined(separator:" · ")).font(.system(size:26)).accessibilityIdentifier("manualChakraLabels")
            }
            // Keep the audio and return actions in the same contiguous remote
            // focus area as the scene controls. A large non-focusable renderer
            // between the old top-right buttons and bottom controls left the
            // native tvOS focus engine unable to reach either header action.
            HStack(spacing:15){
                control(payload.paths.label("audioSettings",locale:copy.locale),28,"manualVisualAudio"){if clock.running{toggleClock()};visualActivity(false);audioPresented=true}
                control(local[2],0,"manualDetailedClose",action:close)
                Spacer()
            }.focusSection()
            HStack(spacing:15){
                control(local[14]+": "+(pathsMode ? pathsLabel : local[3+mode]),1,"manualDetailedMode",action:cycleMode)
                control(local[15]+": "+local[9+pose],2,"manualDetailedPose"){storedPose=(pose+1)%poses.count;failed=false}.disabled(pathsMode)
                control(local[20],3,"manualDetailedRotate"){if pathsMode{auroraYaw=min(0.55,auroraYaw+0.1)}else{yaw += .pi/12}}
                control(local[21]+" −",4,"manualDetailedZoomOut"){zoom=max(0.75,zoom-0.15)}.disabled(zoom<=0.75 || pathsMode)
                control(local[21]+" +",5,"manualDetailedZoomIn"){zoom=min(1.9,zoom+0.15)}.disabled(zoom>=1.9 || pathsMode)
            }
            HStack(spacing:15){
                control(copy[clock.running ? "pause":"start"],6,"manualDetailedTransport"){toggleClock()}
                control(copy["back10"],7,"manualDetailedBack10"){seekClock(clock.elapsed-10)}
                control(copy["forward10"],8,"manualDetailedForward10"){seekClock(clock.elapsed+10)}
                control(copy["stop"],9,"manualDetailedStop"){resetClock()}
                if mode != 4 { control("\(Int(duration/60)) min",10,"manualDetailedDuration"){let a=[5,10,20,30];storedMinutes=a[((a.firstIndex(of:storedMinutes) ?? 0)+1)%a.count];resetClock()}.disabled(clock.running) }
                control(local[22]+(repeating ? " ✓":""),11,"manualDetailedRepeat"){repeating.toggle()}
                Text(clockLabel).font(.system(size:27,design:.monospaced)).accessibilityLabel(Text(clockAccessibilityLabel)).accessibilityIdentifier("manualDetailedTime")
            }
            HStack(spacing:15){
                if mode==1 {control("REBAL"+(preferRebal ? " ✓":""),19,"manualBallREBAL"){preferRebal.toggle()}}
                if mode==2 {control(chakraLabel,13,"manualDetailedChakra"){storedChakra=(chakra+1)%chakraIDs.count}}
                if mode==3 {
                    control(payload.modules.label(layerLabels[system],locale:copy.locale),14,"manualDetailedBodySystem"){storedSystem=(system+1)%layers.count}
                    control(local[16]+": "+regionLabel,15,"manualDetailedBodyRegion"){let r=regions;storedRegion=r[((r.firstIndex(of:region) ?? 0)+1)%r.count]}
                }
                if mode==4 {
                    control(local[leftHand ? 17:18],16,"manualEnergyBarHand"){leftHand.toggle()}
                    control(local[19]+(closeup ? " ✓":""),17,"manualEnergyBarCloseup"){closeup.toggle()}
                }
                if pathsMode {
                    control("←",20,"manualAuroraLeft"){auroraYaw=max(-0.55,auroraYaw-0.1)}
                    control("↑",21,"manualAuroraUp"){auroraPitch=min(0.30,auroraPitch+0.1)}
                    control("↓",22,"manualAuroraDown"){auroraPitch=max(-0.30,auroraPitch-0.1)}
                    control("↺",23,"manualAuroraCenter"){auroraYaw=0;auroraPitch=0}
                    control("◌ \(String(format:"%.2f",auroraFlow))×",24,"manualAuroraFlow"){let a=[0.0,0.5,1.0,1.5];auroraFlow=a[((a.firstIndex(of:auroraFlow) ?? 2)+1)%a.count]}
                    control("◈ \(auroraLight)",25,"manualAuroraLight"){auroraLight=auroraLights[((auroraLights.firstIndex(of:auroraLight) ?? 0)+1)%auroraLights.count]}
                    if pathsWalking {
                        control("↠ \(String(format:"%.2f",pathsSpeed))×",26,"manualPathsSpeed"){let a=[0.0,0.5,0.75,1.0,1.6];pathsSpeed=a[((a.firstIndex(of:pathsSpeed) ?? 2)+1)%a.count]}
                        control("↔"+(pathsSway ? " ✓":""),27,"manualPathsSway"){pathsSway.toggle()}
                    }
                }
                if mode==5 {control(local[23],18,"manualDetailedChooseBoxSymbols"){editSymbols=true;focus=30}}
            }
        }
        .padding(.horizontal,84).padding(.vertical,38)
        // The audio panel replaces this whole view. tvOS previously restored
        // the opener's focus after Done, overwriting the onAppear assignment.
        // Declare the returned route's focus preference at its entry boundary,
        // including user-initiated reentry, without diverting D-pad movement
        // between controls inside the route.
        .defaultFocus($focus, 1, priority: .userInitiated)
        .onAppear{loadBox();if engine==nil{engine=TVGuidedSceneEngine(payload:payload,root:root)};if let noise=payload.pathsNoise(root:root){aurora=TVGuidedAuroraRenderer(noise:noise)};preparePaths();focus=1;visualActivity(clock.running && !editSymbols)}
        .task(id:motionConfig) { [config=motionConfig] in
            while !Task.isCancelled {
                if clock.running {refreshClock(config)}
                do{try await Task.sleep(nanoseconds:clock.running ? 33_333_333 : 200_000_000)}catch{break}
            }
        }
        .onChange(of:storedMode){_,_ in preparePaths()}
        .onChange(of:clock.running){_,running in visualActivity(running && !editSymbols && !audioPresented)}
        .onChange(of:editSymbols){_,editing in visualActivity(clock.running && !editing && !audioPresented)}
        .onChange(of:scenePhase){_,phase in if phase == .background,clock.running {toggleClock();visualActivity(false)}}
        .onDisappear{visualActivity(false)}
        .onExitCommand {if !editSymbols{close()}}
        .onPlayPauseCommand {toggleClock()}
        }
    }
}
/// Exact source renderSky kernel (GLSL to Metal), projected binary texture,
/// same normalized clip space and linear repeating mipmapped sampling. This is
/// one supported Paths family, not a claim that the other seven scenes run.
// An MTKView retains its drawable/device configuration and has a weak delegate.
// Each native surface must have SwiftUI identity tied to its exact renderer
// object at every call site; consecutive scenes may share one view type but
// never one renderer. Clock, wind, camera and light changes keep that identity.
private enum TVPathsQuality {
    static func cap(_ value:String)->CGFloat{value=="eco" ? 150000:value=="high" ? 420000:280000}
    // These paused MTKViews intentionally use the shared visual clock rather
    // than a second timer. Submit the current uniforms explicitly: an ordinary
    // UIView invalidation can leave the displayed Metal drawable unchanged
    // even while the SwiftUI timer and source parameters advance.
    @MainActor static func present(_ view:MTKView){
        guard view.window != nil,view.drawableSize.width>0,view.drawableSize.height>0 else{view.setNeedsDisplay();return}
        view.draw()
    }
}
private final class TVGuidedAuroraRenderer:NSObject,MTKViewDelegate {
    let device:MTLDevice;let queue:MTLCommandQueue;let pipeline:MTLRenderPipelineState;let texture:MTLTexture
    var parameters=(SIMD4<Float>(1,0,0,0),SIMD4<Float>(0,0,0,0),SIMD4<Float>(0,0,0,0))
    init?(noise:Data){
        guard noise.count==512*512*4,let d=MTLCreateSystemDefaultDevice(),let q=d.makeCommandQueue(),let library=try? d.makeLibrary(source:Self.source,options:nil),let vertex=library.makeFunction(name:"ocfAuroraFullscreenVertex"),let fragment=library.makeFunction(name:"sky") else{return nil}
        let state=MTLRenderPipelineDescriptor();state.vertexFunction=vertex;state.fragmentFunction=fragment;state.colorAttachments[0].pixelFormat = .bgra8Unorm
        let descriptor=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:512,height:512,mipmapped:true);descriptor.usage = [.shaderRead];descriptor.storageMode = .shared
        guard let p=try? d.makeRenderPipelineState(descriptor:state),let field=d.makeTexture(descriptor:descriptor),let command=q.makeCommandBuffer(),let blit=command.makeBlitCommandEncoder() else{return nil}
        noise.withUnsafeBytes{raw in if let base=raw.baseAddress{field.replace(region:MTLRegionMake2D(0,0,512,512),mipmapLevel:0,withBytes:base,bytesPerRow:512*4)}}
        blit.generateMipmaps(for:field);blit.endEncoding();command.commit()
        device=d;queue=q;pipeline=p;texture=field;super.init()
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func draw(in view:MTKView){
        guard let drawable=view.currentDrawable,let descriptor=view.currentRenderPassDescriptor,let command=queue.makeCommandBuffer(),let encoder=command.makeRenderCommandEncoder(descriptor:descriptor) else{return}
        parameters.0.x=Float(max(1,view.drawableSize.width)/max(1,view.drawableSize.height));let u=[parameters.0,parameters.1,parameters.2]
        encoder.setRenderPipelineState(pipeline);encoder.setFragmentTexture(texture,index:0);u.withUnsafeBufferPointer{p in if let base=p.baseAddress{encoder.setFragmentBytes(base,length:MemoryLayout<SIMD4<Float>>.stride*3,index:0)}}
        encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3);encoder.endEncoding();command.present(drawable);command.commit()
    }
    static let source="""
    #include <metal_stdlib>
    using namespace metal;
    struct VertexOut {float4 position [[position]];float2 clip;};
    vertex VertexOut ocfAuroraFullscreenVertex(uint id [[vertex_id]]) {
      const float2 clip=float2((id<<1)&2,id&2)*2.0-1.0;return {float4(clip,0,1),clip};
    }
    constexpr sampler texSampler(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
    float3 rand3(float2 p){float3 q=fract(p.xyx*float3(.1031,.1136,.0973));q+=dot(q,q.yzx+19.19);return fract((q.xxy+q.yzz)*q.zyx);}
    float stars(float2 a,float s,float time){float2 q=s*a;float3 n=rand3(floor(q));float d=length(fract(q)-(.15+.7*n.xy));float sparkle=.64+.34*cos(time*(.26+n.y)+n.x*45.);return smoothstep(.78,1.,n.z)*sparkle*(1.-smoothstep(0.,.018+.0014*s,d));}
    float3 lights(float2 q,float k,float time,float prism,float3 tint,float energy,texture2d<float> field){
      float t=time*.105+k*5.;float x=q.x*(1.+.25*k);float arch=.28+.1*k+.071*sin(x*6.4+t)+.044*sin(11.*x-t*.7)+.045*sin(x*4.+t*.8);float y=q.y-arch;float u=x-.19*y+.056*sin(x*12.+t)+.027*sin(21.*x-1.4*t);
      float4 rays=field.sample(texSampler,float2(u*.67+.054*t,y*.032-.05*t+.33*k));float filament=.19+.61*rays.r+.29*rays.g;float band=smoothstep(-.055,.048,y)*exp(-max(y,0.)*6.1);float sheen=exp(-abs(y)*9.)*.28;float weight=.54+.46*sin(x*5.5+t);
      float3 base=mix(float3(.04,1.,.64),float3(.18,.49,1.),k);if(prism>.5)base=.54+.45*cos(4.3*x+float3(.25,-1.84,2.34));else base=mix(base,tint,energy);
      float3 col=mix(base,float3(.64,.23,.92),smoothstep(.06,.30,y)*(.94-.53*energy));return col*(band*filament*filament*1.3+sheen)*(.43+.55*weight);
    }
    fragment float4 sky(VertexOut in [[stage_in]],constant float4* u [[buffer(0)]],texture2d<float> field [[texture(0)]]){
      float aspect=u[0].x,time=u[0].y,yaw=u[0].z,pitch=u[0].w,energy=u[1].w,prism=u[2].x;float3 tint=u[1].xyz;float2 clip=in.clip;
      float2 a=clip*float2(aspect,1.)*.54*pow(min(aspect,1.),-.36);a+=float2(yaw,pitch+.145);bool lake=a.y<0.;float2 q=float2(a.x,abs(a.y));float4 ripple=field.sample(texSampler,float2(q.x*.35,q.y*4.+time*.07));
      if(lake)q+=((ripple.ra-.5)*float2(.064,.18)+.021*sin(q.y*433.+time*1.6))*smoothstep(.0,.37,q.y);float4 neb=field.sample(texSampler,q*float2(.43,.88)+time*.0003);
      float3 c=mix(float3(.29,.37,.62),float3(.025,.036,.117),smoothstep(.0,.51,q.y));float belt=exp(-abs(q.y-.44-.29*q.x)*6.);c+=neb.r*neb.r*float3(.34,.2,.45)*belt;
      c+=lights(q,1.,time,prism,tint,energy,field)*.84+lights(q,0.,time,prism,tint,energy,field);c+=(stars(q,38.,time)+stars(q,92.,time)*.72)*float3(.97,1.,1.22);
      float m=length(q-float2(-.17,.219));c+=float3(.94,.95,.87)*(.006/(.028+m)+.78*(1.-smoothstep(.023,.025,m)));
      for(int i=0;i<3;i++){float k=float(i),x=q.x+.87*k;float4 peaks=field.sample(texSampler,float2(x*.51,.26*k+.21));float r=.028+.058*peaks.r+.043*peaks.b+(.19+.08*cos(15.*x))*abs(q.x);r*=1.-k*.25;float3 rock=mix(float3(.115,.172,.292),float3(.012,.039,.096),k*.5);rock+=float3(.17,.22,.32)*(1.-smoothstep(.0,.03,abs(q.y-r)))*smoothstep(.51,.87,neb.r);c=mix(c,rock,smoothstep(-.001,.002,r-q.y));}
      if(lake){c*=.61+.29*ripple.r;c+=float3(.085,.166,.225)*smoothstep(.38,.92,ripple.g)*smoothstep(.03,.45,-a.y);}c+=float3(.10,.11,.16)*exp(-abs(a.y)*56.);return float4(c*(1.-.135*dot(clip,clip)),1.);
    }
    """
}
private struct TVGuidedAuroraSurface:UIViewRepresentable {
    let renderer:TVGuidedAuroraRenderer;let seconds:Double;let yaw:Double;let pitch:Double;let light:String;let tint:String
    var quality:String="normal"
    private final class SizedView:MTKView {
        var cap:CGFloat=280000
        override func layoutSubviews(){super.layoutSubviews();let w=max(1,bounds.width),h=max(1,bounds.height),scale=min(1,sqrt(cap/(w*h)),2400/max(w,h));drawableSize=CGSize(width:max(1,(w*scale).rounded()),height:max(1,(h*scale).rounded()));setNeedsDisplay()}
    }
    func makeUIView(context:Context)->MTKView {
        let v=SizedView(frame:.zero,device:renderer.device);v.delegate=renderer;v.colorPixelFormat = .bgra8Unorm;v.isPaused=true;v.enableSetNeedsDisplay=true;v.isUserInteractionEnabled=false;v.autoResizeDrawable=false;v.cap=TVPathsQuality.cap(quality);return v
    }
    func updateUIView(_ view:MTKView,context:Context){
        if let v=view as? SizedView,v.cap != TVPathsQuality.cap(quality){v.cap=TVPathsQuality.cap(quality);v.setNeedsLayout()}
        let hex=UInt32(tint.dropFirst(),radix:16) ?? 0x76d9ff
        renderer.parameters.0=SIMD4(1,Float(seconds.isFinite ? seconds:0),Float(yaw.isFinite ? min(0.55,max(-0.55,yaw)):0),Float(pitch.isFinite ? min(0.30,max(-0.30,pitch)):0))
        renderer.parameters.1=SIMD4(Float((hex>>16)&255)/255,Float((hex>>8)&255)/255,Float(hex&255)/255,light=="natural" ? 0:1);renderer.parameters.2.x=light=="rainbow" ? 1:0
        TVPathsQuality.present(view)
    }
}
/// Original cave/passage/falls exact Float32 source layers and mechanically
/// translated shader. Three pass depth/blend order is retained; original CPU
/// frustum optimization is not yet ported (GPU clips exact full geometry).
private final class TVGuidedFallsRenderer:NSObject,MTKViewDelegate {
    let name:String;let device:MTLDevice;let queue:MTLCommandQueue;let sky:MTLRenderPipelineState;let pipelines:[MTLRenderPipelineState];let depths:[MTLDepthStencilState];let texture:MTLTexture;let layers:[(MTLBuffer,Int)]
    var uniforms=Array(repeating:SIMD4<Float>(0,0,0,0),count:5)
    init?(name:String,shader:String,noise:Data,layers:[(Data,Int)]){
        guard noise.count==512*512*4,layers.count==3,let device=MTLCreateSystemDefaultDevice(),let queue=device.makeCommandQueue(),let library=try? device.makeLibrary(source:shader,options:nil),let quad=library.makeFunction(name:"fallsQuad"),let backdrop=library.makeFunction(name:"fallsBackdrop"),let vertex=library.makeFunction(name:"fallsVertex"),let fragment=library.makeFunction(name:"fallsOpaque") else{return nil}
        func pipeline(_ v:MTLFunction,_ f:MTLFunction,_ blend:Int)->MTLRenderPipelineState?{
            let p=MTLRenderPipelineDescriptor();p.vertexFunction=v;p.fragmentFunction=f;p.depthAttachmentPixelFormat = .depth32Float
            if let c=p.colorAttachments[0]{c.pixelFormat = .bgra8Unorm;if blend>0{c.isBlendingEnabled=true;c.sourceRGBBlendFactor=blend==2 ? .one:.sourceAlpha;c.destinationRGBBlendFactor=blend==2 ? .one:.oneMinusSourceAlpha;c.sourceAlphaBlendFactor=c.sourceRGBBlendFactor;c.destinationAlphaBlendFactor=c.destinationRGBBlendFactor}}
            return try? device.makeRenderPipelineState(descriptor:p)
        }
        guard let sky=pipeline(quad,backdrop,0) else{return nil};var states=[MTLRenderPipelineState](),d=[MTLDepthStencilState](),buffers=[(MTLBuffer,Int)]()
        for i in 0..<3{guard let p=pipeline(vertex,fragment,i) else{return nil};states.append(p)}
        for i in 0..<3{let s=MTLDepthStencilDescriptor();s.depthCompareFunction=i==0 ? .always:.less;s.isDepthWriteEnabled=i==1;guard let depth=device.makeDepthStencilState(descriptor:s) else{return nil};d.append(depth)}
        for (bytes,count) in layers{guard let buffer=bytes.withUnsafeBytes({(raw:UnsafeRawBufferPointer)->MTLBuffer? in guard let base=raw.baseAddress else{return nil};return device.makeBuffer(bytes:base,length:bytes.count,options:.storageModeShared)}) else{return nil};buffers.append((buffer,count))}
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:512,height:512,mipmapped:true);desc.usage=[.shaderRead];desc.storageMode = .shared
        guard let texture=device.makeTexture(descriptor:desc),let command=queue.makeCommandBuffer(),let blit=command.makeBlitCommandEncoder() else{return nil}
        noise.withUnsafeBytes{raw in if let base=raw.baseAddress{texture.replace(region:MTLRegionMake2D(0,0,512,512),mipmapLevel:0,withBytes:base,bytesPerRow:512*4)}};blit.generateMipmaps(for:texture);blit.endEncoding();command.commit()
        self.name=name;self.device=device;self.queue=queue;self.sky=sky;self.pipelines=states;self.depths=d;self.layers=buffers;self.texture=texture;super.init()
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func draw(in view:MTKView){
        guard let drawable=view.currentDrawable,let descriptor=view.currentRenderPassDescriptor,let command=queue.makeCommandBuffer(),let encoder=command.makeRenderCommandEncoder(descriptor:descriptor) else{return}
        let aspect=Float(max(1,view.drawableSize.width)/max(1,view.drawableSize.height));uniforms[0].z=aspect;uniforms[1].y=(name=="falls" ? 1.73:1.36)*min(1,pow(aspect,0.71))
        encoder.setCullMode(.none);encoder.setFragmentTexture(texture,index:0)
        uniforms.withUnsafeBufferPointer { p in
            guard let base=p.baseAddress else{return};let length=p.count*MemoryLayout<SIMD4<Float>>.stride
            encoder.setFragmentBytes(base,length:length,index:0);encoder.setRenderPipelineState(sky);encoder.setDepthStencilState(depths[0]);encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            encoder.setVertexBytes(base,length:length,index:1)
            for i in 0..<3{encoder.setRenderPipelineState(pipelines[i]);encoder.setDepthStencilState(depths[i==0 ? 1:2]);encoder.setVertexBuffer(layers[i].0,offset:0,index:0);encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:layers[i].1)}
        }
        encoder.endEncoding();command.present(drawable);command.commit()
    }
}
private struct TVGuidedFallsSurface:UIViewRepresentable {
    let renderer:TVGuidedFallsRenderer;let seconds:Double;let distance:Double;let yaw:Double;let pitch:Double;let sway:Bool;let light:String;let tint:String
    var quality:String="normal"
    private final class SizedView:MTKView{var cap:CGFloat=280000;override func layoutSubviews(){super.layoutSubviews();let w=max(1,bounds.width),h=max(1,bounds.height),scale=min(1,sqrt(cap/(w*h)),2400/max(w,h));drawableSize=CGSize(width:max(1,(w*scale).rounded()),height:max(1,(h*scale).rounded()));setNeedsDisplay()}}
    func makeUIView(context:Context)->MTKView{let v=SizedView(frame:.zero,device:renderer.device);v.delegate=renderer;v.colorPixelFormat = .bgra8Unorm;v.depthStencilPixelFormat = .depth32Float;v.clearDepth=1;v.isPaused=true;v.enableSetNeedsDisplay=true;v.isUserInteractionEnabled=false;v.autoResizeDrawable=false;v.cap=TVPathsQuality.cap(quality);return v}
    func updateUIView(_ view:MTKView,context:Context){
        if let v=view as? SizedView,v.cap != TVPathsQuality.cap(quality){v.cap=TVPathsQuality.cap(quality);v.setNeedsLayout()}
        let walk=renderer.name != "falls",d=distance.isFinite ? max(0,distance):0,z=walk ? d.truncatingRemainder(dividingBy:64)+4:0
        func trail(_ z:Double)->Double{0.65*sin(z*Double.pi/32)+0.54*sin(z*Double.pi/16)}
        let x=(walk ? trail(z):0)+(walk && sway ? 0.019*sin(d*4.5):0),h=1.61+(walk && sway ? 0.011*sin(d*9):0),angle=min(0.55,max(-0.55,yaw))+(walk ? atan((trail(z+5)-trail(z))/5):0)
        let hex=UInt32(tint.dropFirst(),radix:16) ?? 0x76d9ff
        renderer.uniforms[0]=SIMD4(Float(z),Float(seconds.isFinite ? max(0,seconds):0),1,Float(angle))
        renderer.uniforms[1]=SIMD4(Float((walk ? -0.057:0.079)+min(0.30,max(-0.30,pitch))),1,walk ? 1:0,Float(h))
        renderer.uniforms[2]=SIMD4(Float(x),walk ? 1:0,light=="rainbow" ? 1:0,light=="natural" ? 0:1)
        renderer.uniforms[3].x=renderer.name=="passage" ? 1:0
        renderer.uniforms[4]=SIMD4(Float((hex>>16)&255)/255,Float((hex>>8)&255)/255,Float(hex&255)/255,0);TVPathsQuality.present(view)
    }
}
/// Native exact source ocean/strand pass order and source world segments.
/// JavaScriptCore receives only SHA-verified, bounded pure geometry code; no
/// browser, DOM, network, external script, URLs or native bridge exposed.
private final class TVGuidedSeaRenderer:NSObject,MTKViewDelegate {
    struct Coast:Decodable{let flora:String;let shade:String;let distant:Int;let count:Int;let patches:Int}
    struct Segment{let flora:MTLBuffer;let shade:MTLBuffer;let distant:Int;let count:Int;let patches:Int}
    let name:String;let device:MTLDevice;let queue:MTLCommandQueue;let states:[MTLRenderPipelineState];let depths:[MTLDepthStencilState];let texture:MTLTexture;let grid:MTLBuffer;let indices:MTLBuffer;let indexCount:Int;let context:JSContext;let proof:TVGuidedPayload.Sea
    var uniforms=Array(repeating:SIMD4<Float>(0,0,0,0),count:8)
    var heading=0.0,pitch=0.0,flowTime=0.0,dist=0.0,sway=0.0,bob=0.0,tint=SIMD3<Float>(0,0,0),energy:Float=0
    private var groups=[Int:Segment]();private var group=0;private var ready=false
    init?(name:String,noise:Data,shader:Data,script:Data,grid:Data,indices:Data,proof:TVGuidedPayload.Sea){
        guard noise.count==512*512*4,grid.count==proof.vertices*8,indices.count==proof.indices*2,let device=MTLCreateSystemDefaultDevice(),let queue=device.makeCommandQueue(),let code=String(data:shader,encoding:.utf8),let library=try? device.makeLibrary(source:code,options:nil),let js=String(data:script,encoding:.utf8),let context=JSContext() else{return nil}
        context.evaluateScript(js);guard context.exception==nil else{return nil}
        func buffer(_ data:Data)->MTLBuffer?{data.withUnsafeBytes{(raw:UnsafeRawBufferPointer)->MTLBuffer? in guard let base=raw.baseAddress else{return nil};return device.makeBuffer(bytes:base,length:data.count,options:.storageModeShared)}}
        var pipelines=[MTLRenderPipelineState](),depths=[MTLDepthStencilState]()
        for (i,pair) in [("seaQuad","seaSky"),("seaSurfaceVertex","seaSurfaceFragment"),("seaContactVertex","seaContactFragment"),("seaFloraVertex","seaFloraFragment")].enumerated(){
            guard let v=library.makeFunction(name:pair.0),let f=library.makeFunction(name:pair.1) else{return nil}
            let p=MTLRenderPipelineDescriptor();p.vertexFunction=v;p.fragmentFunction=f;p.depthAttachmentPixelFormat = .depth32Float
            if let c=p.colorAttachments[0]{c.pixelFormat = .bgra8Unorm;if i==2{c.isBlendingEnabled=true;c.sourceRGBBlendFactor = .zero;c.destinationRGBBlendFactor = .sourceColor;c.sourceAlphaBlendFactor = .zero;c.destinationAlphaBlendFactor = .one}}
            guard let state=try? device.makeRenderPipelineState(descriptor:p) else{return nil};pipelines.append(state)
        }
        for i in 0..<2{let d=MTLDepthStencilDescriptor();d.depthCompareFunction=i==0 ? .always:.less;d.isDepthWriteEnabled=i==1;guard let state=device.makeDepthStencilState(descriptor:d) else{return nil};depths.append(state)}
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:512,height:512,mipmapped:true);td.usage=[.shaderRead];td.storageMode = .shared
        guard let texture=device.makeTexture(descriptor:td),let gridBuffer=buffer(grid),let indexBuffer=buffer(indices),let command=queue.makeCommandBuffer(),let blit=command.makeBlitCommandEncoder() else{return nil}
        noise.withUnsafeBytes{raw in if let base=raw.baseAddress{texture.replace(region:MTLRegionMake2D(0,0,512,512),mipmapLevel:0,withBytes:base,bytesPerRow:512*4)}};blit.generateMipmaps(for:texture);blit.endEncoding();command.commit()
        self.name=name;self.device=device;self.queue=queue;self.proof=proof;self.context=context;self.states=pipelines;self.depths=depths;self.texture=texture;self.grid=gridBuffer;self.indices=indexBuffer;self.indexCount=proof.indices;super.init()
    }
    func prepareCoast()->Bool {
        guard name=="beach" else{ready=true;return true};guard dist.isFinite,dist>=0,dist<=17280 else{ready=false;return false}
        let n=Int(floor(dist/21));if ready && n==group{return true};ready=false;group=n
        for i in n-1...n+5 where groups[i]==nil {
            guard let json=context.objectForKeyedSubscript("coast")?.call(withArguments:[i])?.toString(),context.exception==nil,let data=json.data(using:.utf8),data.count<16_000_000,let segment=try? JSONDecoder().decode(Coast.self,from:data),segment.count>0,segment.count<250000,segment.count%3==0,segment.patches>0,segment.patches%3==0,segment.distant>0,segment.distant<=segment.count,let flora=Data(base64Encoded:segment.flora),let shade=Data(base64Encoded:segment.shade),flora.count==segment.count*28,shade.count==segment.patches*20 else{return false}
            if let proof=proof.samples[String(i)]{guard proof.count==segment.count,proof.patches==segment.patches,proof.distant==segment.distant,TVGuidedPayload.digest(flora)==proof.floraSHA,TVGuidedPayload.digest(shade)==proof.shadeSHA else{return false}}
            func buffer(_ data:Data)->MTLBuffer?{data.withUnsafeBytes{(raw:UnsafeRawBufferPointer)->MTLBuffer? in guard let base=raw.baseAddress else{return nil};return device.makeBuffer(bytes:base,length:data.count,options:.storageModeShared)}}
            guard let a=buffer(flora),let b=buffer(shade) else{return false};groups[i]=Segment(flora:a,shade:b,distant:segment.distant,count:segment.count,patches:segment.patches)
        }
        groups=groups.filter{$0.key>=n-1 && $0.key<=n+5};ready=true;return true
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func draw(in view:MTKView){
        guard ready,let drawable=view.currentDrawable,let desc=view.currentRenderPassDescriptor,let command=queue.makeCommandBuffer(),let encoder=command.makeRenderCommandEncoder(descriptor:desc) else{return}
        let walk=name=="beach",a=Float(max(1,view.drawableSize.width)/max(1,view.drawableSize.height)),f=min(1.02,0.536*pow(max(1,1.32/a),0.6)),y=heading+(walk ? -0.023:-Double.pi*0.5),p=pitch-(walk ? 0.131:0.103),sun=walk ? -0.265:-1.70
        uniforms[0]=SIMD4(Float(walk ? 0.923+sway:3.3),Float(1.595+bob),Float(dist+(walk ? 0:sway)),0)
        uniforms[1]=SIMD4(Float(sin(y)*cos(p)),Float(sin(p)),Float(cos(y)*cos(p)),0);uniforms[2]=SIMD4(Float(cos(y)),0,Float(-sin(y)),0)
        uniforms[3]=SIMD4(Float(-sin(y)*sin(p)),Float(cos(p)),Float(-cos(y)*sin(p)),0);uniforms[4]=SIMD4(Float(sin(sun)*cos(0.129)),Float(sin(0.129)),Float(cos(sun)*cos(0.129)),0)
        uniforms[5]=SIMD4(tint.x,tint.y,tint.z,0);uniforms[6]=SIMD4(a*f,f,Float(flowTime),energy)
        encoder.setCullMode(.none);encoder.setVertexTexture(texture,index:0);encoder.setFragmentTexture(texture,index:0)
        uniforms.withUnsafeBufferPointer{v in guard let base=v.baseAddress else{return};let bytes=v.count*MemoryLayout<SIMD4<Float>>.stride;encoder.setFragmentBytes(base,length:bytes,index:0);encoder.setVertexBytes(base,length:bytes,index:1)
            encoder.setRenderPipelineState(states[0]);encoder.setDepthStencilState(depths[0]);encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
            encoder.setRenderPipelineState(states[1]);encoder.setDepthStencilState(depths[1]);encoder.setVertexBuffer(grid,offset:0,index:0);encoder.drawIndexedPrimitives(type:.triangle,indexCount:indexCount,indexType:.uint16,indexBuffer:indices,indexBufferOffset:0)
            if walk {
                encoder.setRenderPipelineState(states[2]);encoder.setDepthStencilState(depths[0]);for i in group-1...group+2{if let g=groups[i]{encoder.setVertexBuffer(g.shade,offset:0,index:0);encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:g.patches)}}
                encoder.setRenderPipelineState(states[3]);encoder.setDepthStencilState(depths[1]);for i in group-1...group+5{if let g=groups[i]{encoder.setVertexBuffer(g.flora,offset:0,index:0);encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:i>group+3 ? g.distant:g.count)}}
            }
        };encoder.endEncoding();command.present(drawable);command.commit()
    }
}
private struct TVGuidedSeaSurface:UIViewRepresentable {
    let renderer:TVGuidedSeaRenderer;let seconds:Double;let distance:Double;let yaw:Double;let pitch:Double;let sway:Bool;let light:String;let tint:String;let failure:()->Void
    var quality:String="normal"
    private final class SizedView:MTKView{var cap:CGFloat=280000;override func layoutSubviews(){super.layoutSubviews();let w=max(1,bounds.width),h=max(1,bounds.height),scale=min(1,sqrt(cap/(w*h)),2400/max(w,h));drawableSize=CGSize(width:max(1,(w*scale).rounded()),height:max(1,(h*scale).rounded()));setNeedsDisplay()}}
    func makeUIView(context:Context)->MTKView{let v=SizedView(frame:.zero,device:renderer.device);v.delegate=renderer;v.colorPixelFormat = .bgra8Unorm;v.depthStencilPixelFormat = .depth32Float;v.clearDepth=1;v.isPaused=true;v.enableSetNeedsDisplay=true;v.isUserInteractionEnabled=false;v.autoResizeDrawable=false;v.cap=TVPathsQuality.cap(quality);return v}
    func updateUIView(_ view:MTKView,context:Context){
        if let v=view as? SizedView,v.cap != TVPathsQuality.cap(quality){v.cap=TVPathsQuality.cap(quality);v.setNeedsLayout()}
        let walk=renderer.name=="beach",d=distance.isFinite && walk ? max(0,distance):0,hex=UInt32(tint.dropFirst(),radix:16) ?? 0x76d9ff;renderer.heading=min(0.55,max(-0.55,yaw));renderer.pitch=min(0.30,max(-0.30,pitch));renderer.dist=d;renderer.flowTime=seconds.isFinite ? max(0,seconds):0;renderer.sway=walk && sway ? 0.019*sin(d*4.5):0;renderer.bob=walk && sway ? 0.011*sin(d*9):0
        renderer.tint=SIMD3(Float((hex>>16)&255)/255,Float((hex>>8)&255)/255,Float(hex&255)/255);renderer.energy=light=="natural" || light=="rainbow" ? 0:1
        guard renderer.prepareCoast() else{DispatchQueue.main.async{failure()};return};TVPathsQuality.present(view)
    }
}
/// Replay every original botanical paint operation, in order, in native
/// CoreGraphics. Same 1536-pixel atlas / seeded plant shapes, no alternate art.
private enum TVWoodsAtlas {
    static func texture(_ data:Data,operations:Int,device:MTLDevice,queue:MTLCommandQueue)->MTLTexture?{
        let n=1536,bpr=n*4
        guard let rows=(try? JSONSerialization.jsonObject(with:data)) as? [[Any]],rows.count==operations,rows.count<300000,let colorSpace=CGColorSpace(name:CGColorSpace.sRGB),let ctx=CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:bpr,space:colorSpace,bitmapInfo:CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue) else{return nil}
        ctx.clear(CGRect(x:0,y:0,width:n,height:n));ctx.translateBy(x:0,y:CGFloat(n));ctx.scaleBy(x:1,y:-1)
        var saved=0
        func color(_ s:String)->CGColor?{guard s.count==7,s.first=="#",let v=UInt32(s.dropFirst(),radix:16) else{return nil};return CGColor(red:CGFloat((v>>16)&255)/255,green:CGFloat((v>>8)&255)/255,blue:CGFloat(v&255)/255,alpha:1)}
        for row in rows {
            guard let op=row.first as? String else{return nil}
            let nums=row.dropFirst().compactMap{($0 as? NSNumber)?.doubleValue};guard nums.allSatisfy({$0.isFinite}) else{return nil}
            switch op {
            case "fillStyle","strokeStyle":guard row.count==2,let s=row[1] as? String,let c=color(s) else{return nil};if op=="fillStyle"{ctx.setFillColor(c)}else{ctx.setStrokeColor(c)}
            case "lineWidth":guard nums.count==1,nums[0]>0 else{return nil};ctx.setLineWidth(nums[0])
            case "save":ctx.saveGState();saved+=1
            case "restore":guard saved>0 else{return nil};ctx.restoreGState();saved-=1
            case "translate":guard nums.count==2 else{return nil};ctx.translateBy(x:nums[0],y:nums[1])
            case "scale":guard nums.count==2 else{return nil};ctx.scaleBy(x:nums[0],y:nums[1])
            case "beginPath":ctx.beginPath()
            case "moveTo":guard nums.count==2 else{return nil};ctx.move(to:CGPoint(x:nums[0],y:nums[1]))
            case "lineTo":guard nums.count==2 else{return nil};ctx.addLine(to:CGPoint(x:nums[0],y:nums[1]))
            case "quadraticCurveTo":guard nums.count==4 else{return nil};ctx.addQuadCurve(to:CGPoint(x:nums[2],y:nums[3]),control:CGPoint(x:nums[0],y:nums[1]))
            case "rect":guard nums.count==4 else{return nil};ctx.addRect(CGRect(x:nums[0],y:nums[1],width:nums[2],height:nums[3]))
            case "ellipse":guard nums.count==7,nums[2]>0,nums[3]>0 else{return nil};let path=CGMutablePath();let transform=CGAffineTransform(translationX:nums[0],y:nums[1]).rotated(by:nums[4]).scaledBy(x:nums[2],y:nums[3]);path.addArc(center:.zero,radius:1,startAngle:nums[5],endAngle:nums[6],clockwise:false,transform:transform);ctx.addPath(path)
            case "clip":ctx.clip()
            case "fill":ctx.fillPath()
            case "stroke":ctx.strokePath()
            default:return nil
            }
        }
        guard saved==0,let raw=ctx.data else{return nil}
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:n,height:n,mipmapped:true);d.usage=[.shaderRead];d.storageMode = .shared
        guard let texture=device.makeTexture(descriptor:d),let command=queue.makeCommandBuffer(),let blit=command.makeBlitCommandEncoder() else{return nil}
        texture.replace(region:MTLRegionMake2D(0,0,n,n),mipmapLevel:0,withBytes:raw,bytesPerRow:bpr);blit.generateMipmaps(for:texture);blit.endEncoding();command.commit();return texture
    }
}
private final class TVGuidedWoodsRenderer:NSObject,MTKViewDelegate {
    let name:String;let device:MTLDevice;let queue:MTLCommandQueue;let states:[MTLRenderPipelineState];let depths:[MTLDepthStencilState];let noise:MTLTexture;let atlas:MTLTexture;let layers:[(MTLBuffer,TVGuidedPayload.Woods.Layer)];let samples:Int
    var uniforms=Array(repeating:SIMD4<Float>(0,0,0,0),count:5),heading=0.0,pitch=0.0,flowTime=0.0,dist=0.0,sway=0.0,bob=0.0,tint=SIMD3<Float>(0,0,0),energy:Float=0
    init?(name:String,shader:String,atlas:Data,operations:Int,noise:Data,layers:[(Data,TVGuidedPayload.Woods.Layer)]){
        guard noise.count==512*512*4,layers.count==3,let device=MTLCreateSystemDefaultDevice(),let queue=device.makeCommandQueue(),let library=try? device.makeLibrary(source:shader,options:nil) else{return nil}
        let samples=device.supportsTextureSampleCount(4) ? 4:1
        var states=[MTLRenderPipelineState](),depths=[MTLDepthStencilState](),buffers=[(MTLBuffer,TVGuidedPayload.Woods.Layer)]()
        for (i,pair) in [("woodsQuad","woodsHorizon"),("woodsSurfaceVertex","woodsSurfaceFragment"),("woodsMoteVertex","woodsMoteFragment"),("woodsQuad","woodsGlow")].enumerated(){
            guard let v=library.makeFunction(name:pair.0),let f=library.makeFunction(name:pair.1) else{return nil}
            let p=MTLRenderPipelineDescriptor();p.vertexFunction=v;p.fragmentFunction=f;p.depthAttachmentPixelFormat = .depth32Float;p.rasterSampleCount=samples;p.isAlphaToCoverageEnabled=i==1 && samples>1
            if let c=p.colorAttachments[0]{c.pixelFormat = .bgra8Unorm;if i>=2{c.isBlendingEnabled=true;c.sourceRGBBlendFactor = .one;c.destinationRGBBlendFactor = .one;c.sourceAlphaBlendFactor = .one;c.destinationAlphaBlendFactor = .one}}
            guard let state=try? device.makeRenderPipelineState(descriptor:p) else{return nil};states.append(state)
        }
        for i in 0..<3{let d=MTLDepthStencilDescriptor();d.depthCompareFunction=i==0 ? .always:.less;d.isDepthWriteEnabled=i==1;guard let state=device.makeDepthStencilState(descriptor:d) else{return nil};depths.append(state)}
        for (bytes,row) in layers{guard let buffer=bytes.withUnsafeBytes({(raw:UnsafeRawBufferPointer)->MTLBuffer? in guard let base=raw.baseAddress else{return nil};return device.makeBuffer(bytes:base,length:bytes.count,options:.storageModeShared)}) else{return nil};buffers.append((buffer,row))}
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:512,height:512,mipmapped:true);td.usage=[.shaderRead];td.storageMode = .shared
        guard let field=device.makeTexture(descriptor:td),let command=queue.makeCommandBuffer(),let blit=command.makeBlitCommandEncoder(),let plants=TVWoodsAtlas.texture(atlas,operations:operations,device:device,queue:queue) else{return nil}
        noise.withUnsafeBytes{raw in if let base=raw.baseAddress{field.replace(region:MTLRegionMake2D(0,0,512,512),mipmapLevel:0,withBytes:base,bytesPerRow:512*4)}};blit.generateMipmaps(for:field);blit.endEncoding();command.commit()
        self.name=name;self.device=device;self.queue=queue;self.states=states;self.depths=depths;self.noise=field;self.atlas=plants;self.layers=buffers;self.samples=samples;super.init()
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize){}
    func draw(in view:MTKView){
        guard let drawable=view.currentDrawable,let desc=view.currentRenderPassDescriptor,let command=queue.makeCommandBuffer(),let encoder=command.makeRenderCommandEncoder(descriptor:desc) else{return}
        let a=Double(max(1,view.drawableSize.width)/max(1,view.drawableSize.height)),f=min(1.715,max(0.84,1.37*sqrt(a/1.27))),z=dist.truncatingRemainder(dividingBy:192),wave=2*Double.pi/192
        func center(_ z:Double)->Double{4.5*sin(wave*z*2)+1.44*sin(wave*z*5+0.5)+0.58*sin(wave*z*9+2.8)}
        func grade(_ z:Double)->Double{0.59*sin(wave*z*3+0.5)+0.89*cos(wave*z)}
        let y=heading+atan((center(z+7)-center(z-1))/8),p=pitch-0.104+atan((grade(z+4)-grade(z-1))/5),meadow=name=="meadow"
        uniforms[0]=SIMD4(meadow ? 1:0,Float(flowTime),Float(a),Float(f));uniforms[1]=SIMD4(energy,samples>1 ? 0.06:0.56,0,0)
        uniforms[2]=SIMD4(Float(center(z)+sway),Float(grade(z)+1.56+bob),Float(z),0);uniforms[3]=SIMD4(tint.x,tint.y,tint.z,Float(view.drawableSize.height));uniforms[4]=SIMD4(Float(sin(y)),Float(cos(y)),Float(sin(p)),Float(cos(p)))
        func bind(){uniforms.withUnsafeBufferPointer{u in if let base=u.baseAddress{let n=u.count*MemoryLayout<SIMD4<Float>>.stride;encoder.setVertexBytes(base,length:n,index:1);encoder.setFragmentBytes(base,length:n,index:0)}}}
        encoder.setCullMode(.none);encoder.setFragmentTexture(noise,index:0);encoder.setFragmentTexture(atlas,index:1)
        bind();encoder.setRenderPipelineState(states[0]);encoder.setDepthStencilState(depths[0]);encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        encoder.setRenderPipelineState(states[1]);encoder.setDepthStencilState(depths[1]);let limit=abs(y)+atan(a/(f*cos(p)-abs(sin(p)))),behind=limit>=Double.pi/2 ? sin(min(Double.pi/2,limit-Double.pi/2)):0
        for (buffer,row) in layers{encoder.setVertexBuffer(buffer,offset:0,index:0);for offset in [-192.0,0,192]{let start=max(0,Int(floor((z-offset-max(row.near,4+row.range*behind))/4))),end=min(48,Int(ceil((z-offset+row.range)/4)));if end<=start{continue};uniforms[1].z=Float(offset);uniforms[1].w=Float(row.range);bind();encoder.drawPrimitives(type:.triangle,vertexStart:row.offsets[start],vertexCount:row.offsets[end]-row.offsets[start])}}
        bind();encoder.setRenderPipelineState(states[2]);encoder.setDepthStencilState(depths[2]);encoder.drawPrimitives(type:.point,vertexStart:0,vertexCount:meadow ? 960:1430)
        encoder.setRenderPipelineState(states[3]);encoder.setDepthStencilState(depths[0]);encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3);encoder.endEncoding();command.present(drawable);command.commit()
    }
}
private struct TVGuidedWoodsSurface:UIViewRepresentable {
    let renderer:TVGuidedWoodsRenderer;let seconds:Double;let distance:Double;let yaw:Double;let pitch:Double;let sway:Bool;let light:String;let tint:String
    var quality:String="normal"
    private final class SizedView:MTKView{var cap:CGFloat=280000;override func layoutSubviews(){super.layoutSubviews();let w=max(1,bounds.width),h=max(1,bounds.height),scale=min(1,sqrt(cap/(w*h)),2400/max(w,h));drawableSize=CGSize(width:max(1,(w*scale).rounded()),height:max(1,(h*scale).rounded()));setNeedsDisplay()}}
    func makeUIView(context:Context)->MTKView{let v=SizedView(frame:.zero,device:renderer.device);v.delegate=renderer;v.colorPixelFormat = .bgra8Unorm;v.depthStencilPixelFormat = .depth32Float;v.sampleCount=renderer.samples;v.clearDepth=1;v.isPaused=true;v.enableSetNeedsDisplay=true;v.isUserInteractionEnabled=false;v.autoResizeDrawable=false;v.cap=TVPathsQuality.cap(quality);return v}
    func updateUIView(_ view:MTKView,context:Context){
        if let v=view as? SizedView,v.cap != TVPathsQuality.cap(quality){v.cap=TVPathsQuality.cap(quality);v.setNeedsLayout()}
        let d=distance.isFinite ? max(0,distance):0,hex=UInt32(tint.dropFirst(),radix:16) ?? 0x76d9ff;renderer.heading=min(0.55,max(-0.55,yaw));renderer.pitch=min(0.30,max(-0.30,pitch));renderer.dist=d;renderer.flowTime=seconds.isFinite ? max(0,seconds):0;renderer.sway=sway ? 0.019*sin(d*4.5):0;renderer.bob=sway ? 0.011*sin(d*9):0
        renderer.tint=SIMD3(Float((hex>>16)&255)/255,Float((hex>>8)&255)/255,Float(hex&255)/255);renderer.energy=light=="natural" || light=="rainbow" ? 0:1;TVPathsQuality.present(view)
    }
}
/// Shared exact eight-scene native host. Renderer identity follows scene only;
/// light and source flow/clock changes update the existing scene.
@MainActor
struct TVPathsSceneHost:View {
    private enum Renderer {case aurora(TVGuidedAuroraRenderer),falls(TVGuidedFallsRenderer),sea(TVGuidedSeaRenderer),woods(TVGuidedWoodsRenderer)}
    let payload:TVGuidedPayload;let root:URL;let recipe:TVPathsRecipe;let slot:String;let seconds:Double;let distance:Double;let yaw:Double;let pitch:Double;let sway:Bool;let quality:String;let unavailable:String
    @State private var renderer:Renderer?;@State private var failed=false
    private func prepare(){
        failed=false;renderer=nil;guard let noise=payload.pathsNoise(root:root) else{failed=true;return}
        switch recipe.scene {
        case "aurora":if let r=TVGuidedAuroraRenderer(noise:noise){renderer = .aurora(r)}
        case "cave","passage","falls":if let shader=payload.fallsShader(root:root),let layers=payload.fallsLayers(recipe.scene,root:root),let r=TVGuidedFallsRenderer(name:recipe.scene,shader:shader,noise:noise,layers:layers){renderer = .falls(r)}
        case "surf","beach":if let shader=payload.seaFile("Paths-Sea.metal",root:root),let script=payload.seaFile("Paths-Coast.js",root:root),let grid=payload.seaFile("Paths-SeaGrid.bin",root:root),let indices=payload.seaFile("Paths-SeaIndex.bin",root:root),let r=TVGuidedSeaRenderer(name:recipe.scene,noise:noise,shader:shader,script:script,grid:grid,indices:indices,proof:payload.sea){renderer = .sea(r)}
        case "forest","meadow":if let shader=payload.woodsShader(root:root),let atlas=payload.woodsAtlas(root:root),let layers=payload.woodsLayers(recipe.scene,root:root),let r=TVGuidedWoodsRenderer(name:recipe.scene,shader:shader,atlas:atlas,operations:payload.woods.atlas.operations,noise:noise,layers:layers){renderer = .woods(r)}
        default:break
        };failed=renderer==nil
    }
    var body:some View {
        let (light,tint)=recipe.resolvedLight(slot,guide:payload.paths.guide)
        Group {
            if failed {Text(unavailable)}
            else if let renderer {
                switch renderer {
                case .aurora(let r):TVGuidedAuroraSurface(renderer:r,seconds:seconds,yaw:yaw,pitch:pitch,light:light,tint:tint,quality:quality).id(ObjectIdentifier(r))
                case .falls(let r):TVGuidedFallsSurface(renderer:r,seconds:seconds,distance:distance,yaw:yaw,pitch:pitch,sway:sway,light:light,tint:tint,quality:quality).id(ObjectIdentifier(r))
                case .sea(let r):TVGuidedSeaSurface(renderer:r,seconds:seconds,distance:distance,yaw:yaw,pitch:pitch,sway:sway,light:light,tint:tint,failure:{failed=true},quality:quality).id(ObjectIdentifier(r))
                case .woods(let r):TVGuidedWoodsSurface(renderer:r,seconds:seconds,distance:distance,yaw:yaw,pitch:pitch,sway:sway,light:light,tint:tint,quality:quality).id(ObjectIdentifier(r))
                }
            }else{ProgressView()}
        }.frame(maxWidth:.infinity,maxHeight:.infinity).onAppear{prepare()}.onChange(of:recipe.scene){_,_ in prepare()}
    }
}
/// Actual authoring and local preview of the source Paths private-v1 settings
/// map. Independent preview clock is never used as narration cue evidence.
@MainActor
private struct TVGuidedPathsStudio:View {
    let payload:TVGuidedPayload;let root:URL;let copy:TVContent;let reduced:Bool
    @ObservedObject var player:TVPlayback;@Binding var volume:Int;let visualActivity:(Bool)->Void;let close:()->Void
    @State private var audioPresented=false
    @AppStorage("ocftv.paths.map.private.v1") private var saved=""
    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var focus:String?
    @State private var map=TVPathsMap();@State private var clock=TVPathsPlanClock();@State private var wind=0.0;@State private var meters=0.0;@State private var lastTick:Double?
    @State private var yaw=0.0;@State private var pitch=0.0;@State private var edit=false;@State private var selector=0;@State private var editSlot="free";@State private var weightIndex=0;@State private var hexIndex=0;@State private var invalidStored=false
    private var now:Double{ProcessInfo.processInfo.systemUptime}
    private var staticMotion:Bool{reduced || map.reduced}
    private var slot:String{clock.slot()}
    private var recipe:TVPathsRecipe{map.view(slot)}
    private var selected:TVPathsRecipe{map.view(editSlot)}
    private var displayLight:String{recipe.resolvedLight(slot,guide:payload.paths.guide).0}
    private var identity:String{map.off(slot) ? "off":recipe.scene+":"+displayLight+(displayLight=="custom" ? ":"+recipe.hex:"")}
    private var lightChoices:[String]{["natural","follow","custom"]+(TVPathsRecipe.rainbowScenes.contains(selected.scene) ? ["rainbow"]:[])+["red","orange","gold","yellow","green","aqua","blue","indigo","violet","rose","white"]}
    private func label(_ key:String)->String{payload.paths.label(key,locale:copy.locale)}
    private func control(_ title:String,_ id:String,action:@escaping()->Void)->some View{Button(action:action){Text(title).font(.system(size:26,weight:.semibold)).lineLimit(2)}.buttonStyle(.bordered).focused($focus,equals:id).accessibilityIdentifier("pathsStudio-"+id)}
    private func mutate(_ f:(inout TVPathsMap)->Void){var next=map;f(&next);guard let encoded=next.encode(),TVPathsMap.decode(encoded)==next else{return};map=next;clock.change(next);if !invalidStored{saved=encoded}}
    private func assign(_ f:(inout TVPathsRecipe)->Void){var r=selected;f(&r);mutate{$0.assign(editSlot,r)}}
    private func step(_ dt:Double){let before=clock.cumulative,r=recipe;clock.advance(dt);let delta=max(0,clock.cumulative-before);if !staticMotion{wind+=delta*r.flow;if r.walking{meters+=delta*r.speed}}}
    private func refresh(){let t=now;if clock.running,let lastTick{step(max(0,t-lastTick))};lastTick=t}
    private func toggle(){refresh();if clock.running{clock.pause()}else{let before=clock.cumulative;clock.play();if clock.cumulative<before{wind=0;meters=0}};lastTick=now}
    private func seek(_ value:Double){clock.seek(value);wind=staticMotion ? 0:clock.cumulative*recipe.flow;meters=staticMotion ? 0:clock.cumulative*recipe.speed;lastTick=now}
    private func showEdit(){clock.pause();editSlot=slot;edit=true;focus="slot"}
    private func setHex(_ direction:Int){let digits=Array("0123456789abcdef");var hex=Array(selected.hex.lowercased().dropFirst());guard hex.count==6 else{return};let i=digits.firstIndex(of:hex[hexIndex]) ?? 0;hex[hexIndex]=digits[(i+direction+digits.count)%digits.count];assign{$0.hex="#"+String(hex);$0.light="custom"}}
    private func value(_ n:Double)->String{String(format:"%.2f",n)}
    var body:some View {
        if audioPresented {
            TVGuidedAudioPanel(payload:payload,copy:copy,player:player,volume:$volume,scene:"paths",close:{audioPresented=false})
        }else{
        VStack(alignment:.leading,spacing:16) {
            HStack{Text(label("title")).font(.system(size:42,weight:.bold));Spacer();control(label("audioSettings"),"audioSettings"){refresh();clock.pause();visualActivity(false);audioPresented=true};control(label("done"),"close",action:close)}
            if invalidStored {
                Text(label("failure")).font(.system(size:28));control(label("restart"),"resetBad"){invalidStored=false;map=TVPathsMap();clock=TVPathsPlanClock();saved=map.encode() ?? "";focus="mode"}
            }else if selector != 0 {
                HStack{Text(label(selector==1 ? "practice":"assignments")).font(.system(size:34));Spacer();control(label("done"),"selectorDone"){selector=0;focus=edit ? "slot":"mode"}}
                ScrollView {LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:15),count:5),spacing:16){ForEach(selector==1 ? TVPathsMap.modes:TVPathsMap.slots,id:\.self){id in control(label(id),"choice-"+id){if selector==1{mutate{$0.last=id};seek(0)}else{editSlot=id};selector=0;focus=edit ? "slot":"mode"}}}}.focusSection()
            }else if edit {
                HStack{Text(label("mapEditor")).font(.system(size:35));Spacer();control(label("done"),"finishEdit"){edit=false;focus="settings"}}
                Text(label("editSlotNote")).font(.system(size:24)).lineLimit(2)
                ScrollView {
                    VStack(alignment:.leading,spacing:22){
                        HStack{control(label("assignments")+": "+label(editSlot),"slot"){selector=2;focus="choice-"+editSlot};control(label("background")+": "+label(map.off(editSlot) ? "off":selected.scene),"scene"){let a=TVPathsRecipe.scenes;let i=a.firstIndex(of:selected.scene) ?? 0;mutate{$0.assign(editSlot,selected.changingScene(a[(i+1)%a.count]))}};control(label("off"),"off"){mutate{$0.setOff(editSlot)}};control(label("resetSlot"),"resetSlot"){mutate{$0.resetSlot(editSlot)}}}
                        HStack{control(label("pinPrep"),"pinPrep"){mutate{$0.prepPin=selected}};control(label("pinFocus"),"pinFocus"){mutate{$0.focusPin=selected}};control(label("unpin"),"unpin"){mutate{$0.clearPin(editSlot)}}}
                        HStack{Text(label("walking")+" "+value(selected.speed));control("−","speedDown"){assign{$0.speed=max(0,$0.speed-0.05)}};control("+","speedUp"){assign{$0.speed=min(1.6,$0.speed+0.05)}};Text(label("water")+" "+value(selected.flow));control("−","flowDown"){assign{$0.flow=max(0,$0.flow-0.05)}};control("+","flowUp"){assign{$0.flow=min(1.5,$0.flow+0.05)}}}
                        HStack{control(label("lighting")+": "+label(selected.light),"light"){let i=lightChoices.firstIndex(of:selected.light) ?? 0;assign{$0.light=lightChoices[(i+1)%lightChoices.count]}};Text(label("hex")+": "+selected.hex);control("←","hexPrevious"){hexIndex=(hexIndex+5)%6};Text("\(hexIndex+1)/6");control("→","hexNext"){hexIndex=(hexIndex+1)%6};control("−","hexDown"){setHex(-1)};control("+","hexUp"){setHex(1)}}
                        HStack{Text(label("duration")+": "+String(format:"%.1f",map.duration/60)+" "+label("minutes"));control("−15 s","durationDown"){mutate{$0.duration=max(15,$0.duration-15)}};control("+15 s","durationUp"){mutate{$0.duration=min(10800,$0.duration+15)}};control("+10 min","durationFast"){mutate{$0.duration=min(10800,$0.duration+600)}}}
                        HStack{control(label("loop")+(map.loop ? " ✓":""),"loop"){mutate{$0.loop.toggle()}};control(label("sway")+(map.sway ? " ✓":""),"sway"){mutate{$0.sway.toggle()}};control(label("reduce")+(map.reduced ? " ✓":""),"reduced"){mutate{$0.reduced.toggle()}};control(label("guide")+(map.guide ? " ✓":""),"guide"){mutate{$0.guide.toggle()}};control(label("quality")+": "+label(map.resolution),"quality"){let a=["eco","normal","high"];mutate{$0.resolution=a[((a.firstIndex(of:$0.resolution) ?? 1)+1)%a.count]}}}
                        HStack{control(label("timing")+": "+label(TVPathsMap.prepSlots[weightIndex]),"weightSlot"){weightIndex=(weightIndex+1)%6};Text("\(map.weights[weightIndex])");control("−","weightDown"){mutate{$0.weights[weightIndex]=max(1,$0.weights[weightIndex]-1)}};control("+","weightUp"){mutate{$0.weights[weightIndex]=min(999,$0.weights[weightIndex]+1)}};control(label("resetTiming"),"weightReset"){mutate{$0.weights=[10,15,30,20,15,10]}}}
                        Text(label("timingNote")).font(.system(size:24))
                        HStack{control(label("saved")+": "+label(map.foregroundChoice(editSlot)),"foreground"){let choices=["off","saved"]+TVPathsRecipe.scenes;let i=choices.firstIndex(of:map.foregroundChoice(editSlot)) ?? 0;mutate{$0.setForeground(editSlot,choices[(i+1)%choices.count])}};Text(label("overlayNote")).font(.system(size:24)).lineLimit(3)}
                    }.padding(12)
                }.focusSection()
            }else{
                ZStack {
                    if map.off(slot){Text(label("off")).frame(maxWidth:.infinity,maxHeight:.infinity).background(Color.black)}
                    else{TVPathsSceneHost(payload:payload,root:root,recipe:recipe,slot:slot,seconds:staticMotion ? 0:wind,distance:staticMotion ? 0:meters,yaw:yaw,pitch:pitch,sway:map.sway && !staticMotion && recipe.speed>0,quality:map.resolution,unavailable:label("failure")).id(identity).transition(.opacity)}
                }.animation(staticMotion ? nil:.easeInOut(duration:0.85),value:identity).frame(maxWidth:.infinity,maxHeight:.infinity).accessibilityIdentifier("pathsStudioSurface")
                if map.guide && !map.off(slot){Text(label(TVPathsMap.prepSlots.contains(slot) ? "cue."+slot:"hint."+recipe.scene)).font(.system(size:28)).accessibilityIdentifier("pathsStudioGuide")}
                HStack{Text(label("selfPaced")).font(.system(size:23)).lineLimit(2);Spacer();Text(label(slot)+" · "+label(recipe.scene)+" · \(Int(clock.position))/\(Int(map.duration)) s").font(.system(size:26)).accessibilityIdentifier("pathsStudioPosition")}
                HStack{control(label("practice")+": "+label(map.last),"mode"){clock.pause();selector=1;focus="choice-"+map.last};control(label("settings"),"settings",action:showEdit);control(label(clock.running ? "pause":"play"),"play",action:toggle);control(copy["back10"],"back10"){seek(clock.position-10)};control(copy["forward10"],"forward10"){seek(clock.position+10)};control(label("restart"),"restart"){seek(0)}}
                HStack{control("←","panLeft"){yaw=max(-0.55,yaw-0.1)};control("→","panRight"){yaw=min(0.55,yaw+0.1)};control("↑","panUp"){pitch=min(0.30,pitch+0.1)};control("↓","panDown"){pitch=max(-0.30,pitch-0.1)};control(label("recenter"),"center"){yaw=0;pitch=0}}
            }
        }.padding(.horizontal,76).padding(.vertical,35)
        // The same audio-panel replacement occurs in Paths. Prefer the mode
        // control on route reentry; keep normal navigation inside the view.
        .defaultFocus($focus, "mode", priority: .userInitiated)
        .onAppear{if !saved.isEmpty{if let restored=TVPathsMap.decode(saved){map=restored;clock.change(restored)}else{invalidStored=true}};lastTick=now;focus="mode";visualActivity(clock.running && !edit && selector==0)}
        .task{while !Task.isCancelled{refresh();do{try await Task.sleep(nanoseconds:clock.running ? 33_333_333:200_000_000)}catch{break}}}
        .onChange(of:clock.running){_,running in visualActivity(running && !edit && selector==0 && !audioPresented)}
        .onChange(of:edit){_,editing in visualActivity(clock.running && !editing && selector==0 && !audioPresented)}
        .onChange(of:selector){_,choice in visualActivity(clock.running && !edit && choice==0 && !audioPresented)}
        .onChange(of:scenePhase){_,phase in if phase == .background{refresh();clock.pause();visualActivity(false)}}
        .onDisappear{visualActivity(false)}
        .onExitCommand{if selector != 0{selector=0;focus=edit ? "slot":"mode"}else if edit{edit=false;focus="settings"}else{clock.pause();close()}}
        .onPlayPauseCommand{if !edit && selector==0{toggle()}}
        }
    }
}
/// Explicit independent source audio settings shared with the one app-owned
/// TVPlayback engine. Native composite playback is never split/reclassified.
@MainActor
struct TVGuidedAudioPanel:View {
    let payload:TVGuidedPayload;let copy:TVContent;@ObservedObject var player:TVPlayback;@Binding var volume:Int;let scene:String;let close:()->Void;let browseRecordings:(()->Void)?;let sessionSource:TVVisualAudioLocal?;let browseSources:(()->Void)?
    @AppStorage private var saved:String
    @State private var prefs=TVVisualAudioPreferences();@State private var sources=[TVVisualAudioLocal]();@State private var busy=false;@State private var failed=false;@State private var invalid=false
    @State private var bedDownload:Task<Void,Never>?;@State private var bedProgress:Int64=0;@State private var bedStatus:String?;@State private var bedActive:TVOfficialBedDescriptor?
    @AppStorage("ocftv.quickPlay.completeRecording") private var savedComplete=""
    @State private var completeKey="";@State private var transientKey:String?
    #if OCF_TV_MEGA_DEV
    @StateObject private var sessionTransfer=TVLocalTransfer()
    @State private var exporting=false;@State private var exportDone:UInt64=0;@State private var exportTotal:UInt64=0;@State private var exportJob:TVGuidedExportJob?;@State private var exportFailed=false
    @Environment(\.scenePhase) private var exportPhase
    #endif
    @State private var editingManaged:TVVisualAudioOffer?;@State private var draftTitle="";@State private var draftFocus:Int?;@State private var managedError=false
    @FocusState private var focus:String?
    init(payload:TVGuidedPayload,copy:TVContent,player:TVPlayback,volume:Binding<Int>,scene:String,close:@escaping()->Void,browseRecordings:(()->Void)?=nil,sessionSource:TVVisualAudioLocal?=nil,browseSources:(()->Void)?=nil){self.payload=payload;self.copy=copy;self.player=player;self._volume=volume;self.scene=scene;self.close=close;self.browseRecordings=browseRecordings;self.sessionSource=sessionSource;self.browseSources=browseSources;_saved=AppStorage(wrappedValue:"","ocftv.guided.visualAudio."+scene)}
    private func label(_ key:String)->String{payload.paths.label(key,locale:copy.locale)}
    private var ownedMix:Bool{player.guidedMixActive && player.guidedMixScene==scene}
    private var ownedRecording:Bool{scene=="quickPlay" && player.recordingActive && player.managedRecordingKey != nil}
    private var owned:Bool{ownedMix || ownedRecording}
    private var completeChoices:[TVVisualAudioLocal]{sources.filter{$0.offer.role=="completeRecording"}}
    private var selectedComplete:TVVisualAudioLocal?{completeChoices.first{$0.offer.key==completeKey}}
    private var completeMode:Bool{scene=="quickPlay" && !completeKey.isEmpty}
    private var completeLabel:String{["es":"Grabación completa","pt-BR":"Gravação completa","fr":"Enregistrement complet","zh-Hans":"完整录音"][copy.locale] ?? "Complete recording"}
    private func cycleComplete(){let choices=[""]+completeChoices.map{$0.offer.key};completeKey=choices[((choices.firstIndex(of:completeKey) ?? 0)+1)%choices.count];if completeKey != transientKey{savedComplete=completeKey}}
    private var heading:String{scene=="quickPlay" ? (["es":"Reproducción rápida","pt-BR":"Reprodução rápida","fr":"Lecture rapide","zh-Hans":"快速播放"][copy.locale] ?? "Quick Play"):label("audioSettings")}
    private var laneLabels:[String]{["es":["Fondo Focus","Narración","Ambiente","Volumen general"],"pt-BR":["Base Focus","Narração","Ambiente","Volume geral"],"fr":["Fond Focus","Narration","Ambiance","Volume général"],"zh-Hans":["Focus 音床","旁白","环境音","总音量"]][copy.locale] ?? ["Focus bed","Narration","Ambience","Overall volume"]}
    private var sourceUnavailable:String{["es":"No hay archivos locales verificados para este tipo","pt-BR":"Não há arquivos locais verificados para este tipo","fr":"Aucun fichier local vérifié pour ce type","zh-Hans":"此类型没有已验证的本地文件"][copy.locale] ?? "No verified local files for this source type"}
    private func control(_ title:String,_ id:String,action:@escaping()->Void)->some View{Button(action:action){Text(title).font(.system(size:28,weight:.semibold)).lineLimit(2)}.buttonStyle(.bordered).focused($focus,equals:id).accessibilityIdentifier("guidedAudio-"+id)}
    private var canSelect:Bool{!owned && !busy && bedDownload==nil && editingManaged==nil}
    private func persist(){if !invalid{var durable=prefs;for lane in 0..<3{if let transientKey,durable.key(lane)==transientKey{durable.setKey(lane,nil)}};if let json=durable.encode(){saved=json}}}
    private func refreshSources(){sources=TVVisualAudioLibrary.catalog(payload);if let source=sessionSource,!sources.contains(where:{$0.offer.key==source.offer.key}),TVVisualAudioLibrary.regular(source.url,bytes:source.offer.bytes){sources.append(source);transientKey=source.offer.key}}
    private func selection(_ lane:Int)->[TVVisualAudioOffer]{
        let local=sources.filter{$0.offer.lane==lane}.map(\.offer)
        let remote=lane==0 ? payload.visualAudio.filter{$0.origin=="official" && TVOfficialBedCatalog.resolve($0) != nil && !local.contains($0)}:[]
        return (local+remote).sorted{$0.displayTitle.localizedStandardCompare($1.displayTitle) == .orderedAscending}
    }
    private var selectedBed:TVOfficialBedDescriptor?{guard let key=prefs.bed,let offer=selection(0).first(where:{$0.key==key}) else{return nil};return TVOfficialBedCatalog.resolve(offer)}
    private var bedAvailable:Bool{guard let key=prefs.bed else{return true};return sources.contains{$0.offer.key==key && $0.offer.lane==0}}
    private var allAvailable:Bool{(0..<3).allSatisfy{lane in guard let key=prefs.key(lane) else{return true};return sources.contains{$0.offer.key==key && $0.offer.lane==lane}}}
    private func title(_ lane:Int)->String{guard let key=prefs.key(lane) else{return label("off")};return selection(lane).first{$0.key==key}?.displayTitle ?? TVVisualAudioLibrary.managedMetadata().first{$0.key==key}.map{$0.displayTitle+" · "+label("failure")} ?? label("failure")}
    private var unavailableSelection:Bool{completeMode ? selectedComplete==nil:!allAvailable}
    private var restoreLabel:String{["es":"Restaurar el audio exacto en Fuentes","pt-BR":"Restaurar o áudio exato em Fontes","fr":"Restaurer l’audio exact dans Sources","zh-Hans":"在音源中恢复确切音频"][copy.locale] ?? "Restore exact audio in Sources"}
    private func downloadBed(_ item:TVOfficialBedDescriptor){
        guard canSelect,let cache=TVOfficialBedCache.shared else{return}
        bedActive=item;bedProgress=0;bedStatus="recordingDownloading";focus="bedCancel"
        bedDownload=Task {
            do {
                try await cache.fetch(item){count in
                    if count==item.bytes || count % 1_048_576 < 65_536 { Task{@MainActor in if bedActive?.key==item.key{bedProgress=count}} }
                }
                bedStatus="recordingSaved"
            } catch {
                bedStatus=Task.isCancelled ? "recordingCancelled":((error as? TVRecordingError) == .capacity ? "recordingCapacity":"recordingFailed")
            }
            refreshSources();bedActive=nil;bedDownload=nil
            focus="bedDownload"
        }
    }
    private func selectedManaged(_ lane:Int)->TVVisualAudioOffer?{guard let key=prefs.key(lane) else{return nil};return selection(lane).first{$0.key==key && $0.origin=="managed" && $0.key != transientKey}}
    private var metadataCopy:[String]{["es":["Editar detalles","Título","Nivel Focus","Guardar","Cancelar"],"pt-BR":["Editar detalhes","Título","Nível Focus","Salvar","Cancelar"],"fr":["Modifier les détails","Titre","Niveau Focus","Enregistrer","Annuler"],"zh-Hans":["编辑详情","标题","Focus 等级","保存","取消"]][copy.locale] ?? ["Edit details","Title","Focus level","Save","Cancel"]}
    private func editManaged(_ item:TVVisualAudioOffer){guard canSelect else{return};editingManaged=item;draftTitle=item.title;draftFocus=item.focusLevel;managedError=false;focus="managedTitle"}
    private func closeManaged(){let lane=editingManaged?.lane;editingManaged=nil;managedError=false;focus=lane.map{"source-\($0)"} ?? "completeChoice"}
    private func saveManaged(){guard let item=editingManaged,!busy,let store=TVManagedAudioStore.shared else{return};busy=true
        Task{do{try await store.edit(key:item.key,title:draftTitle,focusLevel:draftFocus);refreshSources();busy=false;closeManaged()}catch{managedError=true;busy=false}}
    }
    private var managedEditor:some View{
        VStack(alignment:.leading,spacing:30){
            HStack{Text(metadataCopy[0]).font(.system(size:42,weight:.bold));Spacer();control(metadataCopy[4],"managedCancel",action:closeManaged).disabled(busy)}
            Text(metadataCopy[1]).font(.system(size:28))
            TextField(metadataCopy[1],text:$draftTitle).textFieldStyle(.plain).focused($focus,equals:"managedTitle").accessibilityIdentifier("guidedAudio-managedTitle")
            if editingManaged?.lane==0{HStack{Text(metadataCopy[2]);control("−","managedFocusDown"){if let value=draftFocus{draftFocus=value>1 ? value-1:nil}};Text(draftFocus.map{String($0)} ?? label("off"));control("+","managedFocusUp"){draftFocus=min(999,(draftFocus ?? 0)+1)};control(label("off"),"managedFocusClear"){draftFocus=nil}}}
            control(metadataCopy[3],"managedSave",action:saveManaged).disabled(busy || draftTitle.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            if managedError{Text(label("failure")).font(.system(size:25))}
            Spacer()
        }.padding(.horizontal,86).padding(.vertical,40)
    }
    private func removeBed(_ item:TVOfficialBedDescriptor){
        guard canSelect,let cache=TVOfficialBedCache.shared else{return};busy=true
        Task{do{try await cache.remove(item);bedStatus="recordingRemoved"}catch{bedStatus="recordingFailed"};refreshSources();busy=false;focus="bedDownload"}
    }
    private func cycle(_ lane:Int){let choices:[String?]=[nil]+selection(lane).map{Optional($0.key)};let index=choices.firstIndex(of:prefs.key(lane)) ?? 0;prefs.setKey(lane,choices[(index+1)%choices.count]);if lane==0{bedStatus=nil};persist()}
    private func gain(_ lane:Int,_ delta:Double){let next=min(1,max(0,prefs.gain(lane)+delta));if ownedMix,!player.setGuidedMixGain(lane,next,scene:scene){failed=true;return};prefs.setGain(lane,next);persist()}
    private func master(_ delta:Int){let old=Int((prefs.masterGain ?? Double(volume)/100)*100),next=min(100,max(0,old+delta));prefs.masterGain=Double(next)/100;if owned{volume=next;player.setVolume(next)};persist()}
    #if OCF_TV_MEGA_DEV
    private var exportLabel:String{["es":"Exportar sesión completa","pt-BR":"Exportar sessão completa","fr":"Exporter la session complète","zh-Hans":"导出完整会话"][copy.locale] ?? "Export full session"}
    private var shareRecordingLabel:String{["es":"Compartir grabación original","pt-BR":"Compartilhar gravação original","fr":"Partager l’enregistrement original","zh-Hans":"分享原始录音"][copy.locale] ?? "Share original recording"}
    private var cancelExportLabel:String{["es":"Cancelar exportación","pt-BR":"Cancelar exportação","fr":"Annuler l’exportation","zh-Hans":"取消导出"][copy.locale] ?? "Cancel export"}
    private var exportReadyLabel:String{["es":"Abre la dirección en otro dispositivo de tu red local durante cinco minutos.","pt-BR":"Abra o endereço em outro dispositivo da rede local em cinco minutos.","fr":"Ouvrez l’adresse sur un autre appareil de votre réseau local dans les cinq minutes.","zh-Hans":"请在五分钟内使用本地网络中的另一台设备打开地址。"][copy.locale] ?? "Open the address on another device on your local network within five minutes."}
    private func exportSession(){
        guard !player.active,!busy,!exporting,!sessionTransfer.busy else{return};exportFailed=false
        if completeMode,let item=selectedComplete{exporting=true;Task{let verified=await Task.detached(priority:.utility){TVVisualAudioLibrary.verifyComplete(item)}.value;exporting=false;guard verified != nil else{exportFailed=true;return};sessionTransfer.download(file:item.url,filename:"OCF-recording."+item.url.pathExtension){} };return}
        guard prefs.hasAudio,allAvailable,let base=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first,let coverURL=Bundle.main.url(forResource:"ocf-app-icon-full-1024",withExtension:"png") else{return}
        exporting=true;exportDone=0;exportTotal=0;let job=TVGuidedExportJob{done,total in Task{@MainActor in exportDone=done;exportTotal=total}};exportJob=job
        let local=sources,snapshot=prefs,master=snapshot.masterGain ?? Double(volume)/100,folder=base.appendingPathComponent("OCFSessionExport-"+UUID().uuidString,isDirectory:true)
        Task{do{try AppleSourceBookmarkStore.privateDirectory(folder);let result=try await Task.detached(priority:.utility){guard let verified=TVVisualAudioLibrary.verify(local,preferences:snapshot) else{throw TVRecordingError.checksum};return try job.render(mix:verified,prefs:snapshot,master:master,cover:Data(contentsOf:coverURL),output:folder)}.value;exporting=false;exportJob=nil;sessionTransfer.download(file:result.file,filename:"OCF-session.flac"){try? FileManager.default.removeItem(at:folder)}}catch{try? FileManager.default.removeItem(at:folder);exporting=false;exportJob=nil;exportFailed=true}}
    }
    private var exportControls:some View{VStack(alignment:.leading,spacing:10){
        if exporting{ProgressView(value:Double(exportDone),total:Double(max(1,exportTotal)));control(cancelExportLabel,"cancelExport"){exportJob?.cancel()}}
        else if sessionTransfer.busy{Text(exportReadyLabel).font(.system(size:22));Text(sessionTransfer.address).font(.system(size:22));if sessionTransfer.total>0{ProgressView(value:Double(sessionTransfer.done),total:Double(sessionTransfer.total))};control(cancelExportLabel,"stopExportTransfer"){sessionTransfer.stop()}}
        else{control(completeMode ? shareRecordingLabel:exportLabel,"export",action:exportSession).disabled(player.active || busy || (!completeMode && (!prefs.hasAudio || !allAvailable)) || (completeMode && selectedComplete==nil))}
        if exportFailed || sessionTransfer.failed{Text(label("failure")).font(.system(size:22))}
    }}
    #endif
    private func toggle(){
        if owned{if player.transport == .playing{player.pause()}else if player.transport == .paused{player.resume()};return}
        guard !player.active,!busy,bedDownload==nil,editingManaged==nil else{return}
        if completeMode {
            guard let item=selectedComplete else{return};busy=true;failed=false
            Task{let verified=await Task.detached(priority:.utility){TVVisualAudioLibrary.verifyComplete(item)}.value;guard let verified,!player.active else{failed=true;busy=false;return};if let master=prefs.masterGain{volume=Int((master*100).rounded())};failed = !player.startManagedRecording(verified,volume:volume);busy=false};return
        }
        guard prefs.hasAudio,allAvailable else{return};busy=true;failed=false
        let snapshot=prefs,local=sources,scene=scene,minimum=scene=="energyBar" ? 80.0:26.0
        Task {let verified=await Task.detached(priority:.utility){TVVisualAudioLibrary.verify(local,preferences:snapshot,minimum:minimum)}.value
            guard let verified,!player.active else{busy=false;failed=true;return}
            if let master=snapshot.masterGain{volume=Int((master*100).rounded())}
            failed = !player.startGuidedMix(verified,prefs:snapshot,scene:scene,volume:volume);busy=false
        }
    }
    var body:some View {
        Group{if editingManaged != nil {managedEditor}else{
        VStack(alignment:.leading,spacing:25){
            // Keep Done above the source and gain controls, not at the far
            // right of the screen: the native focus engine cannot cross an
            // otherwise empty header from the first audio row.
            HStack{Text(heading).font(.system(size:42,weight:.bold));control(label("done"),"close",action:close).disabled(bedDownload != nil || busy);if let browseRecordings{control(copy["browseRecordings"],"recordings",action:browseRecordings).disabled(bedDownload != nil || busy)};Spacer()}.focusSection()
            Text(label("chooseAudioNote")).font(.system(size:28)).lineLimit(3)
            if invalid{Text(label("failure"));control(label("restart"),"reset"){prefs=TVVisualAudioPreferences();invalid=false;persist()}}
            else{
                if scene=="quickPlay" && (!completeChoices.isEmpty || completeMode){HStack{Text(completeLabel);control(selectedComplete?.offer.displayTitle ?? TVVisualAudioLibrary.managedMetadata().first{$0.key==completeKey}.map{$0.displayTitle+" · "+label("failure")} ?? label("off"),"completeChoice",action:cycleComplete).disabled(!canSelect);if let item=selectedComplete,item.offer.key != transientKey{control(metadataCopy[0],"completeEdit"){editManaged(item.offer)}.disabled(!canSelect)}}}
                if !completeMode {ForEach(0..<3,id:\.self){lane in
                    HStack{Text(laneLabels[lane]).font(.system(size:32,weight:.semibold));control(title(lane),"source-\(lane)"){cycle(lane)}.disabled(!canSelect || selection(lane).isEmpty && prefs.key(lane)==nil);Text("\(Int((prefs.gain(lane)*100).rounded()))%").font(.system(size:27));control("−","gainDown-\(lane)"){gain(lane,-0.05)}.disabled(busy);control("+","gainUp-\(lane)"){gain(lane,0.05)}.disabled(busy);if selection(lane).isEmpty{Text(sourceUnavailable).font(.system(size:23)).lineLimit(2)};if let item=selectedManaged(lane){control(metadataCopy[0],"managedEdit-\(lane)"){editManaged(item)}.disabled(!canSelect)}}
                }
                if let item=selectedBed{
                    HStack{
                        if bedDownload != nil,let active=bedActive{
                            ProgressView(value:Double(bedProgress),total:Double(active.bytes)).frame(maxWidth:350)
                            Text("\(bedProgress/1_048_576)/\(active.bytes/1_048_576) MiB").font(.system(size:24))
                            control(copy["recordingCancel"],"bedCancel"){bedDownload?.cancel()}
                        }else{
                            control(copy[bedAvailable ? "recordingRemove":"recordingDownload"],"bedDownload"){if bedAvailable{removeBed(item)}else{downloadBed(item)}}.disabled(!canSelect)
                            if !bedAvailable {Text("\(item.bytes/1_048_576) MiB").font(.system(size:24));if let path=TVOfficialBedCache.defaultRoot?.appendingPathComponent(item.key+".part"),FileManager.default.fileExists(atPath:path.path){control(copy["recordingRemove"],"bedRemovePartial"){removeBed(item)}.disabled(!canSelect)}}
                        }
                        if let status=bedStatus{Text(copy[status]).font(.system(size:23)).lineLimit(2)}
                    }.focusSection()
                }
                }
                if unavailableSelection,let browseSources{control(restoreLabel,"restoreSource",action:browseSources).disabled(owned || busy || bedDownload != nil)}
                HStack{Text(laneLabels[3]);Text("\(Int(((prefs.masterGain ?? Double(volume)/100)*100).rounded()))%");control("−","masterDown"){master(-5)};control("+","masterUp"){master(5)};control(label("resetSlot"),"masterReset"){prefs.masterGain=nil;persist()}.disabled(owned)}
                if !completeMode{HStack{Text(label("duration")+": \(prefs.durationSeconds/60) "+label("minutes"));control("−","durationDown"){prefs.durationSeconds=max(60,prefs.durationSeconds-60);persist()}.disabled(!canSelect);control("+","durationUp"){prefs.durationSeconds=min(3600,prefs.durationSeconds+60);persist()}.disabled(!canSelect)}}
                HStack{control(label(owned ? (player.transport == .playing ? "pauseAudio":"resumeAudio"):"startAudio"),"play",action:toggle).disabled(busy || bedDownload != nil || !owned && (player.active || (completeMode ? selectedComplete==nil:!prefs.hasAudio || !allAvailable)));control(label("stopAudio"),"stop"){if owned{player.stop()}}.disabled(!owned);if busy{ProgressView()};if failed{Text(label("audioFailed"))};if owned{Text("\(Int(player.elapsed))/\(Int(ownedRecording ? player.recordingDuration:player.guidedMixDuration)) s").font(.system(size:27)).accessibilityIdentifier("guidedAudioClock")}}
            }
            #if OCF_TV_MEGA_DEV
            if scene=="quickPlay"{exportControls}
            #endif
            Spacer()
        }.padding(.horizontal,86).padding(.vertical,40)}}.onAppear{
            refreshSources()
            if !saved.isEmpty{if let p=TVVisualAudioPreferences.decode(saved){prefs=p}else{invalid=true}}
            completeKey=savedComplete
            if let selected=sessionSource,sources.contains(where:{$0.offer.key==selected.offer.key}){if selected.offer.role=="completeRecording"{completeKey=selected.offer.key}else if let lane=selected.offer.lane{completeKey="";prefs.setKey(lane,selected.offer.key)}}
            // Never request a disabled or hidden source as the initial native focus.
            if invalid{focus="reset"}
            else if completeMode && canSelect{focus="completeChoice"}
            else if !completeMode && canSelect && (!selection(0).isEmpty || prefs.key(0) != nil){focus="source-0"}
            else{focus="close"}
        }.onExitCommand{if !busy && bedDownload==nil{if editingManaged != nil{closeManaged()}else{close()}}}.onDisappear{bedDownload?.cancel()}.onPlayPauseCommand{toggle()}
        #if OCF_TV_MEGA_DEV
        .onChange(of:exportPhase){_,phase in if phase == .background{exportJob?.cancel();sessionTransfer.stop()}}.onDisappear{exportJob?.cancel();sessionTransfer.stop()}
        #endif
    }
}
#endif
