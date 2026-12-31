// SPDX-License-Identifier: Apache-2.0
// Compile with native/apple/GuidedVisualContract.swift on Apple (or Swift
// Foundation host). Native UI/renderer/file-picker proof is separate.
import Foundation

@main
struct GuidedVisualContractProbe {
    static func main() {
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
