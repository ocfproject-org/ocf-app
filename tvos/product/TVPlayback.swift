// SPDX-License-Identifier: Apache-2.0
import Combine
import Foundation

/// The native 48 kHz timeline clock is the only source of lesson progress.
/// Layer gains belong to the assembled timeline; only master gain changes live.
@MainActor
final class TVPlayback: ObservableObject {
    enum Transport: String { case ready, playing, paused, stopped, finished, failed }
    enum Source: Equatable { case none, lesson, stereo, live }
    static let duration = 60.0
    static let cueSeconds: [UInt64] = [20, 40, 55]
    static let rate: UInt64 = 48_000

    struct Preset: Identifiable {
        let id: String
        let title: String
        var source: String { "ocf-farfield:" + id }
    }

    // The linked engine owns both the allowlist and its display names. A
    // build without the SDK returns nil for the first entry.
    static let presets: [Preset] = {
        var result: [Preset] = []
        while let id = ocf_farfield_preset_id(UInt32(result.count)),
              let title = ocf_farfield_preset_title(UInt32(result.count)) {
            result.append(Preset(id: String(cString: id), title: String(cString: title)))
        }
        return result
    }()

    private let engine = ocf_engine_new()
    @Published private(set) var transport: Transport = .ready
    @Published private(set) var source: Source = .none
    @Published private(set) var elapsed = 0.0
    @Published private(set) var seeking = false
    @Published private(set) var remaining: Int?

    deinit { if let engine { ocf_engine_free(engine) } }

    var active: Bool { transport == .playing || transport == .paused }
    var lessonActive: Bool { source == .lesson && active }
    var captionKey: String {
        if elapsed >= 55 { return "caption55" }
        if elapsed >= 40 { return "caption40" }
        if elapsed >= 20 { return "caption20" }
        return "caption0"
    }

    private func gain(_ percent: Int) -> Float { Float(min(100, max(0, percent))) / 100 }

    func setVolume(_ percent: Int) {
        if let engine { ocf_master(engine, gain(percent)) }
    }

    func startLesson(volume: Int, rain: Int, cue: Int, preset: Preset? = nil) {
        stop()
        let bedSource = preset?.source ?? Bundle.main.url(forResource: "rain", withExtension: "flac")?.path
        guard let engine,
              let bedSource,
              let marker = Bundle.main.url(forResource: "SettleCue", withExtension: "wav") else {
            fail(); return
        }
        // File paths and block/voice records are copied into the staged native
        // timeline before the C call returns, as guaranteed by engine.h.
        ocf_master(engine, gain(volume))
        let result = bedSource.withCString { bedPath in
            marker.path.withCString { cuePath in
                let voices = Self.cueSeconds.map {
                    ocf_timeline_voice(path: cuePath, start_frame: $0 * Self.rate, gain: gain(cue))
                }
                return voices.withUnsafeBufferPointer { buffer in
                    var block = ocf_timeline_block(
                        bed: bedPath, frames: UInt64(Self.duration) * Self.rate,
                        voices: buffer.baseAddress, voice_count: UInt32(buffer.count),
                        bed_repeat: 1, bed_gain: gain(rain), bed_offset: 0,
                        bed_window_start: 0, bed_original_frames: 0
                    )
                    return ocf_play_timeline_v2(engine, &block, 1, Self.duration, 1.0)
                }
            }
        }
        guard result == 0, abs(ocf_timeline_duration(engine) - Self.duration) < 0.01 else {
            fail(); return
        }
        source = .lesson
        transport = .playing
        elapsed = 0
        refresh()
    }

    func startLive(_ preset: Preset, minutes: Int, volume: Int) {
        stop()
        guard let engine, (0...1440).contains(minutes) else { fail(); return }
        ocf_master(engine, gain(volume))
        // Use the same primary lane and pause-aware timer as Quick Play.
        // A repeating live source keeps one continuous stream until stopped.
        let result = preset.source.withCString { path in
            var mix = ocf_mix_config()
            mix.files.0 = path
            mix.gains.0 = 1
            mix.noise_color = -1
            mix.loop_mask = 1
            mix.stop_after = Double(minutes * 60)
            mix.fade = minutes > 0 ? 1 : 0
            return ocf_play_mix(engine, &mix)
        }
        guard result == 0 else { fail(); return }
        source = .live
        transport = .playing
        refresh()
    }

    func stereo(left: Bool, volume: Int) {
        stop()
        guard let engine, let file = Bundle.main.url(
            forResource: left ? "stereo-check-left" : "stereo-check-right", withExtension: "wav"
        ) else { fail(); return }
        ocf_master(engine, gain(volume))
        let result = file.path.withCString { ocf_play_recording(engine, $0, 0, 0, 0) }
        guard result == 0 else { fail(); return }
        source = .stereo
        transport = .playing
        refresh()
    }

    func pause() {
        guard let engine, transport == .playing, !seeking else { return }
        if ocf_pause(engine) == 0 { refresh() } else { fail() }
    }

    func resume() {
        guard let engine, transport == .paused, !seeking else { return }
        if ocf_resume(engine) == 0 { refresh() } else { fail() }
    }

    func seek(by offset: Double) {
        guard let engine, lessonActive, !seeking else { return }
        let current = ocf_timeline_elapsed(engine)
        guard current.isFinite, current >= 0 else { fail(); return }
        let target = min(Self.duration - 0.05, max(0, current + offset))
        guard ocf_timeline_seek(engine, target) == 0 else { fail(); return }
        seeking = true
        refresh()
    }

    func refresh() {
        guard let engine, source != .none else { return }
        if seeking {
            let state = ocf_track_seek_state(engine)
            if state == Int32(OCF_SEEK_FAILED) { fail(); return }
            if state == Int32(OCF_SEEK_IDLE) { seeking = false }
        }
        if source == .lesson {
            let actual = ocf_timeline_elapsed(engine)
            if actual.isFinite, actual >= 0 { elapsed = min(Self.duration, actual) }
        } else if source == .live {
            let seconds = ocf_remaining(engine)
            let next = seconds.isFinite && seconds >= 0 ? Int(ceil(seconds)) : nil
            if remaining != next { remaining = next }
        }
        switch ocf_state(engine) {
        case Int32(OCF_PLAYING): transport = .playing
        case Int32(OCF_PAUSED): transport = .paused
        case Int32(OCF_FAILED): fail()
        case Int32(OCF_IDLE), Int32(OCF_EXPIRED):
            let completed = source == .lesson && elapsed >= Self.duration - 0.05
            // Native expiry may clear live elapsed before the final poll;
            // the explicit timer/receipt can still establish natural finish.
            let natural = completed || ocf_state(engine) == Int32(OCF_EXPIRED) ||
                (source == .lesson && ocf_take_whole_timeline_receipt(engine) == 1)
            let wasLesson = source == .lesson
            let wasLive = source == .live
            _ = ocf_stop(engine)
            source = .none
            remaining = nil
            seeking = false
            if wasLesson && natural { elapsed = Self.duration; transport = .finished }
            else if wasLive && natural { transport = .finished }
            else { transport = .stopped }
        default: fail()
        }
    }

    func stop() {
        if let engine { _ = ocf_stop(engine) }
        source = .none
        remaining = nil
        seeking = false
        elapsed = 0
        transport = .stopped
    }

    func prepareLesson() {
        stop()
        transport = .ready
    }

    private func fail() {
        stop()
        transport = .failed
    }
}
