// SPDX-License-Identifier: Apache-2.0
// Host transport test. Link only to a clock-paced null-device test engine.
import Foundation

@main
struct LivePlaybackTest {
    @MainActor
    static func main() {
        let presets = TVPlayback.presets
        if CommandLine.arguments.contains("--file-only") {
            precondition(presets.isEmpty)
            print("PASS file-only engine hides all live choices")
            return
        }
        precondition(presets.count == 43 && Set(presets.map(\.id)).count == presets.count)
        let player = TVPlayback()
        for preset in presets {
            precondition(!preset.id.isEmpty && !preset.title.isEmpty)
            player.startLive(preset, minutes: 0, volume: 10)
            precondition(player.transport == .playing && player.source == .live && player.remaining == nil)
            if preset.id == presets[0].id {
                player.pause()
                precondition(player.transport == .paused)
                player.resume()
                precondition(player.transport == .playing && player.remaining == nil)
            }
            player.stop()
            precondition(!player.active)
        }

        let preset = presets[0]
        player.startLive(preset, minutes: 1, volume: 15)
        player.pause()
        let paused = player.remaining
        precondition(player.transport == .paused && paused == 60)
        Thread.sleep(forTimeInterval: 1.1)
        player.refresh()
        precondition(player.remaining == paused)
        player.resume()
        wait(player) { (player.remaining ?? 60) < 60 }
        if CommandLine.arguments.contains("--expiry") {
            wait(player, seconds: 75) { player.transport == .finished }
            precondition(player.remaining == nil && !player.active)
            print("PASS timed live playback expired")
        }

        // Switch from a timed live source into the regular authored timeline.
        player.startLesson(volume: 15, rain: 40, cue: 30, preset: preset)
        precondition(player.lessonActive && player.remaining == nil)
        player.pause()
        player.seek(by: 22)
        wait(player) { !player.seeking && player.elapsed >= 22 }
        precondition(player.transport == .paused && player.captionKey == "caption20")
        player.resume()
        wait(player) { player.elapsed > 22.1 }
        player.startLesson(volume: 15, rain: 40, cue: 30)
        precondition(player.lessonActive && player.captionKey == "caption0")
        player.stop()
        print("PASS all live presets, timed pause/resume, lesson seek, cue clock and rain fallback")
    }

    @MainActor
    private static func wait(_ player: TVPlayback, seconds: Int = 5, until condition: () -> Bool) {
        for _ in 0..<(100 * seconds) {
            player.refresh()
            if condition() { return }
            Thread.sleep(forTimeInterval: 0.01)
        }
        preconditionFailure("Native transport transition timed out")
    }
}
