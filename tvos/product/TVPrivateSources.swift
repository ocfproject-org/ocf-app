// SPDX-License-Identifier: Apache-2.0
// Native tvOS Sources UI. Product admission requires the same shared Apple
// SDK bridge and secure bookmark storage; there is no simulated provider.
#if OCF_TV_MEGA_DEV && OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import Foundation
import CryptoKit
import Combine
import SwiftUI
import UIKit
import CoreImage

private enum TVSourceError: Error,Equatable { case invalidInput, unavailable, transfer, lowSpace, cancelled }
private struct TVSourceItem: Codable,Identifiable,Sendable {
    let id:String;let revision:String;let name:String;let folder:Bool;let bytes:Int64
    var supported:Bool{folder || ["flac","wav","mp3","m4a","ogg"].contains((name as NSString).pathExtension.lowercased())}
    init(_ map:[String:Any])throws{guard let id=map["id"] as? String,!id.isEmpty,id.count<=256,let revision=map["revision"] as? String,!revision.isEmpty,revision.count<=256,let name=map["name"] as? String,!name.isEmpty,name.count<=1024,let folder=map["folder"] as? Bool,let bytes=map["bytes"] as? Int64,bytes>=0 else{throw TVSourceError.invalidInput};self.id=id;self.revision=revision;self.name=name;self.folder=folder;self.bytes=bytes}
}
private struct TVSourceDownload:Codable,Sendable{let item:String;let revision:String;let audio:String;let role:String}
private struct TVSourceCache:Codable,Sendable{let parent:String?;let items:[TVSourceItem]}
private struct TVSourceBookmark:Codable,Identifiable,Sendable {
    var id:String;let provider:String;let label:String?;let link:String;let key:String?;let password:String?;var downloads:[TVSourceDownload];var cache:[TVSourceCache]
    init(_ review:TVSourceReview){id=UUID().uuidString.replacingOccurrences(of:"-",with:"").lowercased();provider="mega";label=review.label;link=review.link;key=review.access == .separateKey ? review.key:nil;password=review.access == .password ? review.password:nil;downloads=[];cache=[]}
}
private struct TVSourceBookmarkDocument:Codable{let version:Int;var rows:[TVSourceBookmark]}
private struct TVSourceCacheRecord:Codable{let id:String;let cache:[TVSourceCache]}
private actor TVSourceBookmarks {
    let store:AppleSourceBookmarkStore;let cacheStore:AppleSourceBookmarkStore?
    init(directory:URL)throws{store=try AppleSourceBookmarkStore(tvDefaults:.standard,domainName:Bundle.main.bundleIdentifier ?? "org.ocfproject.ocf.tvos");cacheStore=try? AppleSourceBookmarkStore(directory:directory.appendingPathComponent("listing-cache",isDirectory:true))}
    private func decode(_ data:Data)throws->[TVSourceBookmark]{
        guard data.count<=4_194_304 else{throw TVSourceError.invalidInput};let document=try JSONDecoder().decode(TVSourceBookmarkDocument.self,from:data)
        guard document.version==1,document.rows.count<=100,Set(document.rows.map(\.id)).count==document.rows.count else{throw TVSourceError.invalidInput}
        for bookmark in document.rows {
            guard bookmark.id.range(of:#"^[a-f0-9]{32}$"#,options:.regularExpression) != nil,bookmark.provider=="mega",let requirement=TVSourceReview.recognize(bookmark.link),(requirement == .embeddedKey && bookmark.key==nil && bookmark.password==nil || requirement == .separateKey && !(bookmark.key ?? "").isEmpty && bookmark.password==nil || requirement == .password && !(bookmark.password ?? "").isEmpty && bookmark.key==nil),bookmark.downloads.count<=10000,bookmark.cache.reduce(0,{$0+$1.items.count})<=10000 else{throw TVSourceError.invalidInput}
            var revisions=Set<String>();for row in bookmark.downloads{guard row.audio.range(of:#"^[a-f0-9]{64}\.(wav|flac|mp3)$"#,options:.regularExpression) != nil,["signalBed","ambience","completeRecording"].contains(row.role),!row.item.isEmpty,!row.revision.isEmpty,revisions.insert(row.item+"\n"+row.revision).inserted else{throw TVSourceError.invalidInput}}
            var parents=Set<String?>();for bucket in bookmark.cache{guard parents.insert(bucket.parent).inserted,Set(bucket.items.map(\.id)).count==bucket.items.count,bucket.items.allSatisfy({!$0.id.isEmpty && !$0.revision.isEmpty && $0.bytes>=0}) else{throw TVSourceError.invalidInput}}
        };return document.rows
    }
    func read()throws->[TVSourceBookmark]{guard let data=try store.read() else{return []};var rows=try decode(data);if let raw=try? cacheStore?.read(),let cached=try? JSONDecoder().decode([TVSourceCacheRecord].self,from:raw){for i in rows.indices{if let found=cached.first(where:{$0.id==rows[i].id}),found.cache.reduce(0,{$0+$1.items.count})<=10000{rows[i].cache=found.cache}}};return rows}
    private func writeCache(_ rows:[TVSourceBookmark]){guard let data=try? JSONEncoder().encode(rows.map{TVSourceCacheRecord(id:$0.id,cache:$0.cache)}),data.count<=4_194_304 else{return};try? cacheStore?.replace(data)}
    func replace(_ rows:[TVSourceBookmark])throws{guard rows.count<=100 else{throw TVSourceError.lowSpace};var critical=rows;for i in critical.indices{critical[i].cache=[]};let data=try JSONEncoder().encode(TVSourceBookmarkDocument(version:1,rows:critical));guard data.count<=262144 else{throw TVSourceError.lowSpace};_ = try decode(data);try store.replace(data);writeCache(rows)}
    func save(_ reviews:[TVSourceReview])throws->[TVSourceBookmark]{var rows=try read();for review in reviews where review.selected && review.supplied{if !rows.contains(where:{$0.link==review.link}){rows.append(TVSourceBookmark(review))}};try replace(rows);return rows}
    func remove(_ id:String)throws->[TVSourceBookmark]{var rows=try read();rows.removeAll{$0.id==id};try replace(rows);return rows}
    func remember(_ bookmarkID:String,item:TVSourceItem,local:TVVisualAudioLocal)throws{var rows=try read();guard let index=rows.firstIndex(where:{$0.id==bookmarkID}) else{return};if let old=rows[index].downloads.first(where:{$0.item==item.id && $0.revision==item.revision}){guard old.audio==local.offer.key,old.role==local.offer.role else{throw TVSourceError.invalidInput};return};rows[index].downloads.append(TVSourceDownload(item:item.id,revision:item.revision,audio:local.offer.key,role:local.offer.role));try replace(rows)}
    func cache(_ id:String,parent:String?,items:[TVSourceItem])throws{var rows=try read();guard let index=rows.firstIndex(where:{$0.id==id}) else{return};rows[index].cache.removeAll{$0.parent==parent};rows[index].cache.append(TVSourceCache(parent:parent,items:items));writeCache(rows)}
    /// Portable encrypted aggregate is Android-compatible and omits cached
    /// private remote listings. Only an explicit transfer destination may
    /// deliver this sealed envelope; no plaintext backup path exists.
    func validateRestore(_ envelope:Data,password:String)throws{var clear=try AppleSourceBookmarkStore.openBackup(envelope,password:password);defer{clear.resetBytes(in:0..<clear.count)};_ = try decode(clear)}
    func export(password:String)throws->Data{var rows=try read();for i in rows.indices{rows[i].cache=[]};var data=try JSONEncoder().encode(TVSourceBookmarkDocument(version:1,rows:rows));defer{data.resetBytes(in:0..<data.count)};return try AppleSourceBookmarkStore.sealBackup(data,password:password)}
    func restore(_ envelope:Data,password:String)throws->Int{var plain=try AppleSourceBookmarkStore.openBackup(envelope,password:password);defer{plain.resetBytes(in:0..<plain.count)};let incoming=try decode(plain);var current=try read(),added=0
        for row in incoming{if let i=current.firstIndex(where:{$0.link==row.link}){guard current[i].key==row.key,current[i].password==row.password else{continue};for d in row.downloads where !current[i].downloads.contains(where:{$0.item==d.item && $0.revision==d.revision}){current[i].downloads.append(d)}}else{var clean=row;if current.contains(where:{$0.id==row.id}){clean.id=UUID().uuidString.replacingOccurrences(of:"-",with:"").lowercased()};clean.cache=[];current.append(clean);added+=1}};try replace(current);return added}

}
/// Synchronous shared SDK wrapper is used only on detached utility tasks.
/// No Flutter bridge or alternate downloader is instantiated on tvOS.
private final class TVSourceSession:@unchecked Sendable {
    let handle:OCFSourceTransport;let root:URL;let owner:AppleSourceSessionRoot
    init(root:URL)throws{let owner=try AppleSourceSessionRoot(directory:root);let directory=try owner.makeSessionDirectory();guard let handle=OCFSourceTransport(privateSessionDirectory:directory) else{try? FileManager.default.removeItem(at:directory);throw TVSourceError.unavailable};self.owner=owner;self.root=directory;self.handle=handle}
    func value(_ envelope:[String:Any])throws->Any?{if let error=envelope["error"] as? String{switch error{case "CANCELLED":throw TVSourceError.cancelled;case "LOW_SPACE":throw TVSourceError.lowSpace;case "INVALID_INPUT":throw TVSourceError.invalidInput;default:throw TVSourceError.unavailable}};return envelope["value"]}
    func open(_ row:TVSourceBookmark)throws{_ = try value(handle.open(link:row.link,key:row.key,password:row.password))}
    func list(_ parent:String?)throws->[TVSourceItem]{guard let rows=try value(handle.list(parent:parent)) as? [[String:Any]],rows.count<=10000 else{throw TVSourceError.unavailable};let items=try rows.map(TVSourceItem.init);guard Set(items.map(\.id)).count==items.count else{throw TVSourceError.invalidInput};return items}
    func refresh()throws{_ = try value(handle.refresh())}
    func prepareDownload()throws{_ = try value(handle.prepareDownload())}
    func transfer(_ item:TVSourceItem,progress:@escaping @Sendable (Int64,Int64)->Void)throws->TVSourceStagedFile{
        guard !item.folder,let row=try value(handle.download(item:item.id,revision:item.revision,progress:progress)) as? [String:Any],let token=row["token"] as? String,!token.isEmpty,let path=row["path"] as? String,let bytes=row["bytes"] as? Int64,bytes>0 else{throw TVSourceError.transfer}
        let url=URL(fileURLWithPath:path)
        let local=try tvRecordingFreshResourceValues(url,forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard url.resolvingSymlinksInPath().standardizedFileURL.path.hasPrefix(root.resolvingSymlinksInPath().standardizedFileURL.path+"/"),local.isRegularFile==true,local.isSymbolicLink==false,local.fileSize.map({Int64($0)})==bytes else{_ = handle.dispose(token:token);throw TVSourceError.transfer}
        return TVSourceStagedFile(token:token,url:url,bytes:bytes)
    }
    func cancel(){handle.cancel()}
    func dispose(_ file:TVSourceStagedFile){_ = handle.dispose(token:file.token)}
    func close(){handle.close();try? FileManager.default.removeItem(at:root)}
}
private struct TVSourceStagedFile:Sendable{let token:String;let url:URL;let bytes:Int64}
/// Only the model can create a bounded native preview receipt from an actual
/// verified transfer, never a direct remote URL or a user-entered path.
struct TVPrivatePreviewReceipt:Sendable{let url:URL;let duration:Double;fileprivate init(url:URL,duration:Double){self.url=url;self.duration=duration}}
@MainActor
final class TVPrivateSourcesModel:ObservableObject {
    @Published fileprivate var bookmarks=[TVSourceBookmark]()
    @Published fileprivate var reviews=[TVSourceReview]()
    @Published fileprivate var items=[TVSourceItem]()
    @Published fileprivate var path=[TVSourceItem]()
    @Published var raw=""
    @Published var query=""
    @Published var status=""
    @Published var sourceName=""
    @Published var busy=false
    @Published var received:Int64=0
    @Published var total:Int64=0
    @Published var transferring=false
    @Published var offline=false
    @Published fileprivate var selected:TVSourceItem?
    @Published var title=""
    @Published var role="completeRecording"
    @Published var focusLevel:Int?=nil
    @Published var trim=false
    @Published var trimStart=0
    @Published var trimEnd=20
    @Published var preferFlac=true
    @Published var backupOmitted=0
    @Published var restoredAudio=0
    @Published var skippedAudio=0
    private var session:TVSourceSession?;private var current:TVSourceBookmark?;private var staged:TVSourceStagedFile?;private var stagedIdentity:String?;private var preparedExtra:URL?;private var task:Task<Void,Never>?
    private let store:TVSourceBookmarks?
    init(){let base=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first?.appendingPathComponent("OCFPrivateSources",isDirectory:true);store=base.flatMap{try? TVSourceBookmarks(directory:$0)}}
    func review(){reviews=TVSourceReview.parse(raw);raw="";status=reviews.isEmpty ? "invalidInput":""}
    func load()async{do{if let store{bookmarks=try await store.read()}}catch{status="unavailable"}}
    func saveSelected(){let selected=reviews.filter{$0.selected};guard !busy,!selected.isEmpty,selected.allSatisfy({$0.supplied}),let store else{status="invalidInput";return};busy=true;let rows=reviews;Task{do{bookmarks=try await store.save(rows);reviews=[];status=""}catch{status="unavailable"};busy=false}}
    fileprivate func browse(_ review:TVSourceReview){guard review.supplied else{return};open(TVSourceBookmark(review),saved:false)}
    fileprivate func browse(_ bookmark:TVSourceBookmark){open(bookmark,saved:true)}
    fileprivate func remove(_ bookmark:TVSourceBookmark){guard !busy,let store else{return};busy=true;Task{do{bookmarks=try await store.remove(bookmark.id)}catch{status="unavailable"};busy=false}}
    private func open(_ bookmark:TVSourceBookmark,saved:Bool,parent:String?=nil,next:[TVSourceItem]=[]){guard !busy,session==nil,let base=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first else{return};busy=true;offline=false;status="";sourceName=bookmark.label ?? "MEGA";current=saved ? bookmark:nil;let root=base.appendingPathComponent("OCFSourceTransfers-v1",isDirectory:true)
        task=Task{do{let opened=try await Task.detached(priority:.utility){let value=try TVSourceSession(root:root);do{try value.open(bookmark);return (value,try value.list(parent))}catch{value.close();throw error}}.value;session=opened.0;items=opened.1;path=next;selected=nil;reviews=[];if saved,let store{try? await store.cache(bookmark.id,parent:parent,items:opened.1)}}catch{if saved,let cached=bookmark.cache.first(where:{$0.parent==parent}){offline=true;items=cached.items;path=next;selected=nil;reviews=[];status="offline"}else{status="unavailable";sourceName=""}};busy=false;task=nil}}
    fileprivate func enter(_ item:TVSourceItem){guard item.folder else{select(item);return};list(parent:item.id,next:path+[item])}
    func parent(){if !path.isEmpty{jump(to:path.count-1)}}
    func jump(to depth:Int){guard depth>=0,depth<path.count else{return};let next=Array(path.prefix(depth));list(parent:next.last?.id,next:next)}
    func refresh(){if offline,let bookmark=current{open(bookmark,saved:true,parent:path.last?.id,next:path)}else{list(parent:path.last?.id,next:path,refresh:true)}}
    private func list(parent:String?,next:[TVSourceItem],refresh:Bool=false){guard !busy,!transferring else{return};if offline{if let cached=current?.cache.first(where:{$0.parent==parent}){items=cached.items;path=next;selected=nil;query="";status="offline"}else{status="unavailable"};return};guard let session else{return};busy=true;status="";task=Task{do{let result=try await Task.detached(priority:.utility){if refresh{try session.refresh()};return try session.list(parent)}.value;items=result;path=next;selected=nil;query="";if let bookmark=current,let store{try? await store.cache(bookmark.id,parent:parent,items:result)}}catch{status="unavailable"};busy=false;task=nil}}
    fileprivate func select(_ item:TVSourceItem){guard !busy,!transferring,!item.folder,item.supported else{return};selected=item;title=String(item.name.prefix(120));focusLevel=nil;role="completeRecording";trim=false;status="";if let exact=current?.downloads.first(where:{$0.item==item.id && $0.revision==item.revision}),let offer=TVVisualAudioLibrary.managedMetadata().first(where:{$0.key==exact.audio}){title=offer.title;role=offer.role;focusLevel=offer.focusLevel};switch revisionState(item){case .evicted:status="evicted";case .changed:status="changed";default:break}}
    var browsing:Bool{session != nil || offline}
    fileprivate var visible:[TVSourceItem]{items.filter{$0.supported && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query))}.sorted{if $0.folder != $1.folder{return $0.folder};return $0.name.localizedStandardCompare($1.name) == .orderedAscending}}
    fileprivate func revisionState(_ item:TVSourceItem)->TVSourceRevisionState{TVSourceRevisionState.classify(item:item.id,revision:item.revision,saved:(current?.downloads ?? []).map{($0.item,$0.revision,$0.audio)}){key in guard let root=TVVisualAudioLibrary.root,let offer=TVVisualAudioLibrary.managedMetadata().first(where:{$0.key==key}) else{return false};return TVVisualAudioLibrary.regular(root.appendingPathComponent(key),bytes:offer.bytes)}}
    fileprivate func downloaded(_ item:TVSourceItem)->Bool{if stagedIdentity==item.id+"\n"+item.revision{return staged != nil};return revisionState(item) == .cached}
    private func cachedLocal(_ item:TVSourceItem)->TVVisualAudioLocal?{guard let exact=current?.downloads.first(where:{$0.item==item.id && $0.revision==item.revision}),let root=TVVisualAudioLibrary.root,let offer=TVVisualAudioLibrary.managedMetadata().first(where:{$0.key==exact.audio}),TVVisualAudioLibrary.regular(root.appendingPathComponent(exact.audio),bytes:offer.bytes) else{return nil};return TVVisualAudioLocal(offer:offer,url:root.appendingPathComponent(exact.audio))}
    var selectedCached:Bool{selected.flatMap(cachedLocal) != nil}
    private func backupFolder()throws->URL{guard let root=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first else{throw TVSourceError.unavailable};let folder=root.appendingPathComponent("OCFTVBackup-"+UUID().uuidString,isDirectory:true);try AppleSourceBookmarkStore.privateDirectory(folder);return folder}
    func exportBackup(password:String,transfer:TVLocalTransfer){guard !busy,!transferring,!transfer.busy,let store else{return};busy=true;backupOmitted=0;status="preparing"
        Task{var folder:URL?;do{let created=try backupFolder();folder=created;let envelope=try await store.export(password:password);let archive=try await Task.detached(priority:.utility){try TVNativeBackup.make(envelope:envelope,output:created)}.value;backupOmitted=archive.missing;status="backupReady";busy=false;transfer.download(file:archive.file,filename:"OCF-backup.ocfbackup"){[weak self] in try? FileManager.default.removeItem(at:created);self?.status=transfer.failed ? "transfer":"backupSent"}}catch{if let folder{try? FileManager.default.removeItem(at:folder)};status=(error as? TVBackupError) == .lowSpace ? "lowSpace":"transfer";busy=false}}
    }
    func restoreBackup(password:String,transfer:TVLocalTransfer){guard !busy,!transferring,!transfer.busy,let store else{return};restoredAudio=0;skippedAudio=0;status="backupReady"
        do{let folder=try backupFolder();transfer.upload(directory:folder,maxBytes:TVNativeBackup.limit+2_097_164){[weak self] file in guard let self else{try? FileManager.default.removeItem(at:folder);return};guard let file else{try? FileManager.default.removeItem(at:folder);self.status="transfer";return};self.busy=true;self.status="preparing"
            Task{defer{try? FileManager.default.removeItem(at:folder);self.busy=false};do{let stage=folder.appendingPathComponent("reviewed",isDirectory:true);try AppleSourceBookmarkStore.privateDirectory(stage);let review=try await Task.detached(priority:.utility){try TVNativeBackup.inspect(archive:file,stage:stage)}.value;if let envelope=review.envelope{try await store.validateRestore(envelope,password:password)};guard let managed=TVManagedAudioStore.shared else{throw TVSourceError.unavailable};self.skippedAudio=review.skipped
                for item in review.media{do{_ = try await managed.save(input:item.file,transferRoot:stage,title:item.title,role:item.role,format:item.format,seconds:item.seconds,focusLevel:item.level,expectedKey:item.key);self.restoredAudio+=1}catch{self.skippedAudio+=1}}
                if let envelope=review.envelope{_ = try await store.restore(envelope,password:password)};self.bookmarks=try await store.read();self.status="backupRestored"
            }catch{self.status="backupInvalid"}}}
        }catch{status="transfer"}
    }
    func cancel(){session?.cancel();task?.cancel()}
    func close(player:TVPlayback){guard !transferring,!busy else{return};if player.sourcePreviewActive{player.stop()};if player.active && staged != nil{return};let old=session,file=staged;session=nil;staged=nil;stagedIdentity=nil;preparedExtra=nil;items=[];path=[];query="";selected=nil;sourceName="";current=nil;offline=false;Task.detached(priority:.utility){if let file{old?.dispose(file)};old?.close()}}
    func action(save:Bool,preview:Bool,player:TVPlayback,volume:Int,onUse:@escaping (TVVisualAudioLocal)->Void,use:Bool){
        guard !busy,!transferring,let item=selected,title.count<=120,!title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{return};if player.sourcePreviewActive{player.stop()};guard !player.active else{status="busy";return}
        if !trim || preview,let local=cachedLocal(item) {
            guard preview || local.offer.role==role else{status="roleConflict";return}
            let selectedTitle=title,selectedLevel=focusLevel
            busy=true
            Task{defer{busy=false}
                do{
                    let selected=try await Self.reuseCached(local,save:save && !preview,title:selectedTitle,focusLevel:selectedLevel,store:TVManagedAudioStore.shared)
                    if preview{status=player.startSourcePreview(TVPrivatePreviewReceipt(url:selected.url,duration:selected.offer.seconds),volume:volume) ? "preview":"transfer"}
                    else{status=save ? "saved":"ready";if use{onUse(selected)}}
                }catch TVSourceError.unavailable{status="evicted"}catch{status="transfer"}
            };return
        }
        guard let session,!offline else{status="offline";return};let identity=item.id+"\n"+item.revision;let cached=stagedIdentity==identity ? staged:nil
        if cached==nil,let staged{session.dispose(staged);self.staged=nil;stagedIdentity=nil}
        if let extra=preparedExtra{try? FileManager.default.removeItem(at:extra);preparedExtra=nil}
        if cached==nil{do{try session.prepareDownload()}catch{status="transfer";return}}
        transferring=cached==nil;busy=cached != nil;received=cached?.bytes ?? 0;total=item.bytes;status="";let selectedRole=role,selectedTitle=title,selectedLevel=focusLevel,range=trim ? (Double(trimStart*60),Double(trimEnd*60)):nil,flac=preferFlac,bookmark=current;let expectedKey=range==nil ? current?.downloads.first(where:{$0.item==item.id && $0.revision==item.revision})?.audio:nil
        task=Task{do{
            // A prepared native transfer must execute even after cancellation,
            // so the shared transport can publish its terminal cleanup receipt.
            let file:TVSourceStagedFile
            if let cached {file=cached}else{file=try await Task.detached(priority:.utility){try session.transfer(item){received,total in Task{@MainActor in self.received=received;self.total=total}}}.value}
            guard !Task.isCancelled else{session.dispose(file);throw TVSourceError.cancelled};staged=file;stagedIdentity=identity;transferring=false;busy=true;status="preparing"
            let prepared=try await Task.detached(priority:.utility){try Self.prepare(file,root:session.root,originalName:item.name,trim:(save ? range:nil),preferFlac:flac)}.value
            if prepared.url != file.url {preparedExtra=prepared.url}
            if preview{guard !player.active,player.startSourcePreview(TVPrivatePreviewReceipt(url:prepared.url,duration:prepared.seconds),volume:volume) else{throw TVSourceError.transfer};status="preview"}
            else if save{guard let store=TVManagedAudioStore.shared else{throw TVSourceError.unavailable};let local=try await store.save(input:prepared.url,transferRoot:session.root,title:selectedTitle,role:selectedRole,format:prepared.format,seconds:prepared.seconds,focusLevel:selectedLevel,expectedKey:expectedKey);if let bookmark,range==nil,let store=self.store{try await store.remember(bookmark.id,item:item,local:local);bookmarks=try await store.read();current=bookmarks.first{$0.id==bookmark.id}};status="saved";if use{onUse(local)};session.dispose(file);staged=nil;stagedIdentity=nil;if let extra=preparedExtra{try? FileManager.default.removeItem(at:extra);preparedExtra=nil}}
            else{let local=try await Self.ephemeral(prepared,role:selectedRole,title:selectedTitle,level:selectedLevel);status="ready";onUse(local)}
        }catch{if let file=staged{session.dispose(file);staged=nil;stagedIdentity=nil;if let extra=preparedExtra{try? FileManager.default.removeItem(at:extra);preparedExtra=nil}};status=Task.isCancelled ? "cancelled":"transfer"};transferring=false;busy=false;task=nil}
    }
    /// Reuse verified cached bytes. Only the explicit Save action changes
    /// metadata, and it keeps the same content identity and recipe references.
    fileprivate nonisolated static func reuseCached(_ local:TVVisualAudioLocal,save:Bool,title:String,focusLevel:Int?,store:TVManagedAudioStore?)async throws->TVVisualAudioLocal{
        guard await Task.detached(priority:.utility,operation:{TVVisualAudioLibrary.verifyAsset(local)}).value else{throw TVSourceError.unavailable}
        guard save else{return local}
        let title=title.trimmingCharacters(in:.whitespacesAndNewlines),old=local.offer
        if old.title==title,old.focusLevel==focusLevel{return local}
        guard let store else{throw TVSourceError.invalidInput}
        let offer=TVVisualAudioOffer(key:old.key,title:title,role:old.role,sha:old.sha,bytes:old.bytes,seconds:old.seconds,origin:old.origin,focusLevel:focusLevel)
        guard offer.valid else{throw TVSourceError.invalidInput}
        try await store.edit(key:old.key,title:title,focusLevel:focusLevel)
        return TVVisualAudioLocal(offer:offer,url:local.url)
    }
    #if DEBUG && targetEnvironment(simulator) && OCF_TV_MEGA_TEST
    /// Only the disposable native UI-test app can seed a cached listing.
    /// Its deliberately unsupported link cannot reach any provider.
    func prepareCachedUIFixture()async throws{
        guard ProcessInfo.processInfo.arguments.contains("-ocf-tv-source-ui-fixture"),TVVisualAudioLibrary.managedMetadata().isEmpty,let registry=TVManagedAudioStore.shared else{throw TVSourceError.invalidInput}
        let transfer=FileManager.default.temporaryDirectory.appendingPathComponent("ocf-tv-source-ui-"+UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:transfer,withIntermediateDirectories:false)
        defer{try? FileManager.default.removeItem(at:transfer)}
        let seconds=30,frames=48_000*seconds
        var wav=Data()
        func text(_ value:String){wav.append(contentsOf:value.utf8)}
        func u16(_ value:UInt16){var n=value.littleEndian;withUnsafeBytes(of:&n){wav.append(contentsOf:$0)}}
        func u32(_ value:UInt32){var n=value.littleEndian;withUnsafeBytes(of:&n){wav.append(contentsOf:$0)}}
        text("RIFF");u32(UInt32(36+frames*4));text("WAVEfmt ");u32(16);u16(1);u16(2);u32(48_000);u32(192_000);u16(4);u16(16);text("data");u32(UInt32(frames*4));wav.append(Data(repeating:0,count:frames*4))
        let audio=transfer.appendingPathComponent("synthetic-signal.wav");try wav.write(to:audio)
        let local=try await registry.save(input:audio,transferRoot:transfer,title:"Synthetic signal",role:"signalBed",format:"wav",seconds:Double(seconds),focusLevel:12)
        let folder=try TVSourceItem(["id":"synthetic-folder","revision":"one","name":"Focus folder","folder":true,"bytes":Int64(0)])
        let item=try TVSourceItem(["id":"synthetic-signal","revision":"one","name":"synthetic-signal.wav","folder":false,"bytes":Int64(wav.count)])
        let other=try TVSourceItem(["id":"synthetic-text","revision":"one","name":"ignore.txt","folder":false,"bytes":Int64(1)])
        var bookmark=TVSourceBookmark(TVSourceReview(link:"ocf-fixture://offline-only",access:.embeddedKey,label:"Synthetic Sources"))
        bookmark.downloads=[TVSourceDownload(item:item.id,revision:item.revision,audio:local.offer.key,role:local.offer.role)]
        bookmark.cache=[TVSourceCache(parent:nil,items:[folder]),TVSourceCache(parent:folder.id,items:[item,other])]
        current=bookmark;items=[folder];path=[];sourceName="Synthetic Sources";offline=true;status="offline"
    }
    #endif
    private struct Prepared:Sendable{let url:URL;let format:String;let seconds:Double}
    private nonisolated static func prepare(_ file:TVSourceStagedFile,root:URL,originalName:String,trim:(Double,Double)?,preferFlac:Bool)throws->Prepared{
        var url=file.url,format=(originalName as NSString).pathExtension.lowercased()
        if ["m4a","ogg"].contains(format){let target=root.appendingPathComponent(UUID().uuidString+".wav");let result=url.path.withCString{s in target.path.withCString{d in ocf_normalize_selected_audio(s,d,format=="ogg" ? 1:0)}};guard result==0 else{throw TVSourceError.transfer};url=target;format="wav"}
        guard ["flac","wav","mp3"].contains(format) else{throw TVSourceError.invalidInput};var seconds=url.path.withCString{ocf_file_duration($0)};guard seconds.isFinite,seconds>0 else{throw TVSourceError.transfer}
        if let trim{guard trim.0>=0,trim.1>trim.0,trim.1<=seconds+0.000001 else{throw TVSourceError.invalidInput};var target=root.appendingPathComponent(UUID().uuidString+".flac");let result=preferFlac ? url.path.withCString{s in target.path.withCString{d in ocf_extract_source_flac(s,d,trim.0,trim.1)}}:1;if result==1{target=root.appendingPathComponent(UUID().uuidString+".wav");guard url.path.withCString({s in target.path.withCString{d in ocf_extract_clip(s,d,trim.0,trim.1)}})==0 else{throw TVSourceError.transfer};format="wav"}else{guard result==0 else{throw TVSourceError.transfer};format="flac"};url=target;seconds=url.path.withCString{ocf_file_duration($0)};guard seconds.isFinite,seconds>0 else{throw TVSourceError.transfer}}
        return Prepared(url:url,format:format,seconds:seconds)
    }
    #if DEBUG && targetEnvironment(simulator) && OCF_TV_MEGA_TEST
    fileprivate nonisolated static func prepareSyntheticTrimForProof(input:URL,root:URL,bytes:Int64)throws->(url:URL,format:String,seconds:Double){
        let file=TVSourceStagedFile(token:"synthetic",url:input,bytes:bytes)
        let trimmed=try prepare(file,root:root,originalName:"synthetic.wav",trim:(0.25,0.75),preferFlac:true)
        return (trimmed.url,trimmed.format,trimmed.seconds)
    }
    #endif
    private nonisolated static func ephemeral(_ prepared:Prepared,role:String,title:String,level:Int?)async throws->TVVisualAudioLocal{
        let handle=try FileHandle(forReadingFrom:prepared.url);defer{try? handle.close()};var hash=SHA256();var bytes:Int64=0;while let chunk=try handle.read(upToCount:1<<20),!chunk.isEmpty{try Task.checkCancellation();hash.update(data:chunk);bytes+=Int64(chunk.count)};let digest=hash.finalize().map{String(format:"%02x",$0)}.joined();let offer=TVVisualAudioOffer(key:digest+"."+prepared.format,title:title,role:role,sha:digest,bytes:bytes,seconds:prepared.seconds,origin:"managed",focusLevel:level);guard offer.valid else{throw TVSourceError.invalidInput};return TVVisualAudioLocal(offer:offer,url:prepared.url)
    }
}

@MainActor
struct TVPrivateSourcesView:View {
    @ObservedObject var model:TVPrivateSourcesModel;@ObservedObject var player:TVPlayback;let copy:TVContent;let volume:Int;let close:()->Void;let use:(TVVisualAudioLocal)->Void
    @FocusState private var focus:String?
    @Environment(\.scenePhase) private var phase
    @StateObject private var localTransfer=TVLocalTransfer()
    @State private var backupMode=0;@State private var backupPassword="";@State private var backupConfirm=""
    @State private var actionReturnFocus:String?
    private var privacyNotice:String{[
        "es":"Al explorar o descargar, la app se conecta directamente con MEGA. MEGA puede conservar información técnica de conexión y uso conforme a su política de privacidad (mega.io/privacy).",
        "pt-BR":"Ao navegar ou baixar, o aplicativo se conecta diretamente ao MEGA. O MEGA pode conservar informações técnicas de conexão e uso conforme sua política de privacidade (mega.io/privacy).",
        "fr":"Parcourir ou télécharger entraîne une connexion directe à MEGA. MEGA peut conserver des informations techniques de connexion et d’utilisation conformément à sa politique de confidentialité (mega.io/privacy).",
        "zh-Hans":"浏览或下载会直接连接 MEGA。根据其隐私政策（mega.io/privacy），MEGA 可能保留技术连接和使用信息。"
    ][copy.locale] ?? "Browsing or downloading connects directly to MEGA. MEGA may retain technical connection and usage information under its privacy policy (mega.io/privacy)."}
    private func tr(_ english:String)->String{
        let values:[String:[String]]=[
            "Sources":["Fuentes", "Fontes", "Sources", "音源"],
            "Done":["Listo", "Concluir", "Terminé", "完成"],
            "Parent folder":["Carpeta superior", "Pasta superior", "Dossier parent", "上级文件夹"],
            "Refresh":["Actualizar", "Atualizar", "Actualiser", "刷新"],
            "Search loaded folders":["Buscar carpetas cargadas", "Buscar pastas carregadas", "Rechercher les dossiers chargés", "搜索已加载文件夹"],
            "Title":["Título", "Título", "Titre", "标题"],
            "Complete recording":["Grabación completa", "Gravação completa", "Enregistrement complet", "完整录音"],
            "Signal bed":["Fondo de señal", "Base de sinal", "Fond de signal", "信号音床"],
            "Ambience":["Ambiente", "Ambiente", "Ambiance", "环境音"],
            "Focus level":["Nivel Focus", "Nível Focus", "Niveau Focus", "Focus 等级"],
            "Off":["Desactivado", "Desativado", "Désactivé", "关闭"],
            "Trim on save":["Recortar al guardar", "Recortar ao salvar", "Découper à l’enregistrement", "保存时裁剪"],
            "Trim keeps only the selected portion. The full file downloads first. Back up clips while cached; restore the clip if TV storage is cleared.":["El recorte conserva solo el fragmento seleccionado. Primero se descarga el archivo completo. Guarda una copia mientras esté en caché; restaura el fragmento si se borra el almacenamiento del TV.","O recorte mantém apenas o trecho selecionado. O arquivo completo é baixado primeiro. Faça backup enquanto estiver em cache; restaure o trecho se o armazenamento da TV for limpo.","Le découpage conserve uniquement le passage choisi. Le fichier complet est d’abord téléchargé. Sauvegardez les extraits tant qu’ils sont en cache ; restaurez-les si le stockage du téléviseur est effacé.","裁剪只保留选中的片段。先下载完整文件。请在片段仍在缓存中时备份；如果电视存储空间被清理，请从备份恢复片段。"],
            "✓ Trim on save":["✓ Recortar al guardar", "✓ Recortar ao salvar", "✓ Découper à l’enregistrement", "✓ 保存时裁剪"],
            "Preview selected":["Preescuchar selección", "Prévia da seleção", "Écouter un aperçu", "预览所选音频"],
            "Use this session":["Usar en esta sesión", "Usar nesta sessão", "Utiliser pour cette session", "用于本次会话"],
            "Save to Library":["Guardar en biblioteca", "Salvar na biblioteca", "Enregistrer dans la bibliothèque", "保存到资料库"],
            "Save and use":["Guardar y usar", "Salvar e usar", "Enregistrer et utiliser", "保存并使用"],
            "Paste folder links":["Pegar enlaces de carpetas", "Colar links de pastas", "Coller les liens des dossiers", "粘贴文件夹链接"],
            "Review links":["Revisar enlaces", "Revisar links", "Examiner les liens", "检查链接"],
            "Label":["Etiqueta", "Rótulo", "Libellé", "标签"],
            "Folder key":["Clave de carpeta", "Chave da pasta", "Clé du dossier", "文件夹密钥"],
            "Password":["Contraseña", "Senha", "Mot de passe", "密码"],
            "✓ Selected":["✓ Seleccionada", "✓ Selecionada", "✓ Sélectionnée", "✓ 已选择"],
            "Select":["Seleccionar", "Selecionar", "Sélectionner", "选择"],
            "Browse once":["Explorar una vez", "Explorar uma vez", "Parcourir une fois", "仅浏览一次"],
            "Save selected sources":["Guardar fuentes seleccionadas", "Salvar fontes selecionadas", "Enregistrer les sources sélectionnées", "保存所选音源"],
            "Remove source":["Eliminar fuente", "Remover fonte", "Supprimer la source", "移除音源"],
            "Cancel transfer":["Cancelar transferencia", "Cancelar transferência", "Annuler le transfert", "取消传输"],
            "Stop preview":["Detener preescucha", "Parar prévia", "Arrêter l’aperçu", "停止预览"],
            "invalidInput":["No se encontró un enlace compatible.", "Nenhum link compatível foi encontrado.", "Aucun lien compatible trouvé.", "未找到受支持的链接。"],
            "lowSpace":["No hay suficiente espacio de almacenamiento.","Não há espaço de armazenamento suficiente.","Espace de stockage insuffisant.","存储空间不足。"],
            "restoreMismatch":["La revisión exacta no coincide. No se sustituyó el audio guardado.","A revisão exata não corresponde. O áudio salvo não foi substituído.","La révision exacte ne correspond pas. L’audio enregistré n’a pas été remplacé.","确切版本不匹配，已保存的音频未被替换。"],
            "evicted":["El audio ya no está en la TV. Restaura la revisión exacta.","O áudio não está mais na TV. Restaure a revisão exata.","L’audio n’est plus sur la TV. Restaurez la révision exacte.","音频已不在电视上，请恢复确切版本。"],
            "changed":["Nueva revisión. Elige guardarla por separado; no reemplaza la anterior.","Nova revisão. Salve separadamente; não substitui a anterior.","Nouvelle révision. Enregistrez-la séparément ; elle ne remplace pas l’ancienne.","新版本，请另存，不会替换原版本。"],
            "roleConflict":["Este audio ya se guardó con otra función. Elige la función existente o recorta una copia aparte.","Este áudio já foi salvo com outra função. Escolha a função existente ou recorte uma cópia separada.","Cet audio a déjà été enregistré pour un autre usage. Choisissez l’usage existant ou découpez une copie séparée.","此音频已用于其他用途。请选择已有用途，或裁剪后另存副本。"],
            "offline":["Sin conexión: mostrando carpetas guardadas.","Off-line: mostrando pastas salvas.","Hors ligne : affichage des dossiers enregistrés.","离线：正在显示已保存的文件夹。"],
            "unavailable":["La fuente no está disponible.", "A fonte não está disponível.", "La source est indisponible.", "音源不可用。"],
            "transfer":["No se pudo preparar el audio.", "Não foi possível preparar o áudio.", "Impossible de préparer l’audio.", "无法准备音频。"],
            "cancelled":["Transferencia cancelada.", "Transferência cancelada.", "Transfert annulé.", "传输已取消。"],
            "busy":["Detén la reproducción antes de continuar.", "Pare a reprodução antes de continuar.", "Arrêtez la lecture avant de continuer.", "请先停止播放。"],
            "preview":["Preescuchando audio.", "Prévia em reprodução.", "Aperçu en cours.", "正在预览。"],
            "saved":["Audio guardado.", "Áudio salvo.", "Audio enregistré.", "音频已保存。"],
            "ready":["Audio preparado.", "Áudio preparado.", "Audio prêt.", "音频已准备。"],
            "preparing":["Preparando audio…", "Preparando áudio…", "Préparation de l’audio…", "正在准备音频…"],
            "Export backup":["Exportar copia de seguridad","Exportar backup","Exporter la sauvegarde","导出备份"],
            "Restore backup":["Restaurar copia de seguridad","Restaurar backup","Restaurer la sauvegarde","恢复备份"],
            "Backup password":["Contraseña de la copia","Senha do backup","Mot de passe de sauvegarde","备份密码"],
            "Repeat password":["Repite la contraseña","Repita a senha","Répéter le mot de passe","再次输入密码"],
            "Start transfer":["Iniciar transferencia","Iniciar transferência","Démarrer le transfert","开始传输"],
            "Stop transfer":["Detener transferencia","Parar transferência","Arrêter le transfert","停止传输"],
            "Open on another device on your local network within five minutes.":["Abre en otro dispositivo de tu red local en cinco minutos.","Abra em outro dispositivo da sua rede local em até cinco minutos.","Ouvrez sur un autre appareil de votre réseau local dans les cinq minutes.","请在五分钟内使用本地网络中的另一台设备打开。"],
            "Audio missing from TV cache":["Audio que falta en la caché de TV","Áudio ausente no cache da TV","Audio absent du cache TV","电视缓存中缺少的音频"],
            "Restored audio":["Audio restaurado","Áudio restaurado","Audio restauré","已恢复音频"],
            "Skipped items":["Elementos omitidos","Itens ignorados","Éléments ignorés","跳过的项目"],
            "backupReady":["Transferencia de copia preparada.","Transferência de backup preparada.","Transfert de sauvegarde prêt.","备份传输已准备。"],
            "backupSent":["Copia enviada.","Backup enviado.","Sauvegarde envoyée.","备份已发送。"],
            "backupRestored":["Se restauraron las fuentes sin reemplazar las existentes.","Fontes restauradas sem substituir as existentes.","Sources restaurées sans remplacer celles existantes.","已恢复音源，未替换现有音源。"],
            "backupInvalid":["Copia no válida o contraseña incorrecta.","Backup inválido ou senha incorreta.","Sauvegarde invalide ou mot de passe incorrect.","备份无效或密码错误。"],
        ]
        guard let index=["es","pt-BR","fr","zh-Hans"].firstIndex(of:copy.locale) else{return ["invalidInput":"No supported link found.","unavailable":"Source unavailable.","offline":"Offline: showing cached folders.","evicted":"Audio is no longer on this TV. Restore the exact revision.","restoreMismatch":"Exact revision does not match. Saved audio was not replaced.","lowSpace":"Insufficient storage space.","changed":"New revision. Save separately; it does not replace the earlier revision.","roleConflict":"This audio is already saved with another role. Choose its existing role or trim a separate copy.","transfer":"Audio could not be prepared.","cancelled":"Transfer cancelled.","busy":"Stop playback before continuing.","preview":"Previewing audio.","saved":"Audio saved.","ready":"Audio ready.","preparing":"Preparing audio…","backupReady":"Backup transfer ready.","backupSent":"Backup sent.","backupRestored":"Sources restored without replacing existing sources.","backupInvalid":"Invalid backup or incorrect password."][english] ?? english};return values[english]?[index] ?? english
    }
    private func button(_ title:String,_ id:String,localized:Bool=true,action:@escaping()->Void)->some View{Button(localized ? tr(title):title,action:action).buttonStyle(.bordered).focused($focus,equals:id).accessibilityIdentifier("sources-"+id)}
    private var pending:Bool{model.busy || model.transferring || localTransfer.busy}
    private var breadcrumbs:some View {
        HStack {
            ScrollView(.horizontal) {
                HStack {
                    button(model.sourceName,"root",localized:false){model.jump(to:0)}.disabled(pending || model.path.isEmpty)
                    ForEach(model.path.indices,id:\.self){index in
                        let item=model.path[index]
                        Text("›")
                        button(item.name,"crumb-"+String(index),localized:false){model.jump(to:index+1)}.disabled(pending || index+1==model.path.count)
                    }
                }
            }
            Spacer()
            if !model.path.isEmpty{button("Parent folder","parent",action:model.parent).disabled(pending)}
            button("Refresh","refresh",action:model.refresh).disabled(pending)
        }
    }
    private var fileRows:some View {
        ScrollView{VStack(alignment:.leading,spacing:12){ForEach(model.visible.indices,id:\.self){index in
            let item=model.visible[index]
            button((item.folder ? "📁  ":"")+item.name+(model.downloaded(item) ? "  ✓":""),"item-"+String(index),localized:false){model.enter(item)}.disabled(pending)
        }}}.frame(maxHeight:300).focusSection()
    }
    private var roleRow:some View {
        HStack {
            ForEach(["completeRecording","signalBed","ambience"],id:\.self){role in
                let label=role=="completeRecording" ? tr("Complete recording"):role=="signalBed" ? tr("Signal bed"):tr("Ambience")
                button((model.role==role ? "✓ ":"")+label,"role-"+role,localized:false){model.role=role;if role != "signalBed"{model.focusLevel=nil}}.disabled(pending)
            }
        }
    }
    private var focusRow:some View {
        HStack {Text(tr("Focus level"));button("−","focusDown"){if let n=model.focusLevel{model.focusLevel=n>1 ? n-1:nil}};Text(model.focusLevel.map{String($0)} ?? tr("Off")).accessibilityIdentifier("sources-focus-level");button("+","focusUp"){model.focusLevel=min(999,(model.focusLevel ?? 0)+1)}}.disabled(pending)
    }
    private var trimRow:some View {
        HStack {
            button(model.trim ? "✓ Trim on save":"Trim on save","trim"){model.trim.toggle()}
            if model.trim {
                button("−","startDown"){model.trimStart=max(0,model.trimStart-1)}
                Text("\(model.trimStart) min")
                button("+","startUp"){model.trimStart=min(model.trimEnd-1,model.trimStart+1)}
                button("−","endDown"){model.trimEnd=max(model.trimStart+1,model.trimEnd-1)}
                Text("\(model.trimEnd) min")
                button("+","endUp"){model.trimEnd=min(1440,model.trimEnd+1)}
                button(model.preferFlac ? "FLAC":"WAV","format"){model.preferFlac.toggle()}
            }
        }.disabled(pending)
    }
    private var actionRow:some View {
        HStack {
            button("Preview selected","preview"){actionReturnFocus="preview";model.action(save:false,preview:true,player:player,volume:volume,onUse:use,use:false);if !pending{actionReturnFocus=nil}}
            button("Use this session","use"){actionReturnFocus="use";model.action(save:false,preview:false,player:player,volume:volume,onUse:use,use:true);if !pending{actionReturnFocus=nil}}
            button("Save to Library","save"){actionReturnFocus="save";model.action(save:true,preview:false,player:player,volume:volume,onUse:use,use:false);if !pending{actionReturnFocus=nil}}
            button("Save and use","saveUse"){actionReturnFocus="saveUse";model.action(save:true,preview:false,player:player,volume:volume,onUse:use,use:true);if !pending{actionReturnFocus=nil}}
        }.disabled(pending || (model.offline && !model.selectedCached))
    }
    private var browsingPane:some View {
        VStack(alignment:.leading,spacing:12) {
            breadcrumbs
            Text(privacyNotice).font(.system(size:19)).lineLimit(3)
            TextField(tr("Search loaded folders"),text:$model.query).focused($focus,equals:"search").accessibilityIdentifier("sources-search").disabled(pending)
            fileRows
            if model.selected != nil {
                TextField(tr("Title"),text:$model.title).focused($focus,equals:"title").accessibilityIdentifier("sources-title").disabled(pending)
                roleRow
                if model.role=="signalBed"{focusRow}
                trimRow
                if model.trim {Text(tr("Trim keeps only the selected portion. The full file downloads first. Back up clips while cached; restore the clip if TV storage is cleared.")).font(.system(size:19)).lineLimit(3)}
                actionRow
            }
        }
    }
    private var reviewPane:some View {
        ScrollView {
            ForEach($model.reviews){$row in
                VStack(alignment:.leading,spacing:12) {
                    TextField(tr("Label"),text:$row.label)
                    if row.access == .separateKey{SecureField(tr("Folder key"),text:$row.key)}
                    if row.access == .password{SecureField(tr("Password"),text:$row.password)}
                    HStack {
                        button(row.selected ? "✓ Selected":"Select","select-"+row.id.uuidString){row.selected.toggle()}
                        button("Browse once","browse-"+row.id.uuidString){model.browse(row)}.disabled(!row.supplied || pending)
                    }
                }
            }
        }.frame(maxHeight:300)
    }
    private var backupPane:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack{button("Export backup","backupExport"){backupMode=1}.disabled(pending);button("Restore backup","backupRestore"){backupMode=2}.disabled(pending)}
            if backupMode != 0 && !localTransfer.busy {
                SecureField(tr("Backup password"),text:$backupPassword).focused($focus,equals:"backupPassword")
                if backupMode==1{SecureField(tr("Repeat password"),text:$backupConfirm).focused($focus,equals:"backupConfirm")}
                button("Start transfer","backupStart"){let password=backupPassword;backupPassword="";backupConfirm="";if backupMode==1{model.exportBackup(password:password,transfer:localTransfer)}else{model.restoreBackup(password:password,transfer:localTransfer)}}.disabled(pending || !(12...256).contains(backupPassword.utf16.count) || backupMode==1 && backupPassword != backupConfirm)
            }
            if localTransfer.busy {
                Text(tr("Open on another device on your local network within five minutes.")).font(.system(size:22))
                Text(localTransfer.address).font(.system(size:21)).lineLimit(2)
                if !localTransfer.address.isEmpty,let qr=CIFilter(name:"CIQRCodeGenerator",parameters:["inputMessage":Data(localTransfer.address.utf8)])?.outputImage{Image(uiImage:UIImage(ciImage:qr.transformed(by:CGAffineTransform(scaleX:6,y:6)))).interpolation(.none).resizable().frame(width:160,height:160)}
                if localTransfer.total>0{ProgressView(value:Double(localTransfer.done),total:Double(localTransfer.total))}
                button("Stop transfer","backupStop"){localTransfer.stop()}
            }
            if model.backupOmitted>0{Text(tr("Audio missing from TV cache")+": \(model.backupOmitted)")}
            if model.restoredAudio>0 || model.skippedAudio>0{Text(tr("Restored audio")+": \(model.restoredAudio) · "+tr("Skipped items")+": \(model.skippedAudio)")}
        }
    }
    private var savedPane:some View {
        VStack(alignment:.leading,spacing:15) {
            Text(privacyNotice).font(.system(size:22)).fixedSize(horizontal:false,vertical:true)
            TextField(tr("Paste folder links"),text:$model.raw).focused($focus,equals:"links").disabled(pending)
            button("Review links","review",action:model.review).disabled(pending)
            if !model.reviews.isEmpty{reviewPane;button("Save selected sources","saveSources",action:model.saveSelected).disabled(pending)}
            backupPane
            ScrollView{ForEach(model.bookmarks){bookmark in
                HStack {
                    button(bookmark.label ?? "MEGA","saved-"+bookmark.id,localized:false){model.browse(bookmark)}
                    button("Remove source","remove-"+bookmark.id){model.remove(bookmark)}
                }.disabled(pending)
            }}.focusSection()
        }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:20){
            HStack {
                Text(model.sourceName.isEmpty ? tr("Sources"):model.sourceName).font(.system(size:42,weight:.bold));Spacer()
                button("Done","done"){model.close(player:player);close()}.disabled(pending)
            }
            if model.browsing{browsingPane}else{savedPane}
            if model.transferring{
                ProgressView(value:Double(model.received),total:Double(max(1,model.total)))
                Text("\(model.received/1_048_576)/\(model.total/1_048_576) MiB")
                button("Cancel transfer","cancel",action:model.cancel)
            }else if model.busy{ProgressView()}
            if player.sourcePreviewActive{button("Stop preview","stopPreview"){player.stop()}}
            if !model.status.isEmpty{Text(tr(model.status)).font(.system(size:24)).accessibilityIdentifier("sources-status")}
            Spacer(minLength:0)
        }.padding(.horizontal,80).padding(.vertical,40)
        .task{await model.load();focus=model.browsing ? "refresh":"links"}
        .onChange(of:model.browsing){_,value in focus=value ? "refresh":"links"}
        .onChange(of:model.path.count){_,_ in if model.browsing{focus=model.visible.isEmpty ? "refresh":"item-0"}}
        .onChange(of:model.transferring){_,value in if value{focus="cancel"}}
        .onChange(of:pending){_,value in if !value,let action=actionReturnFocus{focus=action;actionReturnFocus=nil}}
        .onChange(of:phase){_,value in if value == .background{localTransfer.stop()}}
        .onDisappear{localTransfer.stop()}
        .onExitCommand{if !pending{if model.browsing{model.close(player:player)}else{close()}}}
    }
}
#if DEBUG && targetEnvironment(simulator) && OCF_TV_MEGA_TEST
/// Actual TV-only durable storage test. Never opens a provider or user store.
@MainActor enum TVPrivateSourcesStorageProof {
    static func run(stage:(String)->Void)async throws {
        stage("prepare")
        let suiteName="ocf.tv.sources.synthetic."+UUID().uuidString,key="synthetic.encrypted.bookmarks"
        guard let defaults=UserDefaults(suiteName:suiteName) else{throw TVSourceError.unavailable}
        defer{defaults.removePersistentDomain(forName:suiteName)}
        let work=FileManager.default.temporaryDirectory.appendingPathComponent("ocf-tv-eviction-"+UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:work,withIntermediateDirectories:false);defer{try? FileManager.default.removeItem(at:work)}
        let cache=work.appendingPathComponent("media-cache",isDirectory:true),transfer=work.appendingPathComponent("synthetic-transfer",isDirectory:true)
        try FileManager.default.createDirectory(at:transfer,withIntermediateDirectories:false)
        // One second of synthetic PCM silence in a valid WAV, no music or
        // external media; actual engine decode and offline playback can run.
        func fixture(_ sample:Int16)->Data{var data=Data();func text(_ s:String){data.append(contentsOf:s.utf8)};func u16(_ n:UInt16){var v=n.littleEndian;withUnsafeBytes(of:&v){data.append(contentsOf:$0)}};func u32(_ n:UInt32){var v=n.littleEndian;withUnsafeBytes(of:&v){data.append(contentsOf:$0)}};text("RIFF");u32(36+48_000*4);text("WAVEfmt ");u32(16);u16(1);u16(2);u32(48_000);u32(192_000);u16(4);u16(16);text("data");u32(48_000*4);for _ in 0..<(48_000*2){u16(UInt16(bitPattern:sample))};return data}
        let input=transfer.appendingPathComponent("synthetic.wav"),payload=fixture(0);try payload.write(to:input)
        stage("save-initial")
        let registry=TVManagedAudioStore(root:cache,durable:true,defaults:defaults,domainName:suiteName)
        let saved=try await registry.save(input:input,transferRoot:transfer,title:"Synthetic Focus 12",role:"signalBed",format:"wav",seconds:1,focusLevel:12)
        var prefs=TVVisualAudioPreferences();prefs.bed=saved.offer.key;let recipe=prefs.encode()!;defaults.set(recipe,forKey:"synthetic.recipe")
        stage("bookmark-encrypt")
        let store=try AppleSourceBookmarkStore(tvDefaults:defaults,domainName:suiteName,storageKey:key)
        let clear=Data("{\"item\":\"synthetic\",\"revision\":\"one\",\"audio\":\"\(saved.offer.key)\"}".utf8)
        try store.replace(clear);guard let before=defaults.data(forKey:key),before.range(of:clear)==nil else{throw TVSourceError.invalidInput}
        stage("initial-verify")
        guard let verified=TVVisualAudioLibrary.verify([saved],preferences:prefs) else{throw TVSourceError.transfer}
        stage("initial-playback")
        let player=TVPlayback();guard player.startGuidedMix(verified,prefs:prefs,scene:"synthetic-offline",volume:0) else{throw TVSourceError.transfer};player.stop()
        // Simulate OS media cache eviction and reconstruct app consumers.
        stage("evict-cache")
        try FileManager.default.removeItem(at:cache)
        stage("bookmark-read")
        let reopened=try AppleSourceBookmarkStore(tvDefaults:defaults,domainName:suiteName,storageKey:key)
        guard try reopened.read()==clear,defaults.string(forKey:"synthetic.recipe")==recipe,TVVisualAudioLibrary.managedMetadata(defaults:defaults).first?.key==saved.offer.key,TVVisualAudioLibrary.verify([saved],preferences:prefs)==nil else{throw TVSourceError.transfer}
        stage("capacity-rejection")
        do{try reopened.replace(Data(repeating:1,count:262145));throw TVSourceError.invalidInput}catch AppleSourceStorageError.lowSpace{}
        guard defaults.data(forKey:key)==before else{throw TVSourceError.transfer}
        stage("revision-check")
        let binding=[(item:"item",revision:"r1",key:saved.offer.key)]
        guard TVSourceRevisionState.classify(item:"item",revision:"r1",saved:binding,available:{_ in false}) == .evicted,TVSourceRevisionState.classify(item:"item",revision:"r2",saved:binding,available:{_ in false}) == .changed else{throw TVSourceError.transfer}
        stage("restore-identity")
        let recreated=TVManagedAudioStore(root:cache,durable:true,defaults:defaults,domainName:suiteName)
        let changed=transfer.appendingPathComponent("different.wav");try fixture(1).write(to:changed)
        do{_ = try await recreated.save(input:changed,transferRoot:transfer,title:"Synthetic Focus 12",role:"signalBed",format:"wav",seconds:1,focusLevel:12,expectedKey:saved.offer.key);throw TVSourceError.invalidInput}catch TVRecordingError.identity{}
        stage("restore-matching")
        let restored=try await recreated.save(input:input,transferRoot:transfer,title:"Synthetic Focus 12",role:"signalBed",format:"wav",seconds:1,focusLevel:12,expectedKey:saved.offer.key)
        stage("restored-playback")
        guard restored.offer.key==prefs.bed,let reverified=TVVisualAudioLibrary.verify([restored],preferences:prefs) else{throw TVSourceError.transfer};guard player.startGuidedMix(reverified,prefs:prefs,scene:"synthetic-offline",volume:0) else{throw TVSourceError.transfer};player.stop()
        // Exercise the same cached-selection path as the actual Sources UI.
        // Preview/use leave saved details alone; explicit Save edits only
        // metadata and preserves the exact bytes, key and recipe binding.
        stage("cached-use")
        let registryBefore=TVManagedAudioStore.registryData(root:cache,defaults:defaults)
        let used=try await TVPrivateSourcesModel.reuseCached(restored,save:false,title:"Unsaved test title",focusLevel:15,store:recreated)
        guard used.offer==restored.offer,TVManagedAudioStore.registryData(root:cache,defaults:defaults)==registryBefore else{throw TVSourceError.transfer}
        stage("cached-edit")
        let edited=try await TVPrivateSourcesModel.reuseCached(restored,save:true,title:"Synthetic edited bed",focusLevel:15,store:recreated)
        guard edited.offer.key==restored.offer.key,edited.offer.displayTitle=="Focus 15 · Synthetic edited bed",edited.offer.sha==restored.offer.sha,edited.url==restored.url,try Data(contentsOf:edited.url)==payload,TVVisualAudioLibrary.managedMetadata(defaults:defaults).first?.title=="Synthetic edited bed",TVVisualAudioLibrary.managedMetadata(defaults:defaults).first?.focusLevel==15,prefs.bed==edited.offer.key else{throw TVSourceError.transfer}
        stage("conflict-check")
        _=try await recreated.save(input:changed,transferRoot:transfer,title:"Synthetic existing title",role:"signalBed",format:"wav",seconds:1,focusLevel:10)
        let beforeConflict=TVManagedAudioStore.registryData(root:cache,defaults:defaults)
        do{_ = try await TVPrivateSourcesModel.reuseCached(edited,save:true,title:"synthetic EXISTING title",focusLevel:21,store:recreated);throw TVSourceError.invalidInput}catch TVRecordingError.identity{}
        guard TVManagedAudioStore.registryData(root:cache,defaults:defaults)==beforeConflict,try Data(contentsOf:edited.url)==payload else{throw TVSourceError.transfer}
        try await trimmedBackup(payload:payload,stage:stage)
    }

