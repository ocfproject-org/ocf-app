// SPDX-License-Identifier: Apache-2.0
// Explicit, short-lived Apple TV -> companion transfer; no discovery, public
// server, directory access or source credentials. Never starts automatically.
#if OCF_TV_MEGA_DEV && OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import Foundation
import Network
import Darwin
import Combine

private enum TVLocalTransferError:Error,Equatable {case unavailable,invalid,expired,cancelled}
private struct TVTransferRequest {
    let method:String;let length:Int64?;let contentType:String?
    static func parse(_ data:Data,token:String)->Self?{
        guard data.count<=8192,let text=String(data:data,encoding:.ascii) else{return nil}
        let lines=text.components(separatedBy:"\r\n"),request=lines.first?.split(separator:" ") ?? []
        guard request.count==3,request[1]=="/"+token,["HTTP/1.0","HTTP/1.1"].contains(String(request[2])),["GET","POST"].contains(String(request[0])) else{return nil}
        var headers=[String:String]()
        for line in lines.dropFirst() where !line.isEmpty{guard let i=line.firstIndex(of:":") else{return nil};let key=line[..<i].lowercased(),value=line[line.index(after:i)...].trimmingCharacters(in:.whitespaces);guard headers[key]==nil else{return nil};headers[key]=value}
        guard headers["transfer-encoding"]==nil else{return nil}
        let length=headers["content-length"].flatMap{Int64($0)}
        if headers["content-length"] != nil && length == nil{return nil}
        return Self(method:String(request[0]),length:length,contentType:headers["content-type"])
    }
}
private final class TVTransferListener:@unchecked Sendable {
    enum Mode {case download(URL,String);case upload(URL,Int64)}
    private let mode:Mode,queue=DispatchQueue(label:"org.ocfproject.tv.local-transfer")
    private let token=UUID().uuidString.replacingOccurrences(of:"-",with:"").lowercased()+UUID().uuidString.replacingOccurrences(of:"-",with:"").lowercased()
    private let ready:@Sendable(String)->Void,progress:@Sendable(Int64,Int64)->Void,terminal:@Sendable(Result<URL?,Error>)->Void
    private var listener:NWListener?,claimed=false,closed=false,invalid=0,connection:NWConnection?
    private var pending=[ObjectIdentifier:NWConnection]()
    init(mode:Mode,ready:@escaping @Sendable(String)->Void,progress:@escaping @Sendable(Int64,Int64)->Void,terminal:@escaping @Sendable(Result<URL?,Error>)->Void){self.mode=mode;self.ready=ready;self.progress=progress;self.terminal=terminal}
    private static func privateV4(_ ip:String)->Bool{let parts=ip.split(separator:".").compactMap(Int.init);guard parts.count==4,parts.allSatisfy({(0...255).contains($0)}) else{return false};return parts[0]==10 || parts[0]==172 && (16...31).contains(parts[1]) || parts[0]==192 && parts[1]==168}
    private static func localAddress()->String?{
        var first:UnsafeMutablePointer<ifaddrs>?;guard getifaddrs(&first)==0 else{return nil};defer{freeifaddrs(first)}
        var cursor=first;while let entry=cursor{defer{cursor=entry.pointee.ifa_next};let item=entry.pointee
            guard let address=item.ifa_addr,address.pointee.sa_family==UInt8(AF_INET),item.ifa_flags & UInt32(IFF_UP) != 0,item.ifa_flags & UInt32(IFF_LOOPBACK)==0 else{continue}
            let name=String(cString:item.ifa_name);guard name.hasPrefix("en") else{continue}
            var host=[CChar](repeating:0,count:Int(NI_MAXHOST));guard getnameinfo(address,socklen_t(address.pointee.sa_len),&host,socklen_t(host.count),nil,0,NI_NUMERICHOST)==0 else{continue}
            let value=String(cString:host);if privateV4(value){return value}
        };return nil
    }
    func start(){queue.async{[self] in do{
        guard let address=Self.localAddress(),let ip=IPv4Address(address) else{throw TVLocalTransferError.unavailable}
        let parameters=NWParameters.tcp;parameters.requiredLocalEndpoint = .hostPort(host:.ipv4(ip),port:.any)
        let server=try NWListener(using:parameters,on:.any);listener=server
        server.stateUpdateHandler={[weak self] state in guard let self else{return};switch state{case .ready:if let port=server.port{self.ready("http://\(address):\(port.rawValue)/\(self.token)")};case .failed:self.finish(.failure(TVLocalTransferError.unavailable));default:break}}
        server.newConnectionHandler={[weak self] incoming in self?.accept(incoming)};server.start(queue:queue)
        queue.asyncAfter(deadline:.now()+300){[weak self] in self?.finish(.failure(TVLocalTransferError.expired))}
    }catch{finish(.failure(error))}}}
    func stop(){queue.async{[weak self] in self?.finish(.failure(TVLocalTransferError.cancelled))}}
    private func accept(_ incoming:NWConnection){
        guard !closed,!claimed,pending.count<3,case .hostPort(let host,_)=incoming.endpoint,case .ipv4(let ip)=host,Self.privateV4(String(describing:ip)) else{incoming.cancel();return}
        pending[ObjectIdentifier(incoming)]=incoming;incoming.start(queue:queue);readHeader(incoming,Data())
        queue.asyncAfter(deadline:.now()+15){[weak self,weak incoming] in guard let self,let incoming,self.pending.removeValue(forKey:ObjectIdentifier(incoming)) != nil else{return};incoming.cancel()}
    }
    private func reject(_ incoming:NWConnection){invalid+=1;pending.removeValue(forKey:ObjectIdentifier(incoming));send(incoming,"HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n".data(using:.ascii)!){incoming.cancel()};if invalid>=8{finish(.failure(TVLocalTransferError.invalid))}}
    private func readHeader(_ incoming:NWConnection,_ prior:Data){
        let cap=8192;guard pending[ObjectIdentifier(incoming)] != nil,prior.count<cap else{reject(incoming);return}
        incoming.receive(minimumIncompleteLength:1,maximumLength:cap-prior.count){[weak self] bytes,_,complete,error in
            guard let self,!self.closed,self.pending[ObjectIdentifier(incoming)] != nil else{return};guard error==nil,let bytes,!bytes.isEmpty else{self.reject(incoming);return};let combined=prior+bytes
            guard let marker=combined.range(of:Data([13,10,13,10])) else{if complete{self.reject(incoming)}else{self.readHeader(incoming,combined)};return}
            guard let request=TVTransferRequest.parse(Data(combined[..<marker.lowerBound]),token:self.token) else{self.reject(incoming);return}
            self.pending.removeValue(forKey:ObjectIdentifier(incoming));self.route(incoming,request,Data(combined[marker.upperBound...]))
        }
    }
    private func route(_ incoming:NWConnection,_ request:TVTransferRequest,_ body:Data){
        switch mode {
        case let .download(file,name):
            guard request.method=="GET",request.length==nil || request.length==0,body.isEmpty,!claimed,let values=try? tvRecordingFreshResourceValues(file,forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey]),values.isRegularFile==true,values.isSymbolicLink==false,let bytes=values.fileSize,bytes>0,let handle=try? FileHandle(forReadingFrom:file) else{reject(incoming);return}
            claimed=true;connection=incoming;progress(0,Int64(bytes));let safe=["OCF-backup.ocfbackup","OCF-session.flac","OCF-recording.flac","OCF-recording.wav","OCF-recording.mp3"].contains(name) ? name:"OCF-transfer.bin"
            let header=Data("HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Disposition: attachment; filename=\"\(safe)\"\r\nContent-Length: \(bytes)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n".utf8)
            send(incoming,header){[weak self] in self?.sendFile(incoming,handle,total:Int64(bytes),sent:0)}
        case let .upload(folder,limit):
            if request.method=="GET",body.isEmpty,(request.length ?? 0)==0{
                // Fixed local page: no scripts from outside, no passwords,
                // no provider details. User selects the encrypted backup file.
                let content=Data("<!doctype html><meta name='viewport' content='width=device-width,initial-scale=1'><h1>OCF TV backup transfer</h1><p>Select the backup to restore on your TV.</p><input id='f' type='file'><button id='b'>Send to TV</button><pre id='s'></pre><script>b.onclick=async()=>{if(!f.files[0])return; b.disabled=true;try{const r=await fetch(location.pathname,{method:'POST',headers:{'Content-Type':'application/octet-stream'},body:f.files[0]});s.textContent=await r.text()}catch(e){s.textContent='Transfer failed.';b.disabled=false}}</script>".utf8)
                let header=Data("HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(content.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n".utf8)
                send(incoming,header+content){incoming.cancel()};return
            }
            guard request.method=="POST",request.contentType?.lowercased()=="application/octet-stream",let length=request.length,length>52,length<=limit,Int64(body.count)<=length,!claimed else{reject(incoming);return}
            let available=folder.path.withCString{ocf_audio_storage_available($0)};guard available<0 || available>length else{reject(incoming);return}
            let file=folder.appendingPathComponent("incoming.ocfbackup");guard !FileManager.default.fileExists(atPath:file.path),FileManager.default.createFile(atPath:file.path,contents:nil),let handle=try? FileHandle(forWritingTo:file) else{reject(incoming);return}
            do{try handle.write(contentsOf:body)}catch{try? handle.close();reject(incoming);return}
            claimed=true;connection=incoming;progress(Int64(body.count),length);receiveFile(incoming,handle,file,total:length,received:Int64(body.count))
        }
    }
    private func send(_ incoming:NWConnection,_ data:Data,next:@escaping()->Void){incoming.send(content:data,completion:.contentProcessed{[weak self] error in if error != nil{incoming.cancel();if self?.connection === incoming{self?.finish(.failure(TVLocalTransferError.unavailable))}}else{next()}})}
    private func sendFile(_ incoming:NWConnection,_ file:FileHandle,total:Int64,sent:Int64){
        guard !closed else{try? file.close();return};if sent==total{try? file.close();finish(.success(nil));return}
        do{guard let bytes=try file.read(upToCount:Int(min(65536,total-sent))),!bytes.isEmpty else{throw TVLocalTransferError.invalid};let count=sent+Int64(bytes.count);send(incoming,bytes){[weak self] in self?.progress(count,total);self?.sendFile(incoming,file,total:total,sent:count)}}catch{try? file.close();finish(.failure(error))}
    }
    private func receiveFile(_ incoming:NWConnection,_ handle:FileHandle,_ file:URL,total:Int64,received:Int64){
        guard !closed else{try? handle.close();return};if received==total{do{try handle.synchronize();try handle.close();let body=Data("Received. Return to your TV to validate and restore.".utf8);let header=Data("HTTP/1.1 200 OK\r\nContent-Type: text/plain\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n".utf8);send(incoming,header+body){[weak self] in self?.finish(.success(file))}}catch{finish(.failure(error))};return}
        incoming.receive(minimumIncompleteLength:1,maximumLength:Int(min(65536,total-received))){[weak self] bytes,_,complete,error in
            guard let self,!self.closed else{try? handle.close();return};do{guard error==nil,let bytes,!bytes.isEmpty,Int64(bytes.count)<=total-received else{throw TVLocalTransferError.invalid};try handle.write(contentsOf:bytes);let next=received+Int64(bytes.count);self.progress(next,total);guard !complete || next==total else{throw TVLocalTransferError.invalid};self.receiveFile(incoming,handle,file,total:total,received:next)}catch{try? handle.close();self.finish(.failure(error))}
        }
    }
    private func finish(_ result:Result<URL?,Error>){guard !closed else{return};closed=true;listener?.cancel();listener=nil;connection?.cancel();connection=nil;for item in pending.values{item.cancel()};pending.removeAll();terminal(result)}
}
@MainActor final class TVLocalTransfer:ObservableObject {
    @Published private(set) var address="";@Published private(set) var busy=false;@Published private(set) var done:Int64=0;@Published private(set) var total:Int64=0;@Published private(set) var failed=false
    private var server:TVTransferListener?
    private var generation=UUID()
    func download(file:URL,filename:String,finished:@escaping()->Void){start(.download(file,filename)){_ in finished()}}
    func upload(directory:URL,maxBytes:Int64,finished:@escaping(URL?)->Void){start(.upload(directory,maxBytes),finished:finished)}
    private func start(_ mode:TVTransferListener.Mode,finished:@escaping(URL?)->Void){guard !busy else{return};busy=true;address="";failed=false;done=0;total=0;let id=UUID();generation=id
        let created=TVTransferListener(mode:mode,ready:{[weak self] link in Task{@MainActor in guard let self,self.generation==id else{return};self.address=link}},progress:{[weak self] done,total in Task{@MainActor in guard let self,self.generation==id else{return};self.done=done;self.total=total}},terminal:{[weak self] result in Task{@MainActor in guard let self,self.generation==id else{return};self.busy=false;self.address="";self.server=nil;switch result{case .success(let url):finished(url);case .failure:self.failed=true;finished(nil)}}});server=created;created.start()
    }
    func stop(){server?.stop()}
}
#endif
