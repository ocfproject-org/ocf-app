// SPDX-License-Identifier: Apache-2.0
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import SwiftUI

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
        if renderFailed { return local[13] }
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
                control(local[7]+": "+(selection==3 ? local[16] : local[10+selection]),7,"guidedPose"){poseChoice=(selection+1)%4}
                control(local[5],8,"guidedRotateLeft"){yaw -= .pi/12}
                control(local[6],9,"guidedRotateRight"){yaw += .pi/12}
                control(local[17],12,"guidedBoxChoose"){editingBox=true;focus=30}
                control(local[8],10,"guidedZoomOut"){zoom=max(0.75,zoom-0.15)}.disabled(zoom<=0.75)
                control(local[9],11,"guidedZoomIn"){zoom=min(1.9,zoom+0.15)}.disabled(zoom>=1.9)
            }
        }
        .padding(.horizontal,90).padding(.vertical,42)
        .onAppear { if engine==nil { engine=TVGuidedSceneEngine(payload:payload,root:root) };focus=0 }
        .onExitCommand { if editingBox {editingBox=false;focus=12} else {close()} }
        .onPlayPauseCommand { if !player.seeking { toggle() } }
    }
}
#endif
