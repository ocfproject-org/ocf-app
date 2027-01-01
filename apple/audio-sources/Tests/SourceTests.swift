import Foundation
import XCTest
import OCFAppleSourceStorage
@testable import OCFAppleSourceTransport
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
    func testActualSDKInvalidInputNoNetwork() throws {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        try AppleSourceBookmarkStore.privateDirectory(dir)
        let transport=try XCTUnwrap(OCFSourceTransport(privateSessionDirectory:dir))
        defer{transport.close()}
        let reply=transport.open(link:"not-a-folder",key:nil,password:nil)
        XCTAssertEqual(reply["error"] as? String,"INVALID_INPUT")
    }
}
