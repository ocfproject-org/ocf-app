// SPDX-License-Identifier: Apache-2.0
// Portable-on-Apple host model proof for a staged *data-only* payload.
// Run only serially on an authorized Mac with native dependencies available.
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import Foundation

guard CommandLine.arguments.count == 2,
      let p = TVGuidedPayload.load(URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)) else { fatalError("Exact payload unavailable") }
precondition(p.cueRecords.count==60)
precondition(p.cueRecords.reduce(0){$0+$1.cues.count}==1161)
let record=p.cueRecords.first{ $0.assetId=="asset-615be1781932ec6b097e383660a8c465a2a02ff86719397728c767f2ef8b6375" }!
let first=record.cues.first{$0.scene=="energyBall" && $0.phase=="expand"}!
let middle=Double(first.startMs+first.endMs)/2000
let a=TVGuidedSample.at(record,elapsed:middle,reducedMotion:false)
precondition(a.scene == .energyBall && abs(a.extent-0.39)<0.001 && !a.rebalOverlay)
let b=TVGuidedSample.at(record,elapsed:middle,reducedMotion:true)
precondition(b.extent==0 && b.motionSeconds==0)
let hold=record.cues.first{$0.scene=="energyBall" && $0.phase=="circulate"}!
let h=TVGuidedSample.at(record,elapsed:Double(hold.startMs+hold.endMs)/2000,reducedMotion:false)
precondition(h.extent==1 && h.rebalOverlay)
precondition(TVGuidedSample.at(record,elapsed:middle,reducedMotion:false)==a) // backward seek
let box=record.cues.first{$0.scene=="conversionBox"}!
precondition(TVGuidedSample.at(record,elapsed:Double(box.startMs+box.endMs)/2000,reducedMotion:false).scene == .unsupported)
precondition(TVGuidedSample.at(record,elapsed:-1,reducedMotion:false) == .gap)
precondition(TVGuidedSample.at(record,elapsed:Double(record.durationMs)/1000,reducedMotion:false) == .gap)
print("Exact cue phase boundary, seek, reduced-motion and unsupported-scene model passed")
#endif
