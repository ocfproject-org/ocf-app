// SPDX-License-Identifier: Apache-2.0
// Credential-free QA target. Not the OCF tvOS product or a Store candidate.
import Combine
import Foundation
import SwiftUI

@MainActor
final class TVProofPlayback: ObservableObject {
    private let engine = ocf_engine_new()
    private let fixture = Bundle.main.url(
        forResource: "TVProofStereo",
        withExtension: "flac"
    )
    @Published private(set) var status = "Ready"
    @Published private(set) var proof = "No automated playback has run."

    deinit {
        if let engine {
            ocf_engine_free(engine)
        }
    }

    @discardableResult
    func play() -> Bool {
        guard let engine, let fixture else {
            status = "Missing native engine or bundled stereo fixture"
            return false
        }
        ocf_master(engine, 0.25)
        let result = fixture.path.withCString {
            ocf_play_recording(engine, $0, 0, 0, 0)
        }
        status = result == 0 ? "Playing local synthetic stereo fixture" : "Native Play failed (\(result))"
        return result == 0
    }

    @discardableResult
    func pause() -> Bool {
        guard let engine else { return false }
        let result = ocf_pause(engine)
        status = result == 0 ? "Paused" : "Native Pause failed (\(result))"
        return result == 0
    }

    @discardableResult
    func resume() -> Bool {
        guard let engine else { return false }
        let result = ocf_resume(engine)
        status = result == 0 ? "Resumed" : "Native Resume failed (\(result))"
        return result == 0
    }

    @discardableResult
    func seekMidpoint() -> Bool {
        guard let engine else { return false }
        let result = ocf_track_seek(engine, 1.0)
        status = result == 0 ? "Seeking to 1.0 seconds" : "Native Seek failed (\(result))"
        return result == 0
    }

    @discardableResult
    func stop() -> Bool {
        guard let engine else { return false }
        let result = ocf_stop(engine)
        status = result == 0 ? "Stopped" : "Native Stop failed (\(result))"
        return result == 0
    }

    /// This reads the actual native C engine clock; it does not simulate UI
    /// state or add a test playback implementation. Run only on explicit
    /// simulator QA launch without relying on an audible host output.
    func runSelfTestIfRequested() async {
        guard CommandLine.arguments.contains("--ocf-tvos-native-selftest") else { return }
        guard let engine, let fixture else { finish("FAIL missing engine or fixture"); return }
        let duration = fixture.path.withCString { ocf_file_duration($0) }
        guard duration > 1.9 && duration < 2.1 else {
            finish("FAIL bundled fixture duration \(duration)")
            return
        }
        guard play(), await until({ ocf_state(engine) == Int32(OCF_PLAYING) &&
            ocf_track_elapsed(engine) > 0.01 && ocf_track_elapsed(engine) < 0.8 }) else {
            stop()
            finish("FAIL native playback clock did not advance")
            return
        }
        guard pause(), ocf_state(engine) == Int32(OCF_PAUSED) else {
            stop()
            finish("FAIL native pause")
            return
        }
        let paused = ocf_track_elapsed(engine)
        try? await Task.sleep(nanoseconds: 150_000_000)
        guard abs(ocf_track_elapsed(engine) - paused) < 0.03 else {
            stop()
            finish("FAIL paused clock advanced")
            return
        }
        guard seekMidpoint(),
              await until({ ocf_track_seek_state(engine) == Int32(OCF_SEEK_IDLE) &&
                  abs(ocf_track_elapsed(engine) - 1.0) < 0.03 }),
              ocf_state(engine) == Int32(OCF_PAUSED) else {
            stop()
            finish("FAIL native paused seek")
            return
        }
        guard resume(), await until({ ocf_state(engine) == Int32(OCF_PLAYING) &&
            ocf_track_elapsed(engine) > 1.05 && ocf_track_elapsed(engine) < 2.0 }) else {
            stop()
            finish("FAIL native resumed clock")
            return
        }
        guard stop(), ocf_state(engine) == Int32(OCF_IDLE) else {
            finish("FAIL native stop")
            return
        }
        finish("PASS native decoder, playback clock, pause, seek, resume, stop")
    }

    private func until(_ condition: () -> Bool) async -> Bool {
        for _ in 0..<80 {
            if condition() { return true }
            try? await Task.sleep(nanoseconds: 25_000_000)
        }
        return false
    }

    private func finish(_ report: String) {
        proof = report
        guard let caches = FileManager.default.urls(
            for: .cachesDirectory,
            in: .userDomainMask
        ).first else { return }
        do {
            // Disposable/re-downloadable test evidence only. No cloud account,
            // personal data, network, or claim of persistent tvOS media storage.
            try FileManager.default.createDirectory(at: caches, withIntermediateDirectories: true)
            try report.write(
                to: caches.appendingPathComponent("OCFTVNativeProof.txt"),
                atomically: true,
                encoding: .utf8
            )
        } catch {
            proof = "FAIL writing simulator QA receipt: \(error)"
        }
    }
}

@MainActor
struct TVNativeProofView: View {
    @StateObject private var player = TVProofPlayback()
    @FocusState private var control: Control?

    private enum Control: Hashable {
        case play, pause, seek, resume, stop
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 42) {
            Text("OCF • Apple TV engineering proof")
                .font(.largeTitle)
            Text("Native tvOS simulator-only QA. Bundled synthetic stereo fixture; no account, network, Labs scene, or Store release.")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(player.status)
                .font(.title2)
            HStack(spacing: 30) {
                Button("Play") { player.play() }
                    .focused($control, equals: .play)
                Button("Pause") { player.pause() }
                    .focused($control, equals: .pause)
                Button("Seek 1s") { player.seekMidpoint() }
                    .focused($control, equals: .seek)
                Button("Resume") { player.resume() }
                    .focused($control, equals: .resume)
                Button("Stop") { player.stop() }
                    .focused($control, equals: .stop)
            }
            .defaultFocus($control, .play)
            Text(player.proof)
                .font(.headline)
            Spacer()
        }
        .padding(80)
        .task {
            await player.runSelfTestIfRequested()
        }
    }
}

@main
struct OCFTVNativeProofApp: App {
    var body: some Scene {
        WindowGroup {
            TVNativeProofView()
        }
    }
}
