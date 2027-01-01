// SPDX-License-Identifier: Apache-2.0
import Foundation
#if os(macOS)
import FlutterMacOS
#else
import Flutter
#endif
import OCFAppleSourceTransport
import OCFAppleSourceStorage

/// Private explicit-review provider. All SDK work is off the UI thread.
/// The transport and bookmark keys are never sent to regular app metadata.
final class AppleSourceChannels: NSObject, FlutterStreamHandler {
    private final class Session {
        let queue=DispatchQueue(label:"org.ocf.audio-source.session",qos:.userInitiated)
        let transport:OCFSourceTransport, directory:URL
        var transfer:String?, closing=false, busy=false, cancelled=false
        init(transport:OCFSourceTransport,directory:URL){self.transport=transport;self.directory=directory}
    }
    private let root:AppleSourceSessionRoot, store:AppleSourceBookmarkStore
    private var sessions:[String:Session]=[:]
    private let bookmarks=DispatchQueue(label:"org.ocf.audio-source.bookmarks",qos:.userInitiated)
    private var sink:FlutterEventSink?
    private var methods:FlutterMethodChannel?, events:FlutterEventChannel?, bookmarkMethods:FlutterMethodChannel?
    init(messenger:FlutterBinaryMessenger) throws {
        let manager=FileManager.default
        let support=try manager.url(for:.applicationSupportDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
        let cache=try manager.url(for:.cachesDirectory,in:.userDomainMask,appropriateFor:nil,create:true)
        self.root=try AppleSourceSessionRoot(directory:cache.appendingPathComponent("OCF-private-source-sessions",isDirectory:true))
        self.store=try AppleSourceBookmarkStore(directory:support.appendingPathComponent("OCF-private-source-bookmarks",isDirectory:true))
        super.init()
        methods=FlutterMethodChannel(name:"ocf/private-audio-sources",binaryMessenger:messenger)
        events=FlutterEventChannel(name:"ocf/private-audio-sources/progress",binaryMessenger:messenger)
        bookmarkMethods=FlutterMethodChannel(name:"ocf/private-audio-source-bookmarks",binaryMessenger:messenger)
        methods?.setMethodCallHandler { [weak self] call,result in
            guard let self else { result(Self.failure("UNAVAILABLE"));return }
            self.handle(call,result)
        }
        events?.setStreamHandler(self)
        bookmarkMethods?.setMethodCallHandler { [weak self] call,result in
            guard let self else {result(Self.failure("UNAVAILABLE"));return}
            self.handleBookmark(call,result)
        }
    }
    static func attach(messenger:FlutterBinaryMessenger) -> AppleSourceChannels? {
        // On initialization failure the missing channel is intentionally
        // unavailable; never pretend network/crypto support exists.
        try? AppleSourceChannels(messenger:messenger)
    }
    deinit {
        methods?.setMethodCallHandler(nil);events?.setStreamHandler(nil);bookmarkMethods?.setMethodCallHandler(nil)
        for session in sessions.values {
            session.transport.cancel()
            session.queue.async { [root] in session.transport.close();withExtendedLifetime(root){} }
        }
    }
    func onListen(withArguments arguments:Any?,eventSink events:@escaping FlutterEventSink)->FlutterError? {sink=events;return nil}
    func onCancel(withArguments arguments:Any?)->FlutterError? {sink=nil;return nil}
    private static func failure(_ code:String)->FlutterError { FlutterError(code:code,message:nil,details:nil) }
    private static func finish(_ reply:[String:Any],_ result:@escaping FlutterResult) {
        if let error=reply["error"] as? String {result(failure(error))}
        else if let value=reply["value"] {result(value is NSNull ? nil:value)}
        else {result(failure("UNAVAILABLE"))}
    }
    private func handle(_ call:FlutterMethodCall,_ result:@escaping FlutterResult) {
        if call.method=="capabilities" {result(["protocol":1,"available":true,"provider":"mega"]);return}
        let fields:[String:Set<String>]=[
            "open":["link","key","password"],"list":["session","parent"],"refresh":["session"],
            "download":["session","item","revision","transfer"],"cancel":["session","transfer"],
            "dispose":["session","token"],"close":["session"]]
        guard let allowed=fields[call.method] else {result(FlutterMethodNotImplemented);return}
        guard let args=call.arguments as? [String:Any],Set(args.keys).isSubset(of:allowed) else {result(Self.failure("INVALID_INPUT"));return}
        // Optional nulls are permitted, malformed values never become root
        // listing, password-free login or no-op cancellation.
        for (key,value) in args {
            if value is NSNull && ["key","password","parent"].contains(key) {continue}
            guard let value=value as? String,!value.isEmpty,value.utf8.count<=8192 else {result(Self.failure("INVALID_INPUT"));return}
        }
        func text(_ key:String)->String? {guard let value=args[key] as? String,!value.isEmpty else{return nil};return value}
        if call.method=="open" {
            guard sessions.count<4 else {result(Self.failure("BUSY"));return}
            guard let link=text("link"),link.utf8.count<=8192 else {result(Self.failure("INVALID_INPUT"));return}
            let key=text("key"),password=text("password"),id=UUID().uuidString.lowercased()
            do {
                let directory=try root.makeSessionDirectory()
                guard let transport=OCFSourceTransport(privateSessionDirectory:directory) else {
                    try? FileManager.default.removeItem(at:directory)
                    throw CocoaError(.fileWriteUnknown)
                }
                let session=Session(transport:transport,directory:directory);sessions[id]=session;session.busy=true
                session.queue.async { [weak self] in
                    let reply=transport.open(link:link,key:key,password:password)
                    if reply["error"] != nil {transport.close()}
                    DispatchQueue.main.async {
                        session.busy=false
                        guard let self else {result(Self.failure("CLOSED"));return}
                        if reply["error"] != nil {self.sessions.removeValue(forKey:id);Self.finish(reply,result)}
                        else {result(id)}
                    }
                }
            } catch {result(Self.failure("UNAVAILABLE"))}
            return
        }
        guard let id=text("session"),let session=sessions[id],!session.closing else {result(Self.failure("CLOSED"));return}
        switch call.method {
        case "cancel":
            guard let transfer=text("transfer") else {result(Self.failure("INVALID_INPUT"));return}
            if session.transfer==transfer {session.cancelled=true;session.transport.cancel()}
            result(nil)
        case "close":
            session.closing=true;sessions.removeValue(forKey:id);session.transport.cancel()
            session.queue.async { [root] in session.transport.close();withExtendedLifetime(root){};DispatchQueue.main.async{result(nil)}}
        case "list","refresh","dispose","download":
            guard !session.busy else {result(Self.failure("BUSY"));return}
            let parent=text("parent"), token=text("token"),item=text("item"),revision=text("revision"),transfer=text("transfer")
            if call.method=="dispose" && token==nil {result(Self.failure("INVALID_INPUT"));return}
            if call.method=="download" && (item==nil || revision==nil || transfer==nil) {result(Self.failure("INVALID_INPUT"));return}
            if call.method=="download" {
                let prepared=session.transport.prepareDownload()
                guard prepared["error"] == nil else {Self.finish(prepared,result);return}
                session.cancelled=false
                session.transfer=transfer
            }
            session.busy=true
            session.queue.async { [weak self] in
                let reply:[String:Any]
                switch call.method {
                case "list":reply=session.transport.list(parent:parent)
                case "refresh":reply=session.transport.refresh()
                case "dispose":reply=session.transport.dispose(token:token!)
                default:
                    reply=session.transport.download(item:item!,revision:revision!) { received,total in
                        DispatchQueue.main.async { [weak self] in
                            if self?.sessions[id]?.transfer==transfer {
                                self?.sink?(["session":id,"transfer":transfer!,"received":received,"total":total])
                            }
                        }
                    }
                }
                DispatchQueue.main.async {
                    let discard=call.method=="download" && (session.closing || session.cancelled)
                    session.transfer=nil
                    if discard,let value=reply["value"] as? [String:Any],let token=value["token"] as? String {
                        session.queue.async {
                            _=session.transport.dispose(token:token)
                            DispatchQueue.main.async {session.busy=false;result(Self.failure("CANCELLED"))}
                        }
                    } else {
                        session.busy=false
                        if discard || session.closing {result(Self.failure("CANCELLED"))} else {Self.finish(reply,result)}
                    }
                }
            }
        default:result(FlutterMethodNotImplemented)
        }
    }
    private func handleBookmark(_ call:FlutterMethodCall,_ result:@escaping FlutterResult) {
        let method=call.method
        guard ["read","replace","sealBackup","openBackup"].contains(method) else {result(FlutterMethodNotImplemented);return}
        let typed=call.arguments as? FlutterStandardTypedData
        let args=call.arguments as? [String:Any]
        let bytes=(args?["bytes"] as? FlutterStandardTypedData)?.data,password=args?["password"] as? String
        bookmarks.async { [store] in
            do {
                let value:Data?
                switch method {
                case "read":value=try store.read()
                case "replace":
                    guard let typed else {throw CocoaError(.fileWriteUnknown)}
                    try store.replace(typed.data);value=nil
                case "sealBackup":
                    guard let bytes,let password else {throw CocoaError(.fileWriteUnknown)}
                    value=try AppleSourceBookmarkStore.sealBackup(bytes,password:password)
                default:
                    guard let bytes,let password else {throw CocoaError(.fileReadUnknown)}
                    value=try AppleSourceBookmarkStore.openBackup(bytes,password:password)
                }
                DispatchQueue.main.async{result(value.map{FlutterStandardTypedData(bytes:$0)})}
            } catch {
                // The debug-only host witness may identify a failed Security API
                // call by fixed stage and numeric status. Never disclose keychain
                // query attributes, access group, service, path or stored bytes.
                #if DEBUG
                if let storageError=error as? AppleSourceStorageError,
                   case let .keychain(stage,status)=storageError {
                    DispatchQueue.main.async {
                        result(FlutterError(code:"UNAVAILABLE",message:nil,
                            details:["stage":stage.rawValue,"status":Int(status)]))
                    }
                    return
                }
                #endif
                DispatchQueue.main.async{result(Self.failure("UNAVAILABLE"))}
            }
        }
    }
}
