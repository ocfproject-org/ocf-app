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
precondition(TVGuidedSample.at(record,elapsed:Double(box.startMs+box.endMs)/2000,reducedMotion:false).scene == .conversionBox)
precondition(TVGuidedSample.at(record,elapsed:-1,reducedMotion:false) == .gap)
precondition(TVGuidedSample.at(record,elapsed:Double(record.durationMs)/1000,reducedMotion:false) == .gap)
let opening = TVGuidedBoxState.frame(phase:"open",progress:1,count:4,reduced:false)
precondition(opening.openness==1 && opening.progresses==[0,0,0,0])
let placement = TVGuidedBoxState.frame(phase:"place",progress:0.5,count:4,reduced:false)
precondition(placement.openness==1 && placement.progresses==[1,1,0,0])
let closed = TVGuidedBoxState.frame(phase:"close",progress:1,count:4,reduced:false)
precondition(closed.openness==0 && closed.progresses==[1,1,1,1])
for record in p.cueRecords {
    for cue in record.cues where cue.scene=="focusTen" || cue.scene=="resonantTuning" {
        let start=Double(cue.startMs)/1000,mid=Double(cue.startMs+cue.endMs)/2000,dur=Double(cue.endMs-cue.startMs)/1000
        let a=TVGuidedSample.at(record,elapsed:mid,reducedMotion:false),b=TVGuidedSample.at(record,elapsed:mid,reducedMotion:true)
        precondition(a.preparation && a.cueDuration==dur && b.motionSeconds==0 && b.extent==0.5)
        precondition(abs(a.motionSeconds-(cue.phase=="hold" ? dur : mid-start))<0.0001)
        precondition(abs(a.extent-(cue.phase=="hold" ? 1 : 0.5))<0.0001)
    }
}
let root=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
for name in ["stars","nebula","lightTunnel"]{let (_,field)=p.cosmic(name,root:root)!;precondition(field.dust.map{$0.points.count}==[1330,440,220] && field.stars.count==385)}
let layerCounts=["cave":[196608,6912,720],"passage":[211620,6912,720],"falls":[174720,6912,720]]
for (name,counts) in layerCounts{precondition(p.fallsLayers(name,root:root)?.map{$0.1}==counts)}
precondition(p.fallsShader(root:root)?.contains("fallsOpaque")==true)
precondition(p.sea.vertices==32319 && p.sea.indices==191760)
precondition(p.seaFile("Paths-SeaGrid.bin",root:root)?.count==32319*8)
precondition(p.seaFile("Paths-SeaIndex.bin",root:root)?.count==191760*2)
precondition(p.woods.atlas.operations==87743)
precondition(p.woodsLayers("forest",root:root)?.map{$0.1.vertices}==[77184,173088,148224])
precondition(p.woodsLayers("meadow",root:root)?.map{$0.1.vertices}==[75714,38880,169920])
var map=TVPathsMap();precondition(map.view("focus.21").scene=="aurora" && map.view("part.relaxation").scene=="surf")
map.assign("focus.21",TVPathsRecipe(scene:"falls",light:"rainbow"));map.focusPin=TVPathsRecipe(scene:"meadow");precondition(map.view("focus.21").scene=="meadow")
map.setOff("focus.21");precondition(map.focusPin==nil && map.off("focus.21"));map.setForeground("focus.21","saved");precondition(map.foregroundRecipe("focus.21")==nil)
map.setForeground("focus.21","aurora");precondition(map.foregroundRecipe("focus.21")?.scene=="aurora")
let encoded=map.encode()!;precondition(TVPathsMap.decode(encoded)==map)
precondition(TVPathsMap.decode(encoded.replacingOccurrences(of:"\"rainbow\"",with:"\"unsafe\""))==nil)
var plan=TVPathsPlanClock();map.last="journey";map.duration=700;map.loop=false;plan.change(map);plan.play();plan.advance(100);precondition(plan.slot()=="focus.16");plan.seek(699);precondition(plan.slot()=="focus.21");plan.advance(2);precondition(!plan.running && plan.position==700)
map.last="prep";map.duration=100;plan.change(map);plan.seek(10);precondition(plan.slot()=="part.preparation");plan.seek(25);precondition(plan.slot()=="part.relaxation")
for trace in p.relaxationRing.trace {
    let ring=TVRelaxationRing(phase:trace.phase,time:trace.time)
    precondition(abs(ring.reach-trace.reach)<0.0000001 && ring.sparkCount==trace.spiralSparks)
    if trace.phase=="relax-overview"{precondition(ring.depth==nil && trace.waveDepths.isEmpty)}else{for i in 0..<5{precondition(abs(ring.waveHeight(i)-trace.waveHeights[i])<0.0000001 && abs(ring.waveDepth(i)!-trace.waveDepths[i])<0.0000001)}}
}
for r in p.cueRecords{for c in r.cues where c.scene=="relaxation"{let mid=Double(c.startMs+c.endMs)/2000;let a=TVGuidedSample.at(r,elapsed:mid,reducedMotion:false),b=TVGuidedSample.at(r,elapsed:mid,reducedMotion:true);precondition(a.scene == .relaxation && a.regions.isEmpty && abs(a.motionSeconds-(mid-Double(c.startMs)/1000))<0.000001);precondition(b.motionSeconds==0 && b.regions.isEmpty && TVRelaxationRing(phase:b.phase,time:0).depth==TVRelaxationRing(phase:a.phase,time:a.motionSeconds).depth)}}
let jawTrack=p.cueRecords.first{$0.assetId=="asset-6f093329c04d5da66924438f083d7fe68ef4a1496ae0125c7e58e2a176426e7e"}!
let jaw=TVGuidedSample.at(jawTrack,elapsed:255,reducedMotion:false);precondition(jaw.phase=="relax-jaw-neck" && TVRelaxationRing(phase:jaw.phase,time:jaw.motionSeconds).depth==138)
var audio=TVVisualAudioPreferences();precondition(!audio.hasAudio && audio.bedGain==0.65 && audio.narrationGain==1 && audio.ambienceGain==0.25)
let rain=p.visualAudio.first{$0.origin=="bundledRain"}!;audio.ambience=rain.key;audio.masterGain=0.4;audio.durationSeconds=400
precondition(TVVisualAudioPreferences.decode(audio.encode()!)==audio)
precondition(TVVisualAudioPreferences.decode(audio.encode()!.replacingOccurrences(of:rain.key,with:"file:///arbitrary.flac"))==nil)
precondition(p.visualAudio.filter{$0.lane==0}.count==17 && p.visualAudio.filter{$0.lane==1}.isEmpty)
precondition(TVVisualAudioLibrary.verify([],preferences:audio)==nil)
// The official bed catalog is exact and role-separated from the composites.
let official = p.visualAudio.filter { $0.origin == "official" }
precondition(official.count == 17 && official.allSatisfy { TVOfficialBedCatalog.resolve($0)?.valid == true })
precondition(TVOfficialBedCatalog.resolve(rain) == nil)
let bed = official[0]
let changed = TVVisualAudioOffer(key:bed.key,title:bed.title,role:"narration",sha:bed.sha,bytes:bed.bytes,seconds:bed.seconds,origin:"official")
precondition(TVOfficialBedCatalog.resolve(changed) == nil)
// Synthetic data only, no audio decode, no official or external fetch.
let bytes = Data(repeating: 0x2b, count: 240_000)
let item = TVOfficialBedDescriptor(sha:tvRecordingSHA(bytes),bytes:Int64(bytes.count),seconds:20,tag:"focus-beds-0.3.0",filename:"ocf-focus-12-farfield.flac")
let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("ocf-tv-bed-test-"+UUID().uuidString,isDirectory:true)
try FileManager.default.createDirectory(at:scratch,withIntermediateDirectories:false)
defer { try? FileManager.default.removeItem(at:scratch) }
let target = scratch.appendingPathComponent(item.key), part = scratch.appendingPathComponent(item.key+".part")
let interrupted=TVOfficialBedCache(root:scratch,budget:500_000,transport:{ selected, file, offset, progress in
    precondition(selected.key==item.key && offset==0)
    try bytes.prefix(80_000).write(to:file);progress(80_000);throw CancellationError()
})
do{try await interrupted.fetch(item,progress:{_ in});fatalError("Cancelled bed promoted")}catch is CancellationError{}
let partial = try Data(contentsOf:part)
precondition(partial.count==80_000 && !FileManager.default.fileExists(atPath:target.path))
let cache = TVOfficialBedCache(root:scratch,budget:500_000,transport:{ selected, file, offset, progress in
    precondition(selected.key==item.key && offset==80_000)
    let handle=try FileHandle(forWritingTo:file);defer{try? handle.close()};try handle.seek(toOffset:UInt64(offset));try handle.write(contentsOf:bytes.dropFirst(Int(offset)));try handle.synchronize();progress(Int64(bytes.count))
})
try await cache.fetch(item,progress:{_ in})
let downloaded = try Data(contentsOf:target)
precondition(downloaded==bytes && !FileManager.default.fileExists(atPath:part.path))
// Cold cache hit cannot invoke a transport, even on a re-created actor.
let offline=TVOfficialBedCache(root:scratch,budget:500_000,transport:{_,_,_,_ in fatalError("Verified cold cache made a network request")})
try await offline.fetch(item,progress:{_ in})
try await offline.remove(item)
precondition(!FileManager.default.fileExists(atPath:target.path))
let corrupt=TVOfficialBedCache(root:scratch,budget:500_000,transport:{_,file,_,_ in try Data(repeating:0,count:bytes.count).write(to:file)})
do{try await corrupt.fetch(item,progress:{_ in});fatalError("Corrupt bed promoted")}catch TVRecordingError.checksum{}
precondition(!FileManager.default.fileExists(atPath:target.path) && !FileManager.default.fileExists(atPath:part.path))
let small=TVOfficialBedCache(root:scratch,budget:100,transport:{_,_,_,_ in fatalError("Over-budget cache made a network request")})
do{try await small.fetch(item,progress:{_ in});fatalError("Over-budget bed promoted")}catch TVRecordingError.capacity{}
try FileManager.default.createSymbolicLink(at:part,withDestinationURL:target)
do{try await offline.fetch(item,progress:{_ in});fatalError("Symlink accepted")}catch TVRecordingError.storage{}
print("PASS pinned beds, role separation, synthetic resume/corruption/capacity/symlink and offline cache")
// Managed source sink: no audio decoding or provider traffic, only test bytes.
let importRoot=scratch.appendingPathComponent("fixture-transfer",isDirectory:true)
let managedRoot=scratch.appendingPathComponent("managed-library",isDirectory:true)
try FileManager.default.createDirectory(at:importRoot,withIntermediateDirectories:false)
let importFile=importRoot.appendingPathComponent("local-fixture.flac")
try bytes.write(to:importFile)
let managed=TVManagedAudioStore(root:managedRoot)
let stored=try await managed.save(input:importFile,transferRoot:importRoot,title:"Private fixture",role:"signalBed",format:"flac",seconds:20,focusLevel:12)
precondition(stored.offer.focusLevel==12 && stored.offer.displayTitle=="Focus 12 · Private fixture" && stored.url.lastPathComponent==stored.offer.key)
let storedBytes=try Data(contentsOf:stored.url);precondition(storedBytes==bytes)
let registry=managedRoot.appendingPathComponent("library.json")
let registryText=try String(contentsOf:registry,encoding:.utf8)
precondition(!registryText.contains(importRoot.path) && !registryText.contains(importFile.lastPathComponent))
let duplicate=try await managed.save(input:importFile,transferRoot:importRoot,title:"Private fixture",role:"signalBed",format:"flac",seconds:20,focusLevel:12)
precondition(duplicate.offer.key==stored.offer.key)
let second=importRoot.appendingPathComponent("different.flac");try Data(repeating:0x55,count:240_000).write(to:second)
do{_ = try await managed.save(input:second,transferRoot:importRoot,title:"PRIVATE FIXTURE",role:"signalBed",format:"flac",seconds:20);fatalError("Duplicate title accepted")}catch TVRecordingError.identity{}
do{_ = try await managed.save(input:importFile,transferRoot:managedRoot,title:"Outside staging",role:"signalBed",format:"flac",seconds:20);fatalError("Non-provider path accepted")}catch TVRecordingError.identity{}
try await managed.edit(key:stored.offer.key,title:"Renamed fixture",focusLevel:15)
let edited=try String(contentsOf:registry,encoding:.utf8);precondition(edited.contains("Renamed fixture") && edited.contains("focusLevel"))
print("PASS app-owned managed audio sink, case-insensitive duplicate title, role and Focus metadata, staging boundary")
// Synthetic strings are syntax fixtures only: no provider or network opened.
let sampleLinks=TVSourceReview.parse("Description\nSynthetic folder\nhttps://mega.nz/folder/TEST0001#AAAAAAAAAAAAAAAAAAAAAA\nNeeds key https://mega.nz/folder/TEST0002\nhttps://mega.nz/#P!TESTONLY\nhttps://mega.nz/folder/TEST0001#AAAAAAAAAAAAAAAAAAAAAA\nhttps://mega.nz:443/folder/TEST0003#AAAAAAAAAAAAAAAAAAAAAA\nhttps://mega.nz.evil.invalid/folder/TEST0004#AAAAAAAAAAAAAAAAAAAAAA")
precondition(sampleLinks.count==3 && sampleLinks[0].label=="Synthetic folder" && sampleLinks[0].access == .embeddedKey && sampleLinks[1].access == .separateKey && sampleLinks[2].access == .password)
precondition(!sampleLinks[1].supplied && !sampleLinks[2].supplied && sampleLinks[0].supplied)
precondition(TVSourceReview.recognize("https://mega.nz/folder/TEST0001#AAAAAAAAAAAAAAAAAAAAAA?other") == nil)
print("PASS native reviewed-link syntax, labels and required access fields; no network")



