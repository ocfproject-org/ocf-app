// SPDX-License-Identifier: Apache-2.0
// Native Foundation guard for synthetic bytes, not a downloaded recording or
// actual provider picker. App Sandbox/Open/Save proof remains separate.
import Foundation
import CryptoKit

@main
struct OfficialExportGuard {
    static func require(_ predicate: @autoclosure () throws -> Bool) throws {
        guard try predicate() else { throw CocoaError(.fileReadUnknown) }
    }
    static func rejects(_ action: () throws -> Void) throws {
        var rejected=false
        do {try action()} catch {rejected=true}
        try require(rejected)
    }
    static func main() throws {
        let manager=FileManager.default
        let temp=manager.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        try manager.createDirectory(at:temp,withIntermediateDirectories:false)
        defer {try? manager.removeItem(at:temp)}
        let root=temp.appendingPathComponent("private",isDirectory:true)
        let offline=root.appendingPathComponent("official-offline",isDirectory:true)
        let edition=root.appendingPathComponent("official-editions/audio-0.3.0/audio",isDirectory:true)
        let destination=temp.appendingPathComponent("export",isDirectory:true)
        for directory in [offline,edition,destination] { try manager.createDirectory(at:directory,withIntermediateDirectories:true) }
        let firstId="asset-"+String(repeating:"a",count:64)
        let secondId="asset-"+String(repeating:"b",count:64)
        let first=offline.appendingPathComponent(firstId+".mp3")
        let second=edition.appendingPathComponent(secondId+".mp3")
        let x=Data([1,2,3]), y=Data([3,2,1])
        try x.write(to:first);try y.write(to:second)
        let a=try AppleOfficialExport.fingerprint(first),b=try AppleOfficialExport.fingerprint(second)
        let rows:[[String:Any]]=[
            ["id":firstId,"format":"mp3","name":"Synthetic.mp3","relative":"official-offline/"+firstId+".mp3","bytes":a.0,"sha256":a.1],
            ["id":secondId,"format":"mp3","name":"Synthetic.mp3","relative":"official-editions/audio-0.3.0/audio/"+secondId+".mp3","bytes":b.0,"sha256":b.1]
        ]
        let items=try AppleOfficialExport.prepare(["items":rows],root:root)
        try require(items.map(\.filename)==["Synthetic.mp3","Synthetic.mp3"])
        let old=destination.appendingPathComponent("Synthetic.mp3")
        try Data([5]).write(to:old)
        let copied=try AppleOfficialExport.copyMac(items,folder:destination,root:root)
        try require((copied["filenames"] as? [String])==["Synthetic (2).mp3","Synthetic (3).mp3"])
        try require(try Data(contentsOf:old)==Data([5]))
        try require(try Data(contentsOf:destination.appendingPathComponent("Synthetic (2).mp3"))==x)
        try require(try Data(contentsOf:destination.appendingPathComponent("Synthetic (3).mp3"))==y)
        let (stage, links)=try AppleOfficialExport.makeIOSStage(items,root:root)
        let rejected=AppleOfficialExport.verifyIOS(links,items:items,privateRoot:root)
        try require((rejected["filenames"] as? [String])?.isEmpty==true)
        let actual=[destination.appendingPathComponent("Synthetic (2).mp3"),destination.appendingPathComponent("Synthetic (3).mp3")]
        let verified=AppleOfficialExport.verifyIOS(actual,items:items,privateRoot:root)
        try require((verified["filenames"] as? [String])?.count==2)
        try require(verified["issue"]==nil)
        try manager.removeItem(at:stage)
        try require(try Data(contentsOf:first)==x)
        try require(try Data(contentsOf:second)==y)
        var forged=rows
        forged[0]["relative"]="../outside.mp3"
        try rejects { _=try AppleOfficialExport.prepare(["items":forged],root:root) }
        try y.write(to:first)
        try rejects { _=try AppleOfficialExport.prepare(["items":rows],root:root) }
        print("APPLE_OFFICIAL_EXPORT_NATIVE_GUARD_PASS")
    }
}
