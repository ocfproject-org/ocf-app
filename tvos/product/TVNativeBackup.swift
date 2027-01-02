// SPDX-License-Identifier: Apache-2.0
// OCF native-backup v1 subset: standalone local audio + encrypted Sources.
// No raw share links, provider nodes, credentials or arbitrary extraction paths.
#if OCF_TV_MEGA_DEV && OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import Foundation
import CryptoKit

enum TVBackupError:Error,Equatable{case invalid,unavailable,lowSpace}
struct TVNativeBackup {
    static let limit:Int64=2_147_483_648
    private static let magic=Data([79,67,70,66,75,0,1,0])
    private static let sourcePath="audio-source-bookmarks-v1.enc"
    private struct Entry:Codable{let path:String;let bytes:Int64;let sha256:String}
    private struct Inventory:Codable{let format:String;let version:Int;let files:[Entry]}
    private enum Payload{case file(URL);case data(Data)}
    struct Exported:Sendable{let file:URL;let missing:Int}
    struct RestoredMedia:Sendable{let file:URL;let key:String;let title:String;let role:String;let format:String;let seconds:Double;let level:Int?}
    struct Reviewed:Sendable{let directory:URL;let media:[RestoredMedia];let envelope:Data?;let skipped:Int}
    private static func hash(_ data:Data)->String{SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()}
    private static func regular(_ file:URL)throws->Int64{let v=try tvRecordingFreshResourceValues(file,forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]);guard v.isRegularFile==true,v.isSymbolicLink==false,let bytes=v.fileSize,bytes>=0 else{throw TVBackupError.invalid};return Int64(bytes)}
    static func make(envelope:Data,output:URL)throws->Exported{
        guard let root=TVVisualAudioLibrary.root else{throw TVBackupError.invalid}
        return try make(envelope:envelope,output:output,root:root,defaults:.standard)
    }
    #if DEBUG && targetEnvironment(simulator) && OCF_TV_MEGA_TEST
    // The same writer, restricted to the isolated synthetic fixture.
    static func makeSyntheticStorageProof(envelope:Data,output:URL,root:URL,defaults:UserDefaults)throws->Exported{
        try make(envelope:envelope,output:output,root:root,defaults:defaults)
    }
    #endif
    private static func make(envelope:Data,output:URL,root:URL,defaults:UserDefaults)throws->Exported{
        guard envelope.count>52,envelope.count<=4_194_356,envelope.prefix(8)==Data("OCFSRC01".utf8) else{throw TVBackupError.invalid}
        var entries=[Entry](),payload=[Payload](),missing=0,total:Int64=0
        func add(_ path:String,_ data:Data){entries.append(Entry(path:path,bytes:Int64(data.count),sha256:hash(data)));payload.append(.data(data));total+=Int64(data.count)}
        add(sourcePath,envelope)
        for offer in TVVisualAudioLibrary.managedMetadata(defaults:defaults,rootOverride:root){try Task.checkCancellation();let file=root.appendingPathComponent(offer.key)
            guard TVVisualAudioLibrary.regular(file,bytes:offer.bytes) else{missing+=1;continue}
            entries.append(Entry(path:"media/"+offer.key,bytes:offer.bytes,sha256:offer.sha));payload.append(.file(file));total+=offer.bytes
            var meta:[String:Any]=["sha256":offer.sha,"format":file.pathExtension,"title":offer.title,"role":offer.role,"seconds":offer.seconds];if let level=offer.focusLevel{meta["personalFocusLevel"]=level}
            let encoded=try JSONSerialization.data(withJSONObject:meta,options:[.sortedKeys]);guard encoded.count<=16384 else{throw TVBackupError.invalid};add("media/"+offer.key+".json",encoded)
        }
        guard total<=limit,entries.count<=1001 else{throw TVBackupError.lowSpace}
        let manifest=try JSONEncoder().encode(Inventory(format:"ocf-native-backup",version:1,files:entries));guard manifest.count<=2_097_152 else{throw TVBackupError.invalid}
        let space=output.path.withCString{ocf_audio_storage_available($0)};guard space<0 || space>total+Int64(manifest.count)+12 else{throw TVBackupError.lowSpace}
        let file=output.appendingPathComponent("OCF-backup.ocfbackup");guard !FileManager.default.fileExists(atPath:file.path),FileManager.default.createFile(atPath:file.path,contents:nil) else{throw TVBackupError.unavailable}
        let writer=try FileHandle(forWritingTo:file);defer{try? writer.close()};var complete=false;defer{if !complete{try? FileManager.default.removeItem(at:file)}}
        try writer.write(contentsOf:magic);var length=UInt32(manifest.count).littleEndian;try withUnsafeBytes(of:&length){try writer.write(contentsOf:Data($0))};try writer.write(contentsOf:manifest)
        for (entry,item) in zip(entries,payload){try Task.checkCancellation();switch item{case .data(let data):try writer.write(contentsOf:data);case .file(let url):let reader=try FileHandle(forReadingFrom:url);defer{try? reader.close()};var sha=SHA256();var count:Int64=0;while let data=try reader.read(upToCount:1<<20),!data.isEmpty{try Task.checkCancellation();count+=Int64(data.count);guard count<=entry.bytes else{throw TVBackupError.invalid};sha.update(data:data);try writer.write(contentsOf:data)};guard count==entry.bytes,sha.finalize().map({String(format:"%02x",$0)}).joined()==entry.sha256,try regular(url)==entry.bytes else{throw TVBackupError.invalid}}}
        try writer.synchronize();try writer.close();guard try regular(file)==total+Int64(manifest.count)+12 else{throw TVBackupError.invalid}
        _ = try inspect(archive:file,stage:nil);complete=true;return Exported(file:file,missing:missing)
    }
    private static func allowed(_ path:String)->Int64?{
        if path==sourcePath{return 4_194_356}
        if path.range(of:#"^media/[a-f0-9]{64}\.(flac|wav|mp3)$"#,options:.regularExpression) != nil{return 4_294_967_296}
        if path.range(of:#"^media/[a-f0-9]{64}\.(flac|wav|mp3)\.json$"#,options:.regularExpression) != nil{return 16384}
        // Other known portable app files are verified but not applied by the
        // TV standalone subset. No arbitrary relative names are extracted.
        if ["appearance-v1.txt","welcome-v1-dismissed","saved-mix.json","session-timeline.json","personal-accepted-takes.json","website-library.json","reminder-setup-v1.json"].contains(path){return 16_777_216}
        if path.range(of:#"^smart-play-settings/(?:asset-[a-f0-9]{64}|default-v1)\.json$"#,options:.regularExpression) != nil{return 8192}
        if path.range(of:#"^session-packs/[a-f0-9]{64}/(session\.json|artwork/cover\.png|media/[a-f0-9]{64}\.(wav|flac|mp3)(\.json)?)$"#,options:.regularExpression) != nil{return 4_294_967_296}
        return nil
    }
    private static func exact(_ input:FileHandle,_ count:Int)throws->Data{var result=Data();while result.count<count{guard let chunk=try input.read(upToCount:count-result.count),!chunk.isEmpty else{throw TVBackupError.invalid};result.append(chunk)};return result}
    static func inspect(archive:URL,stage:URL?)throws->Reviewed{
        let size=try regular(archive);guard size>12,size<=limit+2_097_164 else{throw TVBackupError.invalid};let input=try FileHandle(forReadingFrom:archive);defer{try? input.close()}
        guard try exact(input,8)==magic else{throw TVBackupError.invalid};let lengthData=try exact(input,4),length=lengthData.enumerated().reduce(0){$0+(Int($1.element)<<($1.offset*8))};guard length>0,length<=2_097_152 else{throw TVBackupError.invalid}
        let manifest=try exact(input,length);guard let raw=try JSONSerialization.jsonObject(with:manifest) as? [String:Any],Set(raw.keys)==Set(["format","version","files"]),let rows=raw["files"] as? [[String:Any]],rows.allSatisfy({Set($0.keys)==Set(["path","bytes","sha256"])}) else{throw TVBackupError.invalid};let inventory=try JSONDecoder().decode(Inventory.self,from:manifest);guard inventory.format=="ocf-native-backup",inventory.version==1,inventory.files.count<=8192,Set(inventory.files.map(\.path)).count==inventory.files.count else{throw TVBackupError.invalid}
        let names=Set(inventory.files.map(\.path));var total:Int64=0
        for row in inventory.files{guard let cap=allowed(row.path),row.bytes>=0,row.bytes<=cap,row.sha256.range(of:#"^[a-f0-9]{64}$"#,options:.regularExpression) != nil,total<=limit-row.bytes else{throw TVBackupError.invalid};total+=row.bytes;if row.path.hasPrefix("media/"){if row.path.hasSuffix(".json"){guard names.contains(String(row.path.dropLast(5))) else{throw TVBackupError.invalid}}else{guard names.contains(row.path+".json"),(row.path as NSString).lastPathComponent.hasPrefix(row.sha256+".") else{throw TVBackupError.invalid}}}}
        guard total+Int64(length)+12==size else{throw TVBackupError.invalid}
        if let stage{let needed=inventory.files.filter{$0.path.hasPrefix("media/")}.reduce(Int64(0)){$0+$1.bytes};let available=stage.path.withCString{ocf_audio_storage_available($0)};guard available<0 || available>needed else{throw TVBackupError.lowSpace}}
        var envelope:Data?,metadata=[String:Data](),files=[String:URL](),skipped=0
        for row in inventory.files{try Task.checkCancellation();let name=(row.path as NSString).lastPathComponent;let wantsMetadata=stage != nil && (row.path==sourcePath || row.path.hasPrefix("media/") && row.path.hasSuffix(".json"));let wantsFile=stage != nil && row.path.hasPrefix("media/") && !row.path.hasSuffix(".json");var output:FileHandle?,target:URL?,data=Data();defer{try? output?.close()}
            if wantsFile,let stage{let file=stage.appendingPathComponent(name);guard !FileManager.default.fileExists(atPath:file.path),FileManager.default.createFile(atPath:file.path,contents:nil) else{throw TVBackupError.unavailable};target=file;output=try FileHandle(forWritingTo:file)}
            var sha=SHA256(),remaining=row.bytes;while remaining>0{try Task.checkCancellation();let chunk=try exact(input,Int(min(65536,remaining)));remaining-=Int64(chunk.count);sha.update(data:chunk);if wantsMetadata{data.append(chunk)};if let output{try output.write(contentsOf:chunk)}}
            guard sha.finalize().map({String(format:"%02x",$0)}).joined()==row.sha256 else{throw TVBackupError.invalid}
            if let target,let output{try output.synchronize();try output.close();files[name]=target}else if wantsMetadata{if row.path==sourcePath{guard data.count>52,data.prefix(8)==Data("OCFSRC01".utf8) else{throw TVBackupError.invalid};envelope=data}else{metadata[String(name.dropLast(5))]=data}}else{skipped+=1}
        }
        guard (try input.read(upToCount:1))?.isEmpty != false else{throw TVBackupError.invalid}
        var media=[RestoredMedia]()
        if stage != nil{for (key,file) in files{guard let raw=metadata[key],let meta=try JSONSerialization.jsonObject(with:raw) as? [String:Any],let title=meta["title"] as? String,!title.isEmpty,title.count<=120,let sha=meta["sha256"] as? String,let format=meta["format"] as? String,key==sha+"."+format,let role=meta["role"] as? String,let seconds=meta["seconds"] as? Double,seconds.isFinite,seconds>0 else{throw TVBackupError.invalid};if !["signalBed","ambience","completeRecording","narration"].contains(role) || meta["origin"] as? String=="templateTake"{skipped+=1;continue};let level=meta["personalFocusLevel"] as? Int;guard level==nil || role=="signalBed" && (1...999).contains(level!) else{throw TVBackupError.invalid};let measured=file.path.withCString{ocf_inspect_file($0)};guard measured.isFinite,measured>0,abs(measured-seconds)<=0.025 else{throw TVBackupError.invalid};media.append(RestoredMedia(file:file,key:key,title:title,role:role,format:format,seconds:measured,level:level))}}
        return Reviewed(directory:stage ?? archive.deletingLastPathComponent(),media:media,envelope:envelope,skipped:skipped)
    }
}
#endif
