import Foundation
import XCTest
import OCFAppleSourceStorage
import OCFAppleSourceTransport
final class SourceTests:XCTestCase {
    func testPortableBackupAuthenticatedRoundtrip() throws {
        let plain=Data("synthetic test only".utf8)
        let encrypted=try AppleSourceBookmarkStore.sealBackup(plain,password:"synthetic-password-1")
        XCTAssertEqual(encrypted.prefix(8),Data("OCFSRC01".utf8))
        XCTAssertEqual(try AppleSourceBookmarkStore.openBackup(encrypted,password:"synthetic-password-1"),plain)
        XCTAssertThrowsError(try AppleSourceBookmarkStore.openBackup(encrypted,password:"synthetic-password-2"))
        var changed=encrypted;changed[40]^=1
        XCTAssertThrowsError(try AppleSourceBookmarkStore.openBackup(changed,password:"synthetic-password-1"))
    }
    func testIndependentAndroidUnicodePasswordFixture() throws {
        let vector=try XCTUnwrap(Data(base64Encoded:"T0NGU1JDMDEAAQIDBAUGBwgJCgsMDQ4PEBESExQVFhcYGRobliAx4iQdWAznzCSTWIpMasnX8KQv+mKaHP5p0PcG93jzozbwg6wM"))
        XCTAssertEqual(try AppleSourceBookmarkStore.openBackup(vector,password:"café 安全 synthetic"),Data("{\"version\":1,\"rows\":[]}".utf8))
    }
    func testSessionRootDoesNotCleanActiveOwner() throws {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        defer{try? FileManager.default.removeItem(at:dir)}
        let owner=try AppleSourceSessionRoot(directory:dir)
        let active=try owner.makeSessionDirectory()
        XCTAssertThrowsError(try AppleSourceSessionRoot(directory:dir))
        XCTAssertTrue(FileManager.default.fileExists(atPath:active.path))
        withExtendedLifetime(owner){}
    }
    func testActualSDKInvalidInputNoNetwork() throws {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        try AppleSourceBookmarkStore.privateDirectory(dir)
        let transport=try XCTUnwrap(OCFSourceTransport(privateSessionDirectory:dir))
        defer{transport.close()}
        let reply=transport.open(link:"not-a-folder",key:nil,password:nil)
        XCTAssertEqual(reply["error"] as? String,"INVALID_INPUT")
    }
}
