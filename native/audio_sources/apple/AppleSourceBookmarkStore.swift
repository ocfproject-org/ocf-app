// SPDX-License-Identifier: Apache-2.0
import Foundation
import Security
import CryptoKit
import CommonCrypto
import Darwin

public enum AppleSourceSecurityStage: String { case random, lookup, add }
public enum AppleSourceStorageError: Error {
    case invalid, unavailable, lowSpace
    case keychain(stage: AppleSourceSecurityStage, status: OSStatus)
}

/// Private authenticated aggregate; the key is device-only and never exported.
/// Portable backups are the Android-compatible OCFSRC01 envelope, not the
/// local encrypted store or Keychain item.
public final class AppleSourceBookmarkStore {
    private enum Backend {
        case file(URL)
        #if os(tvOS)
        case tvDefaults(UserDefaults,String,String)
        #endif
    }
    private let backend:Backend
    private static let limit = 4 * 1024 * 1024
    private static let tvLimit = 256 * 1024
    private static let tvPersistentDomainLimit = 384 * 1024
    private var payloadLimit:Int {
        switch backend {
        case .file:return Self.limit
        #if os(tvOS)
        case .tvDefaults:return Self.tvLimit
        #endif
        }
    }
    private static let localMagic = Data("OCFSLOC1".utf8)
    private static let backupMagic = Data("OCFSRC01".utf8)
    public init(directory: URL) throws {
        self.backend = .file(directory.appendingPathComponent("bookmarks-v1.enc", isDirectory: false))
        try Self.privateDirectory(directory)
    }
    #if os(tvOS)
    /// tvOS local cache can be evicted between launches. Persist only critical
    /// encrypted bookmark/revision bindings, never listings or audio, in a
    /// bounded defaults value. 512 KiB whole-app defaults is Apple's warning;
    /// leave headroom for other settings and the managed recipe registry.
    public init(tvDefaults:UserDefaults = .standard,domainName:String,
                storageKey:String="ocf.sources.bookmarks.encrypted.v1") throws {
        guard !domainName.isEmpty,!storageKey.isEmpty else {throw AppleSourceStorageError.invalid}
        self.backend = .tvDefaults(tvDefaults,domainName,storageKey)
    }
    #endif
    public static func privateDirectory(_ url: URL) throws {
        guard url.isFileURL else { throw AppleSourceStorageError.invalid }
        let manager=FileManager.default
        try manager.createDirectory(at:url, withIntermediateDirectories:true, attributes:[.posixPermissions:0o700])
        let info=try url.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
        guard info.isDirectory==true, info.isSymbolicLink != true else { throw AppleSourceStorageError.unavailable }
        try manager.setAttributes([.posixPermissions:0o700], ofItemAtPath:url.path)
        var marked=url
        var values=URLResourceValues(); values.isExcludedFromBackup=true
        try marked.setResourceValues(values)
    }
    private static func random(_ count:Int) throws -> Data {
        var bytes=Data(count:count)
        let status=bytes.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault,count,$0.baseAddress!) }
        guard status==errSecSuccess else { throw AppleSourceStorageError.keychain(stage:.random,status:status) }
        return bytes
    }
    private func key(create:Bool) throws -> SymmetricKey {
        let service=(Bundle.main.bundleIdentifier ?? "org.ocfproject.ocf") + ".private-audio-source-bookmarks"
        var query:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:"device-v1"]
        #if os(macOS)
        query[kSecUseDataProtectionKeychain as String]=true
        #endif
        var search=query;search[kSecReturnData as String]=true;search[kSecMatchLimit as String]=kSecMatchLimitOne
        var item:CFTypeRef?
        let result=SecItemCopyMatching(search as CFDictionary,&item)
        if result==errSecSuccess,let bytes=item as? Data,bytes.count==32 { return SymmetricKey(data:bytes) }
        guard result==errSecItemNotFound,create else { throw AppleSourceStorageError.keychain(stage:.lookup,status:result) }
        let bytes=try Self.random(32)
        var addition=query
        addition[kSecValueData as String]=bytes
        addition[kSecAttrAccessible as String]=kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status=SecItemAdd(addition as CFDictionary,nil)
        guard status==errSecSuccess else { throw AppleSourceStorageError.keychain(stage:.add,status:status) }
        return SymmetricKey(data:bytes)
    }
    private func validateRecord(_ record:URL) throws -> Bool {
        if (try? FileManager.default.destinationOfSymbolicLink(atPath:record.path)) != nil { throw AppleSourceStorageError.unavailable }
        if !FileManager.default.fileExists(atPath: record.path) { return false }
        let info=try record.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard info.isRegularFile==true,info.isSymbolicLink != true,
              let bytes=info.fileSize,bytes>36,bytes<=Self.limit+36 else { throw AppleSourceStorageError.unavailable }
        return true
    }
    private func encryptedRecord() throws -> Data? {
        switch backend {
        case .file(let record):
            guard try validateRecord(record) else {return nil}
            return try Data(contentsOf:record)
        #if os(tvOS)
        case .tvDefaults(let defaults,_,let key):
            guard let value=defaults.object(forKey:key) else {return nil}
            guard let encrypted=value as? Data,encrypted.count>36,encrypted.count<=Self.tvLimit+36 else {throw AppleSourceStorageError.unavailable}
            return encrypted
        #endif
        }
    }
    public func read() throws -> Data? {
        guard let encrypted=try encryptedRecord() else {return nil}
        guard encrypted.prefix(8)==Self.localMagic else { throw AppleSourceStorageError.invalid }
        let box=try AES.GCM.SealedBox(combined:encrypted.dropFirst(8))
        let data=try AES.GCM.open(box,using:key(create:false),authenticating:Self.localMagic)
        guard !data.isEmpty,data.count<=payloadLimit else { throw AppleSourceStorageError.invalid }
        return data
    }
    public func replace(_ bytes:Data) throws {
        guard !bytes.isEmpty else {throw AppleSourceStorageError.invalid}
        guard bytes.count<=payloadLimit else {throw AppleSourceStorageError.lowSpace}
        let existing=try encryptedRecord()
        #if os(tvOS)
        if case .tvDefaults=backend,existing != nil{_=try read()}
        #endif
        let deviceKey=try key(create:existing==nil)
        let box=try AES.GCM.seal(bytes,using:deviceKey,authenticating:Self.localMagic)
        guard let combined=box.combined else { throw AppleSourceStorageError.unavailable }
        let encrypted=Self.localMagic+combined
        switch backend {
        case .file(let record):
            try encrypted.write(to:record,options:[.atomic])
            try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:record.path)
        #if os(tvOS)
        case .tvDefaults(let defaults,let domainName,let storageKey):
            var prospective=defaults.persistentDomain(forName:domainName) ?? [:]
            prospective[storageKey]=encrypted
            let size=try PropertyListSerialization.data(fromPropertyList:prospective,format:.binary,options:0).count
            guard size<=Self.tvPersistentDomainLimit else {throw AppleSourceStorageError.lowSpace}
            // No plaintext, no provider URL in the preferences key. Do not
            // replace the prior authenticated record if capacity is exceeded.
            defaults.set(encrypted,forKey:storageKey)
        #endif
        }
    }
    private static func derive(_ password:String,salt:Data) throws -> SymmetricKey {
        guard (12...256).contains(password.utf16.count),salt.count==16 else { throw AppleSourceStorageError.invalid }
        let input=Data(password.utf8)
        var output=Data(count:32)
        defer {output.resetBytes(in:0..<output.count)}
        let result=output.withUnsafeMutableBytes { destination in input.withUnsafeBytes { pass in salt.withUnsafeBytes { saltBytes in
            CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2),pass.baseAddress!.assumingMemoryBound(to:Int8.self),input.count,saltBytes.baseAddress!.assumingMemoryBound(to:UInt8.self),salt.count,CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),600000,destination.baseAddress!.assumingMemoryBound(to:UInt8.self),32)
        }}}
        guard result==kCCSuccess else { throw AppleSourceStorageError.unavailable }
        return SymmetricKey(data:output)
    }
    public static func sealBackup(_ data:Data,password:String) throws -> Data {
        guard !data.isEmpty,data.count<=limit else {throw AppleSourceStorageError.invalid}
        let salt=try random(16),iv=try random(12)
        let header=backupMagic+salt+iv
        let box=try AES.GCM.seal(data,using:derive(password,salt:salt),nonce:AES.GCM.Nonce(data:iv),authenticating:header)
        return header+box.ciphertext+box.tag
    }
    public static func openBackup(_ envelope:Data,password:String) throws -> Data {
        guard envelope.count>52,envelope.count<=limit+52,envelope.prefix(8)==backupMagic else {throw AppleSourceStorageError.invalid}
        let header=Data(envelope.prefix(36)),salt=Data(header[8..<24]),iv=Data(header[24..<36])
        let cipher=Data(envelope[36..<(envelope.count-16)]),tag=Data(envelope.suffix(16))
        let box=try AES.GCM.SealedBox(nonce:AES.GCM.Nonce(data:iv),ciphertext:cipher,tag:tag)
        return try AES.GCM.open(box,using:derive(password,salt:salt),authenticating:header)
    }
}

