// SPDX-License-Identifier: Apache-2.0
// Existing verified app-owned official offline originals only. No downloader,
// playback, persistent bookmark or library writes.
import Foundation
import CryptoKit

enum AppleOfficialExportError: Error { case source, destination }

struct AppleOfficialExportItem {
    let url: URL
    let filename: String
    let bytes: Int64
    let sha256: String
}

enum AppleOfficialExport {
    private static let maximum: Int64 = 1024 * 1024 * 1024
    private static let stopped = "The copy stopped. Check the offline recording, folder access, and available space."
    private static let incomplete = "The copy stopped. An incomplete recording may remain in the selected folder."

    private static func validName(_ name: String, ext: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && name.utf8.count <= 255 &&
        name.hasSuffix("." + ext) &&
        name.rangeOfCharacter(from: CharacterSet(charactersIn:"/\\:").union(.controlCharacters)) == nil
    }

    static func fingerprint(_ file: URL) throws -> (Int64, String) {
        let meta = try file.resourceValues(forKeys:[.isRegularFileKey,.isSymbolicLinkKey,.fileSizeKey])
        guard meta.isRegularFile == true, meta.isSymbolicLink == false,
              let length = meta.fileSize, length > 0, Int64(length) <= maximum else { throw AppleOfficialExportError.source }
        let handle=try FileHandle(forReadingFrom:file)
        defer { try? handle.close() }
        var count:Int64=0
        var hash=SHA256()
        while let bytes=try handle.read(upToCount:65536), !bytes.isEmpty {
            count += Int64(bytes.count)
            guard count <= maximum else { throw AppleOfficialExportError.source }
            hash.update(data:bytes)
        }
        guard count == Int64(length) else { throw AppleOfficialExportError.source }
        return (count,hash.finalize().map{String(format:"%02x",$0)}.joined())
    }

    private static func unique(_ name: String, ext: String, existing: inout Set<String>) throws -> String {
        let stem=String(name.dropLast(ext.count+1))
        for i in 1...10000 {
            let candidate=i==1 ? name : "\(stem) (\(i)).\(ext)"
            guard validName(candidate,ext:ext) else { throw AppleOfficialExportError.destination }
            if existing.insert(candidate.lowercased()).inserted { return candidate }
        }
        throw AppleOfficialExportError.destination
    }

