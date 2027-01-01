// SPDX-License-Identifier: Apache-2.0
// Native tvOS Sources UI. Product admission requires the same shared Apple
// SDK bridge and secure bookmark storage; there is no simulated provider.
#if OCF_TV_MEGA_DEV && OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import Foundation
import CryptoKit
import Combine
import SwiftUI

private enum TVSourceError: Error { case invalidInput, unavailable, transfer, lowSpace, cancelled }
private struct TVSourceItem: Codable,Identifiable,Sendable {
    let id:String;let revision:String;let name:String;let folder:Bool;let bytes:Int64
    var supported:Bool{folder || ["flac","wav","mp3","m4a","ogg"].contains((name as NSString).pathExtension.lowercased())}
    init(_ map:[String:Any])throws{guard let id=map["id"] as? String,!id.isEmpty,id.count<=256,let revision=map["revision"] as? String,!revision.isEmpty,revision.count<=256,let name=map["name"] as? String,!name.isEmpty,name.count<=1024,let folder=map["folder"] as? Bool,let bytes=map["bytes"] as? Int64,bytes>=0 else{throw TVSourceError.invalidInput};self.id=id;self.revision=revision;self.name=name;self.folder=folder;self.bytes=bytes}
}
private struct TVSourceDownload:Codable,Sendable{let item:String;let revision:String;let audio:String;let role:String}
private struct TVSourceCache:Codable,Sendable{let parent:String?;let items:[TVSourceItem]}
private struct TVSourceBookmark:Codable,Identifiable,Sendable {
    let id:String;let provider:String;let label:String?;let link:String;let key:String?;let password:String?;var downloads:[TVSourceDownload];var cache:[TVSourceCache]
    init(_ review:TVSourceReview){id=UUID().uuidString.replacingOccurrences(of:"-",with:"").lowercased();provider="mega";label=review.label;link=review.link;key=review.access == .separateKey ? review.key:nil;password=review.access == .password ? review.password:nil;downloads=[];cache=[]}
}
private struct TVSourceBookmarkDocument:Codable{let version:Int;var rows:[TVSourceBookmark]}
private actor TVSourceBookmarks {
    let store:AppleSourceBookmarkStore
    init(directory:URL)throws{store=try AppleSourceBookmarkStore(directory:directory)}
    private func decode(_ data:Data)throws->[TVSourceBookmark]{
        guard data.count<=4_194_304 else{throw TVSourceError.invalidInput};let document=try JSONDecoder().decode(TVSourceBookmarkDocument.self,from:data)
        guard document.version==1,document.rows.count<=100,Set(document.rows.map(\.id)).count==document.rows.count else{throw TVSourceError.invalidInput}
        for bookmark in document.rows {
            guard bookmark.id.range(of:#"^[a-f0-9]{32}$"#,options:.regularExpression) != nil,bookmark.provider=="mega",let requirement=TVSourceReview.recognize(bookmark.link),(requirement == .embeddedKey && bookmark.key==nil && bookmark.password==nil || requirement == .separateKey && !(bookmark.key ?? "").isEmpty && bookmark.password==nil || requirement == .password && !(bookmark.password ?? "").isEmpty && bookmark.key==nil),bookmark.downloads.count<=10000,bookmark.cache.reduce(0,{$0+$1.items.count})<=10000 else{throw TVSourceError.invalidInput}
            var revisions=Set<String>();for row in bookmark.downloads{guard row.audio.range(of:#"^[a-f0-9]{64}\.(wav|flac|mp3)$"#,options:.regularExpression) != nil,["signalBed","ambience","completeRecording"].contains(row.role),!row.item.isEmpty,!row.revision.isEmpty,revisions.insert(row.item+"\n"+row.revision).inserted else{throw TVSourceError.invalidInput}}
            var parents=Set<String?>();for bucket in bookmark.cache{guard parents.insert(bucket.parent).inserted,Set(bucket.items.map(\.id)).count==bucket.items.count,bucket.items.allSatisfy({!$0.id.isEmpty && !$0.revision.isEmpty && $0.bytes>=0}) else{throw TVSourceError.invalidInput}}
        };return document.rows
    }
    func read()throws->[TVSourceBookmark]{guard let data=try store.read() else{return []};return try decode(data)}
    func replace(_ rows:[TVSourceBookmark])throws{guard rows.count<=100 else{throw TVSourceError.lowSpace};let data=try JSONEncoder().encode(TVSourceBookmarkDocument(version:1,rows:rows));guard data.count<=4_194_304 else{throw TVSourceError.lowSpace};_ = try decode(data);try store.replace(data)}
    func save(_ reviews:[TVSourceReview])throws->[TVSourceBookmark]{var rows=try read();for review in reviews where review.selected && review.supplied{if !rows.contains(where:{$0.link==review.link}){rows.append(TVSourceBookmark(review))}};try replace(rows);return rows}
    func remove(_ id:String)throws->[TVSourceBookmark]{var rows=try read();rows.removeAll{$0.id==id};try replace(rows);return rows}
    func remember(_ bookmarkID:String,item:TVSourceItem,local:TVVisualAudioLocal)throws{var rows=try read();guard let index=rows.firstIndex(where:{$0.id==bookmarkID}) else{return};if let old=rows[index].downloads.first(where:{$0.item==item.id && $0.revision==item.revision}){guard old.audio==local.offer.key,old.role==local.offer.role else{throw TVSourceError.invalidInput};return};rows[index].downloads.append(TVSourceDownload(item:item.id,revision:item.revision,audio:local.offer.key,role:local.offer.role));try replace(rows)}
    func cache(_ id:String,parent:String?,items:[TVSourceItem])throws{var rows=try read();guard let index=rows.firstIndex(where:{$0.id==id}) else{return};rows[index].cache.removeAll{$0.parent==parent};rows[index].cache.append(TVSourceCache(parent:parent,items:items));try replace(rows)}
    /// Portable encrypted aggregate is Android-compatible and omits cached
    /// private remote listings. Only an explicit transfer destination may
    /// deliver this sealed envelope; no plaintext backup path exists.
    func export(password:String)throws->Data{var rows=try read();for i in rows.indices{rows[i].cache=[]};var data=try JSONEncoder().encode(TVSourceBookmarkDocument(version:1,rows:rows));defer{data.resetBytes(in:0..<data.count)};return try AppleSourceBookmarkStore.sealBackup(data,password:password)}
    func restore(_ envelope:Data,password:String)throws->Int{var plain=try AppleSourceBookmarkStore.openBackup(envelope,password:password);defer{plain.resetBytes(in:0..<plain.count)};let incoming=try decode(plain);var current=try read(),added=0
        for row in incoming{if let i=current.firstIndex(where:{$0.link==row.link}){guard current[i].key==row.key,current[i].password==row.password else{continue};for d in row.downloads where !current[i].downloads.contains(where:{$0.item==d.item && $0.revision==d.revision}){current[i].downloads.append(d)}}else{guard !current.contains(where:{$0.id==row.id}) else{continue};var clean=row;clean.cache=[];current.append(clean);added+=1}};try replace(current);return added}

}
/// Synchronous shared SDK wrapper is used only on detached utility tasks.
/// No Flutter bridge or alternate downloader is instantiated on tvOS.
private final class TVSourceSession:@unchecked Sendable {
    let handle:OCFSourceTransport;let root:URL
    init(root:URL)throws{self.root=root;guard !FileManager.default.fileExists(atPath:root.path) else{throw TVSourceError.invalidInput};try AppleSourceBookmarkStore.privateDirectory(root);guard let handle=OCFSourceTransport(privateSessionDirectory:root) else{try? FileManager.default.removeItem(at:root);throw TVSourceError.unavailable};self.handle=handle}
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
    private var session:TVSourceSession?;private var current:TVSourceBookmark?;private var staged:TVSourceStagedFile?;private var stagedIdentity:String?;private var preparedExtra:URL?;private var task:Task<Void,Never>?
    private let store:TVSourceBookmarks?
    init(){let base=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first?.appendingPathComponent("OCFPrivateSources",isDirectory:true);store=base.flatMap{try? TVSourceBookmarks(directory:$0)}}
    func review(){reviews=TVSourceReview.parse(raw);raw="";status=reviews.isEmpty ? "invalidInput":""}
    func load()async{do{if let store{bookmarks=try await store.read()}}catch{status="unavailable"}}
    func saveSelected(){let selected=reviews.filter{$0.selected};guard !busy,!selected.isEmpty,selected.allSatisfy({$0.supplied}),let store else{status="invalidInput";return};busy=true;let rows=reviews;Task{do{bookmarks=try await store.save(rows);reviews=[];status=""}catch{status="unavailable"};busy=false}}
    fileprivate func browse(_ review:TVSourceReview){guard review.supplied else{return};open(TVSourceBookmark(review),saved:false)}
    fileprivate func browse(_ bookmark:TVSourceBookmark){open(bookmark,saved:true)}
    fileprivate func remove(_ bookmark:TVSourceBookmark){guard !busy,let store else{return};busy=true;Task{do{bookmarks=try await store.remove(bookmark.id)}catch{status="unavailable"};busy=false}}
    private func open(_ bookmark:TVSourceBookmark,saved:Bool,parent:String?=nil,next:[TVSourceItem]=[]){guard !busy,session==nil,let base=FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first else{return};busy=true;offline=false;status="";sourceName=bookmark.label ?? "MEGA";current=saved ? bookmark:nil;let root=base.appendingPathComponent("OCFSourceTransfer-"+UUID().uuidString,isDirectory:true)
        task=Task{do{let opened=try await Task.detached(priority:.utility){let value=try TVSourceSession(root:root);do{try value.open(bookmark);return (value,try value.list(parent))}catch{value.close();throw error}}.value;session=opened.0;items=opened.1;path=next;selected=nil;reviews=[];if saved,let store{try? await store.cache(bookmark.id,parent:parent,items:opened.1)}}catch{if saved,let cached=bookmark.cache.first(where:{$0.parent==parent}){offline=true;items=cached.items;path=next;selected=nil;reviews=[];status="offline"}else{status="unavailable";sourceName=""}};busy=false;task=nil}}
    fileprivate func enter(_ item:TVSourceItem){guard item.folder else{select(item);return};list(parent:item.id,next:path+[item])}
    func parent(){if !path.isEmpty{jump(to:path.count-1)}}
    func jump(to depth:Int){guard depth>=0,depth<path.count else{return};let next=Array(path.prefix(depth));list(parent:next.last?.id,next:next)}
    func refresh(){if offline,let bookmark=current{open(bookmark,saved:true,parent:path.last?.id,next:path)}else{list(parent:path.last?.id,next:path,refresh:true)}}
    private func list(parent:String?,next:[TVSourceItem],refresh:Bool=false){guard !busy,!transferring else{return};if offline{if let cached=current?.cache.first(where:{$0.parent==parent}){items=cached.items;path=next;selected=nil;query="";status="offline"}else{status="unavailable"};return};guard let session else{return};busy=true;status="";task=Task{do{let result=try await Task.detached(priority:.utility){if refresh{try session.refresh()};return try session.list(parent)}.value;items=result;path=next;selected=nil;query="";if let bookmark=current,let store{try? await store.cache(bookmark.id,parent:parent,items:result)}}catch{status="unavailable"};busy=false;task=nil}}
    fileprivate func select(_ item:TVSourceItem){guard !busy,!transferring,!item.folder,item.supported else{return};selected=item;title=String(item.name.prefix(120));focusLevel=nil;role="completeRecording";trim=false;status=""}
    var browsing:Bool{session != nil || offline}
    fileprivate var visible:[TVSourceItem]{items.filter{$0.supported && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query))}.sorted{if $0.folder != $1.folder{return $0.folder};return $0.name.localizedStandardCompare($1.name) == .orderedAscending}}
    fileprivate func downloaded(_ item:TVSourceItem)->Bool{if stagedIdentity==item.id+"\n"+item.revision{return staged != nil};guard let row=current?.downloads.first(where:{$0.item==item.id && $0.revision==item.revision}),let root=TVVisualAudioLibrary.root else{return false};return FileManager.default.fileExists(atPath:root.appendingPathComponent(row.audio).path)}
    func cancel(){session?.cancel();task?.cancel()}
    func close(player:TVPlayback){guard !transferring,!busy else{return};if player.sourcePreviewActive{player.stop()};if player.active && staged != nil{return};let old=session,file=staged;session=nil;staged=nil;stagedIdentity=nil;preparedExtra=nil;items=[];path=[];query="";selected=nil;sourceName="";current=nil;offline=false;Task.detached(priority:.utility){if let file{old?.dispose(file)};old?.close()}}
    func action(save:Bool,preview:Bool,player:TVPlayback,volume:Int,onUse:@escaping (TVVisualAudioLocal)->Void,use:Bool){
        guard !busy,!transferring,let session,let item=selected,title.count<=120,!title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{return};if player.sourcePreviewActive{player.stop()};guard !player.active else{status="busy";return};let identity=item.id+"\n"+item.revision;let cached=stagedIdentity==identity ? staged:nil
        if cached==nil,let staged{session.dispose(staged);self.staged=nil;stagedIdentity=nil}
        if let extra=preparedExtra{try? FileManager.default.removeItem(at:extra);preparedExtra=nil}
        if cached==nil{do{try session.prepareDownload()}catch{status="transfer";return}}
        transferring=cached==nil;busy=cached != nil;received=cached?.bytes ?? 0;total=item.bytes;status="";let selectedRole=role,selectedTitle=title,selectedLevel=focusLevel,range=trim ? (Double(trimStart*60),Double(trimEnd*60)):nil,flac=preferFlac,bookmark=current
        task=Task{do{
            // A prepared native transfer must execute even after cancellation,
            // so the shared transport can publish its terminal cleanup receipt.
            let file:TVSourceStagedFile
            if let cached {file=cached}else{file=try await Task.detached(priority:.utility){try session.transfer(item){received,total in Task{@MainActor in self.received=received;self.total=total}}}.value}
            guard !Task.isCancelled else{session.dispose(file);throw TVSourceError.cancelled};staged=file;stagedIdentity=identity;transferring=false;busy=true;status="preparing"
            let prepared=try await Task.detached(priority:.utility){try Self.prepare(file,root:session.root,originalName:item.name,trim:(save ? range:nil),preferFlac:flac)}.value
            if prepared.url != file.url {preparedExtra=prepared.url}
            if preview{guard !player.active,player.startSourcePreview(TVPrivatePreviewReceipt(url:prepared.url,duration:prepared.seconds),volume:volume) else{throw TVSourceError.transfer};status="preview"}
            else if save{guard let store=TVManagedAudioStore.shared else{throw TVSourceError.unavailable};let local=try await store.save(input:prepared.url,transferRoot:session.root,title:selectedTitle,role:selectedRole,format:prepared.format,seconds:prepared.seconds,focusLevel:selectedLevel);if let bookmark,range==nil,let store=self.store{try await store.remember(bookmark.id,item:item,local:local);bookmarks=try await store.read();current=bookmarks.first{$0.id==bookmark.id}};status="saved";if use{onUse(local)};session.dispose(file);staged=nil;stagedIdentity=nil;if let extra=preparedExtra{try? FileManager.default.removeItem(at:extra);preparedExtra=nil}}
            else{let local=try await Self.ephemeral(prepared,role:selectedRole,title:selectedTitle,level:selectedLevel);status="ready";onUse(local)}
        }catch{if let file=staged{session.dispose(file);staged=nil;stagedIdentity=nil;if let extra=preparedExtra{try? FileManager.default.removeItem(at:extra);preparedExtra=nil}};status=Task.isCancelled ? "cancelled":"transfer"};transferring=false;busy=false;task=nil}
    }
    private struct Prepared:Sendable{let url:URL;let format:String;let seconds:Double}
    private nonisolated static func prepare(_ file:TVSourceStagedFile,root:URL,originalName:String,trim:(Double,Double)?,preferFlac:Bool)throws->Prepared{
        var url=file.url,format=(originalName as NSString).pathExtension.lowercased()
        if ["m4a","ogg"].contains(format){let target=root.appendingPathComponent(UUID().uuidString+".wav");let result=url.path.withCString{s in target.path.withCString{d in ocf_normalize_selected_audio(s,d,format=="ogg" ? 1:0)}};guard result==0 else{throw TVSourceError.transfer};url=target;format="wav"}
        guard ["flac","wav","mp3"].contains(format) else{throw TVSourceError.invalidInput};var seconds=url.path.withCString{ocf_file_duration($0)};guard seconds.isFinite,seconds>0 else{throw TVSourceError.transfer}
        if let trim{guard trim.0>=0,trim.1>trim.0,trim.1<=seconds+0.000001 else{throw TVSourceError.invalidInput};var target=root.appendingPathComponent(UUID().uuidString+".flac");let result=preferFlac ? url.path.withCString{s in target.path.withCString{d in ocf_extract_source_flac(s,d,trim.0,trim.1)}}:1;if result==1{target=root.appendingPathComponent(UUID().uuidString+".wav");guard url.path.withCString({s in target.path.withCString{d in ocf_extract_clip(s,d,trim.0,trim.1)}})==0 else{throw TVSourceError.transfer};format="wav"}else{guard result==0 else{throw TVSourceError.transfer};format="flac"};url=target;seconds=url.path.withCString{ocf_file_duration($0)};guard seconds.isFinite,seconds>0 else{throw TVSourceError.transfer}}
        return Prepared(url:url,format:format,seconds:seconds)
    }
    private nonisolated static func ephemeral(_ prepared:Prepared,role:String,title:String,level:Int?)async throws->TVVisualAudioLocal{
        let handle=try FileHandle(forReadingFrom:prepared.url);defer{try? handle.close()};var hash=SHA256();var bytes:Int64=0;while let chunk=try handle.read(upToCount:1<<20),!chunk.isEmpty{try Task.checkCancellation();hash.update(data:chunk);bytes+=Int64(chunk.count)};let digest=hash.finalize().map{String(format:"%02x",$0)}.joined();let offer=TVVisualAudioOffer(key:digest+"."+prepared.format,title:title,role:role,sha:digest,bytes:bytes,seconds:prepared.seconds,origin:"managed",focusLevel:level);guard offer.valid else{throw TVSourceError.invalidInput};return TVVisualAudioLocal(offer:offer,url:prepared.url)
    }
}

@MainActor
struct TVPrivateSourcesView:View {
    @ObservedObject var model:TVPrivateSourcesModel;@ObservedObject var player:TVPlayback;let copy:TVContent;let volume:Int;let close:()->Void;let use:(TVVisualAudioLocal)->Void
    @FocusState private var focus:String?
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
            "offline":["Sin conexión: mostrando carpetas guardadas.","Off-line: mostrando pastas salvas.","Hors ligne : affichage des dossiers enregistrés.","离线：正在显示已保存的文件夹。"],
            "unavailable":["La fuente no está disponible.", "A fonte não está disponível.", "La source est indisponible.", "音源不可用。"],
            "transfer":["No se pudo preparar el audio.", "Não foi possível preparar o áudio.", "Impossible de préparer l’audio.", "无法准备音频。"],
            "cancelled":["Transferencia cancelada.", "Transferência cancelada.", "Transfert annulé.", "传输已取消。"],
            "busy":["Detén la reproducción antes de continuar.", "Pare a reprodução antes de continuar.", "Arrêtez la lecture avant de continuer.", "请先停止播放。"],
            "preview":["Preescuchando audio.", "Prévia em reprodução.", "Aperçu en cours.", "正在预览。"],
            "saved":["Audio guardado.", "Áudio salvo.", "Audio enregistré.", "音频已保存。"],
            "ready":["Audio preparado.", "Áudio preparado.", "Audio prêt.", "音频已准备。"],
            "preparing":["Preparando audio…", "Preparando áudio…", "Préparation de l’audio…", "正在准备音频…"],
        ]
        guard let index=["es","pt-BR","fr","zh-Hans"].firstIndex(of:copy.locale) else{return ["invalidInput":"No supported link found.","unavailable":"Source unavailable.","offline":"Offline: showing cached folders.","transfer":"Audio could not be prepared.","cancelled":"Transfer cancelled.","busy":"Stop playback before continuing.","preview":"Previewing audio.","saved":"Audio saved.","ready":"Audio ready.","preparing":"Preparing audio…"][english] ?? english};return values[english]?[index] ?? english
    }
    private func button(_ title:String,_ id:String,localized:Bool=true,action:@escaping()->Void)->some View{Button(localized ? tr(title):title,action:action).buttonStyle(.bordered).focused($focus,equals:id).accessibilityIdentifier("sources-"+id)}
    private var pending:Bool{model.busy || model.transferring}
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
        HStack {Text(tr("Focus level"));button("−","focusDown"){if let n=model.focusLevel{model.focusLevel=n>1 ? n-1:nil}};Text(model.focusLevel.map{String($0)} ?? tr("Off"));button("+","focusUp"){model.focusLevel=min(99,(model.focusLevel ?? 0)+1)}}.disabled(pending)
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
            button("Preview selected","preview"){model.action(save:false,preview:true,player:player,volume:volume,onUse:use,use:false)}
            button("Use this session","use"){model.action(save:false,preview:false,player:player,volume:volume,onUse:use,use:true)}
            button("Save to Library","save"){model.action(save:true,preview:false,player:player,volume:volume,onUse:use,use:false)}
            button("Save and use","saveUse"){model.action(save:true,preview:false,player:player,volume:volume,onUse:use,use:true)}
        }.disabled(pending || model.offline)
    }
    private var browsingPane:some View {
        VStack(alignment:.leading,spacing:12) {
            breadcrumbs
            TextField(tr("Search loaded folders"),text:$model.query).focused($focus,equals:"search").disabled(pending)
            fileRows
            if model.selected != nil {
                TextField(tr("Title"),text:$model.title).focused($focus,equals:"title").disabled(pending)
                roleRow
                if model.role=="signalBed"{focusRow}
                trimRow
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
    private var savedPane:some View {
        VStack(alignment:.leading,spacing:15) {
            TextField(tr("Paste folder links"),text:$model.raw).focused($focus,equals:"links").disabled(pending)
            button("Review links","review",action:model.review).disabled(pending)
            if !model.reviews.isEmpty{reviewPane;button("Save selected sources","saveSources",action:model.saveSelected).disabled(pending)}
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
            if !model.status.isEmpty{Text(tr(model.status)).font(.system(size:24))}
            Spacer(minLength:0)
        }.padding(.horizontal,80).padding(.vertical,40).task{await model.load();focus="links"}.onExitCommand{if !pending{if model.browsing{model.close(player:player)}else{close()}}}
    }
}
#endif
