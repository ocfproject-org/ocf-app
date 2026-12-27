// SPDX-License-Identifier: Apache-2.0
import Foundation

/// Independent, monotonic visual timer. It never controls an audio engine or
/// assigns timing to a published procedure. All source steps advance manually.
struct TVVisualClock {
    enum Transport: String { case ready, playing, paused, stopped, finished }
    static let minutes = [5, 10, 20, 30]
    private(set) var transport: Transport = .ready
    private(set) var elapsed: Double = 0
    private(set) var duration: Double
    private var anchor: Double?
    private var base: Double = 0

    init(minutes: Int = 5) { duration = Double(Self.minutes.contains(minutes) ? minutes : 5) * 60 }
    var active: Bool { transport == .playing || transport == .paused }

    mutating func configure(minutes: Int) {
        guard !active, Self.minutes.contains(minutes) else { return }
        duration = Double(minutes) * 60
        elapsed = 0; base = 0; anchor = nil; transport = .ready
    }

    mutating func refresh(now: Double, repeating: Bool) {
        guard transport == .playing, let anchor, now.isFinite else { return }
        let total = base + max(0, now - anchor)
        if total >= duration {
            if repeating {
                elapsed = total.truncatingRemainder(dividingBy: duration)
                // Preserve overshoot, not wall time or guessed cue timestamps.
                base = elapsed; self.anchor = now
            } else {
                elapsed = duration; base = duration; self.anchor = nil; transport = .finished
            }
        } else { elapsed = total }
    }

    mutating func toggle(now: Double, repeating: Bool) {
        guard now.isFinite else { return }
        switch transport {
        case .playing:
            refresh(now: now, repeating: repeating)
            guard transport == .playing else { return }
            base = elapsed; anchor = nil; transport = .paused
        case .paused:
            base = elapsed; anchor = now; transport = .playing
        case .ready, .stopped, .finished:
            base = 0; elapsed = 0; anchor = now; transport = .playing
        }
    }

    mutating func pause(now: Double, repeating: Bool) {
        if transport == .playing { toggle(now: now, repeating: repeating) }
    }

    mutating func seek(by seconds: Double, now: Double, repeating: Bool) {
        guard active, now.isFinite, seconds.isFinite else { return }
        refresh(now: now, repeating: repeating)
        guard active else { return }
        elapsed = min(duration - 0.1, max(0, elapsed + seconds))
        base = elapsed; anchor = transport == .playing ? now : nil
    }

    mutating func stop() {
        elapsed = 0; base = 0; anchor = nil; transport = .stopped
    }
}

/// Only explicitly identified, current public documented procedure records.
/// A missing locale/record yields nil, never a guessed or timed procedure.
struct TVVisualPracticeSelection {
    static let commandIDs = ["OCF-CMD-FND-002-PRIMARY", "OCF-CMD-FND-004-PRIMARY", "OCF-CMD-FND-005-PRIMARY"]

    static func procedure(_ stored: String, pack: TVCatalogPack?) -> (TVCatalogFunction, TVCatalogCommand)? {
        guard let pack else { return nil }
        let candidates = commandIDs.contains(stored) ? [stored] + commandIDs.filter { $0 != stored } : commandIDs
        for wanted in candidates {
            for function in pack.functions {
                if let command = function.commands.first(where: { $0.id == wanted && $0.primary && $0.status == "documented" && !$0.steps.isEmpty }) {
                    return (function, command)
                }
            }
        }
        return nil
    }
}
