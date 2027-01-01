// SPDX-License-Identifier: Apache-2.0
// Local syntax review only; no provider access, network or key decoding.
#if OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import Foundation
enum TVSourceAccess: String, Codable, Sendable { case embeddedKey, separateKey, password }
struct TVSourceReview: Identifiable,Sendable {
    let id=UUID();let link:String;let access:TVSourceAccess;var label:String;var key="";var password="";var selected=true
    var supplied:Bool{switch access{case .embeddedKey:return true;case .separateKey:return !key.isEmpty;case .password:return !password.isEmpty}}
    static func recognize(_ raw:String)->TVSourceAccess? {
        guard raw.range(of:#"^https://mega\.nz(?:/|$)"#,options:[.regularExpression,.caseInsensitive]) != nil,
              let url=URLComponents(string:raw),url.scheme?.lowercased()=="https",url.host?.lowercased()=="mega.nz",url.port==nil,url.user==nil,url.password==nil,url.query==nil else{return nil}
        let fragment=url.percentEncodedFragment ?? ""
        if url.percentEncodedPath=="/",fragment.range(of:#"^P![A-Za-z0-9_-]+$"#,options:.regularExpression) != nil{return .password}
        guard url.percentEncodedPath.range(of:#"^/folder/[A-Za-z0-9_-]{8}$"#,options:.regularExpression) != nil else{return nil}
        if fragment.isEmpty{return .separateKey}
        return fragment.range(of:#"^[A-Za-z0-9_-]{22}$"#,options:.regularExpression) != nil ? .embeddedKey:nil
    }
    static func parse(_ text:String)->[Self]{
        guard text.utf8.count<=65_536,let pattern=try? NSRegularExpression(pattern:#"https://[^\s<>\"']+"#,options:.caseInsensitive) else{return []}
        var result=[Self](),seen=Set<String>(),preceding:String?=nil
        for line in text.components(separatedBy:.newlines){
            let value=line as NSString,matches=pattern.matches(in:line,range:NSRange(location:0,length:value.length))
            if matches.isEmpty{let label=line.trimmingCharacters(in:.whitespacesAndNewlines);preceding=label.isEmpty ? nil:label;continue}
            for (i,row) in matches.enumerated(){let raw=value.substring(with:row.range).replacingOccurrences(of:#"[.,;:)\]}]+$"#,with:"",options:.regularExpression)
                guard result.count<100,let access=recognize(raw),seen.insert(raw).inserted else{continue}
                let prefix=i==0 ? value.substring(to:row.range.location).trimmingCharacters(in:.whitespacesAndNewlines):""
                let title=(i==0 ? (prefix.isEmpty ? preceding:prefix):nil) ?? "MEGA"
                result.append(Self(link:raw,access:access,label:String(title.prefix(120))))
            };preceding=nil
        };return result
    }
}
enum TVSourceRevisionState:Equatable {case newItem,cached,evicted,changed
    static func classify(item:String,revision:String,saved:[(item:String,revision:String,key:String)],available:(String)->Bool)->Self{
        if let exact=saved.first(where:{$0.item==item && $0.revision==revision}){return available(exact.key) ? .cached:.evicted}
        return saved.contains(where:{$0.item==item}) ? .changed:.newItem
    }
}
#endif