    static func prepare(_ args: Any?, root: URL) throws -> [AppleOfficialExportItem] {
        guard let request=args as? [String:Any], let rows=request["items"] as? [[String:Any]],
              (1...512).contains(rows.count) else { throw AppleOfficialExportError.source }
        var ids=Set<String>()
        let canonical=root.resolvingSymlinksInPath().standardizedFileURL
        var result:[AppleOfficialExportItem]=[]
        for row in rows {
            guard let id=row["id"] as? String,
                  id.range(of:#"^asset-[a-f0-9]{64}$"#,options:.regularExpression) != nil,
                  ids.insert(id).inserted,
                  let ext=row["format"] as? String, ["mp3","flac"].contains(ext),
                  let name=row["name"] as? String, validName(name,ext:ext),
                  let sha=row["sha256"] as? String, sha.range(of:#"^[a-f0-9]{64}$"#,options:.regularExpression) != nil,
                  let bytes=row["bytes"] as? Int64, bytes>0, bytes<=maximum,
                  let relative=row["relative"] as? String else { throw AppleOfficialExportError.source }
            let parts=relative.split(separator:"/",omittingEmptySubsequences:false).map(String.init)
            let expected="\(id).\(ext)"
            let validOffline=parts==["official-offline",expected]
            let validEdition=parts.count==4 && parts[0]=="official-editions" &&
                (parts[1].range(of:#"^audio-[0-9]+\.[0-9]+\.[0-9]+$"#, options:.regularExpression) != nil ||
                 parts[1]=="audio-0.1.0-a6-20261111") && parts[2]=="audio" && parts[3]==expected
            guard validOffline || validEdition else { throw AppleOfficialExportError.source }
            var source=canonical
            for (i,part) in parts.enumerated() {
                source=source.appendingPathComponent(part)
                let meta=try source.resourceValues(forKeys:[.isSymbolicLinkKey,.isDirectoryKey,.isRegularFileKey])
                guard meta.isSymbolicLink==false else { throw AppleOfficialExportError.source }
                if i==parts.count-1 { guard meta.isRegularFile==true else { throw AppleOfficialExportError.source } }
                else { guard meta.isDirectory==true else { throw AppleOfficialExportError.source } }
            }
            guard try fingerprint(source)==(bytes,sha) else { throw AppleOfficialExportError.source }
            result.append(AppleOfficialExportItem(url:source,filename:name,bytes:bytes,sha256:sha))
        }
        return result
    }

    /// iOS Files can export an array of private sources. Use same-volume hard
    /// links with display names; never duplicate the existing offline audio.
    static func makeIOSStage(_ items: [AppleOfficialExportItem], root: URL) throws -> (URL,[URL]) {
        let manager=FileManager.default
        let parent=root.appendingPathComponent("official-export-work",isDirectory:true)
        if !manager.fileExists(atPath:parent.path) { try manager.createDirectory(at:parent,withIntermediateDirectories:false) }
        let parentInfo=try parent.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
        guard parentInfo.isDirectory==true && parentInfo.isSymbolicLink==false else { throw AppleOfficialExportError.destination }
        let stage=parent.appendingPathComponent("ocf-export-\(UUID().uuidString)",isDirectory:true)
        try manager.createDirectory(at:stage,withIntermediateDirectories:false)
        do {
            var links:[URL]=[]
            var names=Set<String>()
            for item in items {
                guard try fingerprint(item.url)==(item.bytes,item.sha256) else { throw AppleOfficialExportError.source }
                let name=try unique(item.filename,ext:item.url.pathExtension.lowercased(),existing:&names)
                let target=stage.appendingPathComponent(name)
                try manager.linkItem(at:item.url,to:target)
                links.append(target)
            }
            return (stage,links)
        } catch {
            try? manager.removeItem(at:stage)
            throw error
        }
    }

    static func recoverIOSStage(root:URL) {
        let manager=FileManager.default
        let parent=root.appendingPathComponent("official-export-work",isDirectory:true)
        guard let info=try? parent.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey]),
              info.isDirectory==true,info.isSymbolicLink==false,
              let contents=try? manager.contentsOfDirectory(at:parent,includingPropertiesForKeys:[.isDirectoryKey,.isSymbolicLinkKey]) else { return }
        for folder in contents where folder.lastPathComponent.hasPrefix("ocf-export-") {
            guard UUID(uuidString:String(folder.lastPathComponent.dropFirst("ocf-export-".count))) != nil,
                  let item=try? folder.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey]),
                  item.isDirectory==true,item.isSymbolicLink==false else { continue }
            try? manager.removeItem(at:folder)
        }
    }

    /// A system export callback alone is not verified destination evidence.
    /// Only returned external files with an exact unused expected digest count.
    static func verifyIOS(_ urls:[URL], items:[AppleOfficialExportItem], privateRoot: URL) -> [String:Any] {
        var remaining=items, names:[String]=[], seen=Set<String>()
        for url in urls {
            let canonical=url.resolvingSymlinksInPath().standardizedFileURL.path
            guard seen.insert(canonical).inserted,
                  (try? AppleBackupIntegrity.requireExternal(url,privateRoot:privateRoot)) != nil else { continue }
            let scoped=url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            var error:NSError?
            var digest:(Int64,String)?
            NSFileCoordinator().coordinate(readingItemAt:url,options:[],error:&error){ readable in
                digest=try? fingerprint(readable)
            }
            if error==nil,let digest,let match=remaining.firstIndex(where:{
                url.pathExtension.lowercased()==$0.url.pathExtension.lowercased() &&
                digest.0==$0.bytes && digest.1==$0.sha256
            }), validName(url.lastPathComponent,ext:url.pathExtension.lowercased()) {
                remaining.remove(at:match)
                names.append(url.lastPathComponent)
            }
        }
        var result:[String:Any]=["filenames":names]
        if !remaining.isEmpty || urls.count != items.count { result["issue"]=incomplete }
        return result
    }

    /// Mac's sole user-selected folder scope lasts for this explicit batch.
    /// Name collisions get a new name. A bad copy is never reported verified.
    static func copyMac(_ items:[AppleOfficialExportItem], folder:URL, root:URL) throws -> [String:Any] {
        let manager=FileManager.default
        try AppleBackupIntegrity.requireExternal(folder,privateRoot:root)
        let scoped=folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        let meta=try folder.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
        guard meta.isDirectory==true && meta.isSymbolicLink==false else { throw AppleOfficialExportError.destination }
        var names=Set(try manager.contentsOfDirectory(atPath:folder.path).map{$0.lowercased()})
        var verified:[String]=[]
        var issue:String?
        for item in items {
            do {
                guard try fingerprint(item.url)==(item.bytes,item.sha256),
                      try AppleBackupIntegrity.available(folder)>=item.bytes else { throw AppleOfficialExportError.source }
                let ext=item.url.pathExtension.lowercased()
                let name=try unique(item.filename,ext:ext,existing:&names)
                let destination=folder.appendingPathComponent(name)
                var coordinateError:NSError?
                var copied=false
                NSFileCoordinator().coordinate(writingItemAt:destination,options:[],error:&coordinateError){ url in
                    do {
                        guard !manager.fileExists(atPath:url.path),
                              (try? manager.destinationOfSymbolicLink(atPath:url.path))==nil else { throw AppleOfficialExportError.destination }
                        let partialDir=try manager.url(for:.itemReplacementDirectory,in:.userDomainMask,appropriateFor:url,create:true)
                        defer { try? manager.removeItem(at:partialDir) }
                        let partial=partialDir.appendingPathComponent(UUID().uuidString)
                        try manager.copyItem(at:item.url,to:partial)
                        guard try fingerprint(partial)==(item.bytes,item.sha256) else { throw AppleOfficialExportError.source }
                        try manager.moveItem(at:partial,to:url)
                        guard try fingerprint(url)==(item.bytes,item.sha256) else { throw AppleOfficialExportError.destination }
                        copied=true
                    } catch {}
                }
                guard coordinateError==nil,copied else { issue=incomplete;break }
                verified.append(name)
            } catch {
                issue=stopped;break
            }
        }
        var result:[String:Any]=["filenames":verified,"destination":folder.lastPathComponent]
        if let issue { result["issue"]=issue }
        return result
    }
}