    private static func trimmedBackup(payload:Data,stage:(String)->Void)async throws {
        stage("trim-prepare")
        let suite="ocf.tv.trim.synthetic."+UUID().uuidString
        guard let defaults=UserDefaults(suiteName:suite) else{throw TVSourceError.unavailable}
        defer{defaults.removePersistentDomain(forName:suite)}
        let work=FileManager.default.temporaryDirectory.appendingPathComponent("ocf-tv-trim-"+UUID().uuidString,isDirectory:true)
        try FileManager.default.createDirectory(at:work,withIntermediateDirectories:false)
        defer{try? FileManager.default.removeItem(at:work)}
        let cache=work.appendingPathComponent("media-cache",isDirectory:true),transfer=work.appendingPathComponent("transfer",isDirectory:true),backup=work.appendingPathComponent("backup",isDirectory:true),missing=work.appendingPathComponent("missing-backup",isDirectory:true),review=work.appendingPathComponent("review",isDirectory:true)
        for dir in [transfer,backup,missing,review]{try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:false)}
        let input=transfer.appendingPathComponent("synthetic.wav");try payload.write(to:input)
        let prepared=try TVPrivateSourcesModel.prepareSyntheticTrimForProof(input:input,root:transfer,bytes:Int64(payload.count))
        guard prepared.url != input,abs(prepared.seconds-0.5)<=0.000001,try Data(contentsOf:input)==payload else{throw TVSourceError.transfer}
        stage("trim-save")
        let registry=TVManagedAudioStore(root:cache,durable:true,defaults:defaults,domainName:suite)
        let saved=try await registry.save(input:prepared.url,transferRoot:transfer,title:"Synthetic trimmed Focus 15",role:"signalBed",format:prepared.format,seconds:prepared.seconds,focusLevel:15)
        let originalTrim=try Data(contentsOf:saved.url)
        guard saved.offer.bytes<Int64(payload.count),TVVisualAudioLibrary.verifyAsset(saved) else{throw TVSourceError.transfer}
        var prefs=TVVisualAudioPreferences();prefs.bed=saved.offer.key
        guard let recipe=prefs.encode(),TVVisualAudioLibrary.verify([saved],preferences:prefs) != nil else{throw TVSourceError.transfer}
        defaults.set(recipe,forKey:"synthetic.trim.recipe")
        stage("trim-backup-cached")
        let password="synthetic-only-backup-password",clear=Data("{\"version\":1,\"rows\":[]}".utf8)
        let envelope=try AppleSourceBookmarkStore.sealBackup(clear,password:password)
        let archived=try TVNativeBackup.makeSyntheticStorageProof(envelope:envelope,output:backup,root:cache,defaults:defaults)
        guard archived.missing==0 else{throw TVSourceError.transfer}
        stage("trim-evict")
        try FileManager.default.removeItem(at:cache)
        guard defaults.string(forKey:"synthetic.trim.recipe")==recipe,TVVisualAudioLibrary.verify([saved],preferences:prefs)==nil,TVVisualAudioLibrary.managedMetadata(defaults:defaults,rootOverride:cache).first?.key==saved.offer.key else{throw TVSourceError.transfer}
        let omitted=try TVNativeBackup.makeSyntheticStorageProof(envelope:envelope,output:missing,root:cache,defaults:defaults)
        guard omitted.missing==1 else{throw TVSourceError.transfer}
        stage("trim-no-substitution")
        let reopened=TVManagedAudioStore(root:cache,durable:true,defaults:defaults,domainName:suite)
        do{_ = try await reopened.save(input:input,transferRoot:transfer,title:saved.offer.title,role:saved.offer.role,format:"wav",seconds:1,focusLevel:15,expectedKey:saved.offer.key);throw TVSourceError.invalidInput}catch TVRecordingError.identity{}
        guard TVVisualAudioLibrary.verify([saved],preferences:prefs)==nil else{throw TVSourceError.transfer}
        stage("trim-backup-restore")
        let inspected=try TVNativeBackup.inspect(archive:archived.file,stage:review)
        guard inspected.media.count==1,let media=inspected.media.first,let protected=inspected.envelope,try AppleSourceBookmarkStore.openBackup(protected,password:password)==clear,media.key==saved.offer.key,media.title==saved.offer.title,media.role==saved.offer.role,media.level==15,abs(media.seconds-prepared.seconds)<=0.000001 else{throw TVSourceError.transfer}
        let restored=try await reopened.save(input:media.file,transferRoot:review,title:media.title,role:media.role,format:media.format,seconds:media.seconds,focusLevel:media.level,expectedKey:media.key)
        guard restored.offer==saved.offer,try Data(contentsOf:restored.url)==originalTrim,TVVisualAudioLibrary.verify([restored],preferences:prefs) != nil,defaults.string(forKey:"synthetic.trim.recipe")==recipe else{throw TVSourceError.transfer}
    }
}
#endif
#endif