for r in p.cueRecords{for c in r.cues where c.scene=="settle"{let mid=Double(c.startMs+c.endMs)/2000;let a=TVGuidedSample.at(r,elapsed:mid,reducedMotion:false),b=TVGuidedSample.at(r,elapsed:mid,reducedMotion:true);precondition(a.scene == .settle && b.scene == .settle && b.extent==1 && b.motionSeconds==0);precondition(abs(a.extent-TVGuidedBoxState.ease(a.motionSeconds/min(a.cueDuration*0.45,8)))<0.0000001)}}
precondition(TVGuidedDisplayRetention.holds(foreground:true,visible:true,active:true,playing:true))
for (f,v,a,r) in [(false,true,true,true),(true,false,true,true),(true,true,false,true),(true,true,true,false)]{precondition(!TVGuidedDisplayRetention.holds(foreground:f,visible:v,active:a,playing:r))}
for fixture in p.personalBox.contract.fixtures{
    let decoded=TVBoxDesign.decode(fixture.input,payload:p)
    if let expected=fixture.expected{guard let design=decoded else{fatalError("Synthetic source design rejected")};precondition(design.catalog.map{$0.id}==expected.ids && design.chosen==expected.chosen && design.catalog.last?.shape==expected.shape);precondition(TVBoxDesign.decode(design.encode()!,payload:p)==design)}else{precondition(decoded==nil)}
}
precondition(p.personalBox.template("future-template")?.id=="card")
precondition(p.personalBuffer(root:root)?.count==112400 && p.boxNoise(root:root)?.count==512*512*4)
// Exact frame membership even at source cue boundaries when double frame
// time is represented slightly below its ideal fractional millisecond.
for r in p.cueRecords {for c in r.cues where c.startMs>0 {let boundary=Double(c.startMs*48)/48000;precondition(r.atFrame(c.startMs*48)?.phase==c.phase);let a=TVGuidedSample.at(r,elapsed:boundary-0.25/48000,reducedMotion:false);precondition(a.phase==c.phase)}}
var illustrationMap=TVPathsMap();illustrationMap.duration=100
let expectedIllustration:[(Double,TVGuidedSample.Scene)]=[(0,.settle),(10,.conversionBox),(25,.relaxation),(55,.resonantTuning),(75,.energyBall),(90,.focusTen),(100,.gap)]
for (t,scene) in expectedIllustration{precondition(TVGuidedSample.illustrative(illustrationMap,elapsed:t,reduced:false).scene==scene)}
let illustrative=TVGuidedSample.illustrative(illustrationMap,elapsed:40,reduced:false);precondition(illustrative.phase=="illustrative" && TVRelaxationRing(phase:"illustrative",time:illustrative.motionSeconds,illustrativeProgress:illustrative.extent).depth==386)
precondition(TVEnergyBallCycle.sample(3119,reduced:false).extent==0 && TVEnergyBallCycle.sample(10920,reduced:false).overlay && TVEnergyBallCycle.sample(25480,reduced:false).extent==0)
precondition(h.applyingREBALPreference(false).extent==h.extent && !h.applyingREBALPreference(false).rebalOverlay && h.applyingREBALPreference(true).rebalOverlay)
let data=p.barBuffer(root:root)!
let motion=p.modules.barRecords["seated:right:motion"]!, still=p.modules.barRecords["seated:right:still"]!
let orange=TVGuidedPayload.BarSample.read(data,record:motion,seconds:24)!
let white=TVGuidedPayload.BarSample.read(data,record:motion,seconds:28)!
precondition(orange.cueIndex==6 && orange.color.x>0.99 && orange.color.z<0.11)
precondition(abs(white.color.x-0.8)<0.001 && abs(white.color.y-0.92)<0.001 && white.color.z==1)
let charge=TVGuidedPayload.BarSample.read(data,record:motion,seconds:64)!
let staticCharge=TVGuidedPayload.BarSample.read(data,record:still,seconds:64)!
precondition(charge.accel>0.9 && charge.stream>15 && staticCharge.stream==0)
var clock=TVGuidedManualClock();clock.toggle(0,duration:80,repeating:false);clock.refresh(24,duration:80,repeating:false)
precondition(clock.running && clock.elapsed==24)
clock.pause(24,duration:80,repeating:false);clock.refresh(50,duration:80,repeating:false);precondition(!clock.running && clock.elapsed==24)
clock.seek(60,now:50,duration:80);clock.toggle(50,duration:80,repeating:false);clock.refresh(70,duration:80,repeating:false)
precondition(!clock.running && clock.elapsed==80)
var wind=TVPathsWind();wind.seek(10,flow:1,reduced:false);wind.advance(before:10,after:11,duration:20,flow:0.5,reduced:false);precondition(wind.seconds==10.5)
wind.advance(before:19.5,after:0.5,duration:20,flow:1,reduced:false);precondition(wind.seconds==11.5)
wind.advance(before:0.5,after:1.5,duration:20,flow:1,reduced:true);precondition(wind.seconds==11.5)
wind.seek(5,flow:1.5,reduced:false);precondition(wind.seconds==7.5)
print("Exact cue phase boundary, seek, reduced-motion and source box timeline model passed")
#endif
