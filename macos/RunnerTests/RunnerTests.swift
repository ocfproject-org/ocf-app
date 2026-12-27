import Cocoa
import FlutterMacOS
import Testing

struct RunnerTests {

  func testExample() {
    // If you add code to the Runner application, consider adding tests here.
    // See https://developer.apple.com/xcode/swift-testing/ for more information about using
    // Swift Testing.
  }

}

import MediaPlayer
@testable import ocf_preview

@Suite(.serialized)
@MainActor
struct SystemTransportTests {
  private func snapshot(session: Int = 1, revision: Int = 1, playing: Bool = true,
                        busy: Bool = false, seekable: Bool = true) throws -> OcfSystemTransport.Snapshot {
    try #require(OcfSystemTransport.Snapshot([
      "session": session, "revision": revision, "title": "Public fixture",
      "playing": playing, "busy": busy, "seekable": seekable,
      "position": 2.0, "duration": 8.0,
    ]))
  }

  @Test func validatesAndClearsNativeNowPlaying() throws {
    let bridge = OcfSystemTransport()
    defer { bridge.invalidate() }
    let center = MPRemoteCommandCenter.shared()
    let info = MPNowPlayingInfoCenter.default()
    bridge.publish(try snapshot())
    #expect(info.nowPlayingInfo?[MPMediaItemPropertyTitle] as? String == "Public fixture")
    #expect(info.nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] as? Double == 1)
    #expect(info.nowPlayingInfo?[MPMediaItemPropertyPlaybackDuration] as? Double == 8)
    #expect(center.pauseCommand.isEnabled && !center.playCommand.isEnabled)
    #expect(center.changePlaybackPositionCommand.isEnabled)
    bridge.publish(try snapshot(revision: 2, playing: false))
    #expect(info.nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] as? Double == 0)
    #expect(center.playCommand.isEnabled && !center.pauseCommand.isEnabled)
    bridge.publish(try snapshot(revision: 3, playing: false, busy: true))
    #expect(!center.playCommand.isEnabled && !center.stopCommand.isEnabled)
    #expect(bridge.enqueue("play") != .success)
    bridge.clear(session: 2, revision: 4)
    bridge.publish(try snapshot(revision: 3)) // late old snapshot cannot reactivate
    #expect(info.nowPlayingInfo == nil)
    #expect(bridge.enqueue("toggle") != .success)
  }

  @Test func rejectsQueuedOldSessionCommandsAndBounds() async throws {
    let bridge = OcfSystemTransport()
    defer { bridge.invalidate() }
    var delivered: [[String: Any]] = []
    bridge.deliver = { delivered.append($0) }
    bridge.publish(try snapshot())
    #expect(bridge.enqueue("seek", position: .nan) != .success)
    #expect(bridge.enqueue("seek", position: 9) != .success)
    #expect(bridge.enqueue("pause") == .success)
    bridge.clear(session: 2, revision: 2)
    bridge.publish(try snapshot(session: 3, revision: 3, playing: false))
    #expect(bridge.enqueue("play") == .success)
    try await Task.sleep(nanoseconds: 80_000_000)
    #expect(delivered.count == 1)
    #expect(delivered.first?["action"] as? String == "play")
    #expect(delivered.first?["session"] as? Int == 3)
  }
}