/// Exclusively owned cache root. Never remove another process's files; after a
/// crash recover only UUID-named direct session directories under this root.
public final class AppleSourceSessionRoot {
    private let directory:URL
    private let lock:Int32
    public init(directory:URL) throws {
        self.directory=directory
        try AppleSourceBookmarkStore.privateDirectory(directory)
        let path=directory.appendingPathComponent(".owner.lock").path
        let descriptor=Darwin.open(path,O_RDWR|O_CREAT|O_NOFOLLOW,mode_t(0o600))
        guard descriptor>=0 else {throw AppleSourceStorageError.unavailable}
        guard flock(descriptor,LOCK_EX|LOCK_NB)==0 else {Darwin.close(descriptor);throw AppleSourceStorageError.unavailable}
        do {
            let manager=FileManager.default
            for candidate in try manager.contentsOfDirectory(at:directory,includingPropertiesForKeys:[.isDirectoryKey,.isSymbolicLinkKey],options:[]) {
                let name=candidate.lastPathComponent
                guard let id=UUID(uuidString:name),id.uuidString.lowercased()==name else {continue}
                let info=try candidate.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
                guard info.isDirectory==true,info.isSymbolicLink != true else {continue}
                // FileManager removes a symbolic link itself, not its target.
                // Only the closed, UUID-named SDK session is recursively owned.
                try manager.removeItem(at:candidate)
            }
        } catch {flock(descriptor,LOCK_UN);Darwin.close(descriptor);throw error}
        lock=descriptor
    }
    deinit {flock(lock,LOCK_UN);Darwin.close(lock)}
    public func makeSessionDirectory() throws -> URL {
        let url=directory.appendingPathComponent(UUID().uuidString.lowercased(),isDirectory:true)
        guard !FileManager.default.fileExists(atPath:url.path) else {throw AppleSourceStorageError.unavailable}
        try AppleSourceBookmarkStore.privateDirectory(url)
        return url
    }
}
