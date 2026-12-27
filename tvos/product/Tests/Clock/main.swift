// SPDX-License-Identifier: Apache-2.0
import Foundation

func equal(_ actual: Double, _ expected: Double) { precondition(abs(actual - expected) < 0.001, "\(actual) != \(expected)") }
var clock = TVVisualClock(minutes: 20)
equal(clock.duration, 1200)
clock.toggle(now: 100, repeating: false)
clock.refresh(now: 110, repeating: false); equal(clock.elapsed, 10)
clock.pause(now: 112, repeating: false); equal(clock.elapsed, 12); precondition(clock.transport == .paused)
clock.refresh(now: 400, repeating: false); equal(clock.elapsed, 12)
clock.seek(by: 30, now: 400, repeating: false); equal(clock.elapsed, 42); precondition(clock.transport == .paused)
clock.configure(minutes: 30); equal(clock.duration, 1200) // active sessions cannot change duration
clock.toggle(now: 500, repeating: false)
clock.refresh(now: 505, repeating: false); equal(clock.elapsed, 47)
clock.stop(); equal(clock.elapsed, 0); precondition(clock.transport == .stopped)
clock.configure(minutes: 30); equal(clock.duration, 1800)
clock.toggle(now: 1000, repeating: true)
clock.refresh(now: 4603, repeating: true); equal(clock.elapsed, 3); precondition(clock.transport == .playing)
clock.refresh(now: 4613, repeating: true); equal(clock.elapsed, 13)
clock.pause(now: 4613, repeating: true)
clock.seek(by: -30, now: 4613, repeating: true); equal(clock.elapsed, 0)
clock.seek(by: 1800, now: 4613, repeating: true); equal(clock.elapsed, 1799.9)
clock.toggle(now: 5000, repeating: false)
clock.refresh(now: 5001, repeating: false); equal(clock.elapsed, 1800); precondition(clock.transport == .finished)
clock.configure(minutes: -1); equal(clock.duration, 1800)
let source = URL(fileURLWithPath: CommandLine.arguments[1])
struct Payload: Decodable { let locales: [String: TVCatalogPack] }
let payload = try JSONDecoder().decode(Payload.self, from: Data(contentsOf: source))
for pack in payload.locales.values {
    for id in TVVisualPracticeSelection.commandIDs {
        let chosen = TVVisualPracticeSelection.procedure(id, pack: pack)
        precondition(chosen?.1.id == id && chosen?.1.status == "documented" && chosen?.1.primary == true)
    }
    precondition(TVVisualPracticeSelection.procedure("invalid", pack: pack)?.1.id == TVVisualPracticeSelection.commandIDs[0])
}
precondition(TVVisualPracticeSelection.procedure("invalid", pack: nil) == nil)
print("PASS independent monotonic visual timer, repeat overshoot, pause/seek/finish, 20/30-minute duration, source procedure fallback for five locales")
