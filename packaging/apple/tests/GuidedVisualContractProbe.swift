// SPDX-License-Identifier: Apache-2.0
// Compile with native/apple/GuidedVisualContract.swift on Apple (or Swift
// Foundation host). Native UI/renderer/file-picker proof is separate.
import Foundation

@main
struct GuidedVisualContractProbe {
    static func main() {
        // Exact production monotonic policy, synthetic time only. These are
        // not native WebKit pixels or elapsed host performance measurements.
        var detached = GuidedVisualLoadWindow(now: 100)
        precondition(detached.phase == .presentation && detached.deadline == 112)
        precondition(!detached.startNavigation(at: 101, rulesReady: false, attached: true, positiveBounds: true))
        precondition(!detached.startNavigation(at: 102, rulesReady: true, attached: false, positiveBounds: true))
        precondition(!detached.startNavigation(at: 103, rulesReady: true, attached: true, positiveBounds: false))
        precondition(!detached.acceptResponse(at: 104) && !detached.beginInitialization(at: 104))
        precondition(detached.deadline == 112 && detached.hardDeadline == 144)
        precondition(detached.startNavigation(at: 110, rulesReady: true, attached: true, positiveBounds: true))
        precondition(detached.deadline == 122 && detached.hardDeadline == 144)
        precondition(!detached.startNavigation(at: 111, rulesReady: true, attached: true, positiveBounds: true))
        precondition(detached.acceptResponse(at: 121) && detached.deadline == 144)
        precondition(detached.beginInitialization(at: 143) && detached.deadline == 144)
        precondition(!detached.acceptInitialization(at: 144))
        var absent = GuidedVisualLoadWindow(now: 100)
        precondition(absent.expired(at: 112) && absent.failureReason == "presentation-deadline")
        precondition(!absent.startNavigation(at: 112, rulesReady: true, attached: true, positiveBounds: true))
        var disposed = GuidedVisualLoadWindow(now: 100); disposed.stop()
        precondition(!disposed.startNavigation(at: 101, rulesReady: true, attached: true, positiveBounds: true))
        var noResponse = GuidedVisualLoadWindow(now: 100)
        precondition(noResponse.startNavigation(at: 100, rulesReady: true, attached: true, positiveBounds: true))
        precondition(!noResponse.expired(at: 111.99))
        precondition(noResponse.expired(at: 112) && noResponse.failureReason == "response-deadline")
        precondition(!noResponse.acceptResponse(at: 112) && noResponse.deadline == 112)
        var progress = GuidedVisualLoadWindow(now: 100)
        precondition(progress.startNavigation(at: 100, rulesReady: true, attached: true, positiveBounds: true))
        precondition(progress.acceptResponse(at: 111) && progress.deadline == 135)
        precondition(!progress.acceptResponse(at: 112) && progress.deadline == 135)
        precondition(!progress.expired(at: 134.99) && progress.expired(at: 135) && progress.failureReason == "finish-deadline")
        precondition(!progress.beginInitialization(at: 135))
        var ready = GuidedVisualLoadWindow(now: 100)
        precondition(ready.startNavigation(at: 100, rulesReady: true, attached: true, positiveBounds: true))
        precondition(ready.acceptResponse(at: 111) && ready.beginInitialization(at: 134))
        precondition(ready.deadline == 142 && ready.hardDeadline == 144)
        precondition(!ready.beginInitialization(at: 135) && ready.deadline == 142)
        precondition(!ready.acceptResponse(at: 136) && ready.deadline == 142)
        precondition(ready.acceptInitialization(at: 141) && !ready.active)
        precondition(!ready.acceptResponse(at: 141) && !ready.beginInitialization(at: 141))
        var stalled = GuidedVisualLoadWindow(now: 100)
        precondition(stalled.startNavigation(at: 100, rulesReady: true, attached: true, positiveBounds: true))
        precondition(stalled.acceptResponse(at: 111) && stalled.beginInitialization(at: 134))
        precondition(stalled.expired(at: 142) && stalled.failureReason == "initialization-deadline")
        precondition(!stalled.acceptInitialization(at: 142))
        var direct = GuidedVisualLoadWindow(now: 100)
        precondition(direct.startNavigation(at: 100, rulesReady: true, attached: true, positiveBounds: true))
        precondition(direct.beginInitialization(at: 105) && direct.deadline == 113)
        direct.stop()
        precondition(!direct.active && !direct.acceptResponse(at: 106) && !direct.acceptInitialization(at: 107))
        let C = GuidedVisualContract.self
        let appearance: [String: Any] = ["pose":"seated", "field":"sphere", "expansion":0.8, "chakra":"all", "system":"off", "labels":true, "overlay":false, "clockwise":false, "speed":1.2, "tint":"lilac", "quality":"balanced", "region":"all"]
        precondition(C.stillwater(C.canonical(appearance),frame:false) != nil)
        var wrong = appearance; wrong["expansion"] = true
        precondition(C.stillwater(C.canonical(wrong),frame:false) == nil)
        wrong = appearance; wrong["script"] = "not a permitted member"
        precondition(C.stillwater(C.canonical(wrong),frame:false) == nil)
        var frame: [String: Any] = ["position_ms":1700, "pose":"standing", "field":"rebal", "expansion":0.3, "overlay":false, "selected":"chakra-root", "system":"off", "labels":false, "region":"body-left-foot", "reducedMotion":true, "motion_ms":2000, "playing":false]
        frame["centers"] = C.chakras.sorted().map { ["id":$0,"strength":0.5,"color":"#123abc","elapsed_ms":100] as [String:Any] }
        precondition(C.stillwater(C.canonical(frame),frame:true) != nil)
        var invalidFrame = frame; invalidFrame["playing"] = 1
        precondition(C.stillwater(C.canonical(invalidFrame),frame:true) == nil)
        invalidFrame = frame; invalidFrame["centers"] = Array(repeating: (frame["centers"] as! [[String:Any]])[0], count: 7)
        precondition(C.stillwater(C.canonical(invalidFrame),frame:true) == nil)
        let recipe: [String:Any] = ["id":"falls", "speed":1, "flow":0.4, "light":"rainbow", "hex":"#abcdef"]
        let map: [String:Any] = ["version":1,"last":"focus.10","duration":1800,"loop":true,"sway":false,"reduced":false,"guide":true,"resolution":"normal","weights":[1,2,3,4,5,6],"pins":["prep":NSNull(),"focus":recipe],"views":["focus.10":recipe]]
        precondition(C.pathsMap(C.canonical(map)) != nil)
        var invalidMap=map; invalidMap["views"]=["focus.999":recipe]
        precondition(C.pathsMap(C.canonical(invalidMap)) == nil)
        let doc: [String:Any] = ["schema":"ocf-paths-private-v1", "map":map,"off":["focus.12"],"foreground":["focus.10":"saved"]]
        precondition(C.pathsDocument(C.canonical(doc)) != nil)
        var invalidDoc=doc; invalidDoc["off"]=["focus.12","focus.12"]
        precondition(C.pathsDocument(C.canonical(invalidDoc)) == nil)
        precondition(C.pathsFrame(["slot":"focus.10","seconds":23.0,"running":false]) != nil)
        precondition(C.pathsFrame(["slot":"focus.10","seconds":Double.nan,"running":false]) == nil)
        precondition(C.pathsFrame(["slot":"focus.10","seconds":23.0,"running":1]) == nil)
        let starts = [0.0,3,7,11,15,18,23,28,33,38,43,48,57,65,69,74]
        let timing: [String:Any] = ["duration":80.0,"starts":starts,"resets":[26.4,31.4,36.4,41.4,46.4]]
        precondition(C.lessonTiming(C.canonical(timing)) != nil)
        var invalidTiming = timing; invalidTiming["resets"]=[1,2,3,4,5]
        precondition(C.lessonTiming(C.canonical(invalidTiming)) == nil)
        let symbols = ["thought","concern","distraction","pain","physical","money","work","stress","fear","time","relationship","memory","expectations"]
        let catalog = symbols.map { ["id":$0,"label":$0,"color":"#123456"] }
        let design: [String:Any] = ["version":2,"paint":["shell":"#123456","metal":"#112233","inside":"#abcdef","grain":"wood","title":"Private sample"],"catalog":catalog,"chosen":[0,12]]
        let emptyPicture: (Any?,Int)->Bool = { value,_ in value == nil || value is NSNull }
        precondition(C.design(C.canonical(design), picture: emptyPicture) != nil)
        var invalidDesign = design; invalidDesign["chosen"]=[12,12]
        precondition(C.design(C.canonical(invalidDesign), picture: emptyPicture) == nil)
        invalidDesign = design; invalidDesign["paint"]=["shell":"#123456","metal":"#112233","inside":"#abcdef","grain":"custom","title":"No valid image"]
        precondition(C.design(C.canonical(invalidDesign), picture: emptyPicture) == nil)
        precondition(C.quote("plain\"\\\u{2028}line")?.contains("\\u2028") == true)
        print("GUIDED_APPLE_CONTRACT_PASS")
    }
}
