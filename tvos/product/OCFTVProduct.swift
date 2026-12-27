// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import UIKit

@MainActor
struct TVProductView: View {
    @StateObject private var player = TVPlayback()
    @AppStorage("ocftv.volume") private var volume = 30
    @AppStorage("ocftv.rain") private var rain = 65
    @AppStorage("ocftv.cue") private var cue = 35
    @AppStorage("ocftv.reducedMotion") private var reducedMotion = false
    @AppStorage("ocftv.language") private var language = "auto"
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.resetFocus) private var resetFocus
    @Namespace private var settingsFocus
    @State private var page: Page = .library
    @State private var guideIndex = 0
    @FocusState private var focus: Control?

    private enum Page: Equatable { case library, lesson, guide, settings }
    private enum Control: Hashable {
        case open, guide, settings, back, transport, back10, forward10, stop
        case volumeDown, volumeUp, motion, rainDown, rainUp, cueDown, cueUp
        case languageBack, languageNext, guideBack, guideNext, left, right
    }

    private var copy: TVContent { TVContent(locale: TVContent.language(language)) }
    private var motionEnabled: Bool { !reducedMotion && !systemReduceMotion }
    private var status: String { copy[player.seeking ? "seeking" : player.transport.rawValue] }
    private var time: String {
        let seconds = Int(player.elapsed)
        return String(format: "%02d:%02d / 01:00", seconds / 60, seconds % 60)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.035, green: 0.064, blue: 0.16),
                                    Color(red: 0.085, green: 0.13, blue: 0.25),
                                    Color(red: 0.03, green: 0.09, blue: 0.15)],
                           startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
            Group {
                switch page {
                case .library: library
                case .lesson: lesson.onExitCommand { go(.library) }
                case .guide: guide.onExitCommand { go(.library) }
                case .settings: settings.onExitCommand { go(.library) }
                }
            }
            .padding(.horizontal, 90)
            .padding(.vertical, 42)
        }
        .preferredColorScheme(.dark)
        .task {
            player.setVolume(volume)
            while !Task.isCancelled {
                player.refresh()
                updateDisplayPolicy()
                do { try await Task.sleep(nanoseconds: 100_000_000) } catch { break }
            }
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                if player.transport == .playing { player.pause() }
                // A pending asynchronous seek must not leave audio or screen
                // wake active when the app moves away from the foreground.
                if player.transport == .playing { player.stop() }
            }
            updateDisplayPolicy()
        }
        .onChange(of: volume) { _, value in player.setVolume(value) }
        .onChange(of: reducedMotion) { _, _ in updateDisplayPolicy() }
        .onChange(of: systemReduceMotion) { _, _ in updateDisplayPolicy() }
        .onDisappear { player.stop(); UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func updateDisplayPolicy() {
        UIApplication.shared.isIdleTimerDisabled = page == .lesson && scenePhase == .active &&
            motionEnabled && player.source == .lesson && player.transport == .playing && !player.seeking
    }

    private func go(_ target: Page) {
        if target == .lesson { player.prepareLesson() } else { player.stop() }
        page = target
        if target == .guide { guideIndex = 0 }
        switch target {
        case .library: focus = .open
        case .lesson: focus = .transport
        case .guide: focus = .back
        case .settings: focus = .motion
        }
        updateDisplayPolicy()
    }

    private func button(_ title: String, _ id: Control, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 32, weight: .semibold)).lineLimit(2)
        }
        .buttonStyle(.bordered)
        .focused($focus, equals: id)
        .accessibilityIdentifier(identifier)
    }

    private var header: some View {
        HStack(spacing: 24) {
            if let url = Bundle.main.url(forResource: "ocf-app-icon-full-1024", withExtension: "png"),
               let artwork = UIImage(contentsOfFile: url.path) {
                Image(uiImage: artwork).resizable().aspectRatio(contentMode: .fit)
                    .frame(width: 108, height: 108).clipShape(RoundedRectangle(cornerRadius: 18))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("Open Consciousness Functions").font(.system(size: 52, weight: .bold))
                Text(copy["subtitle"]).font(.system(size: 29)).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var library: some View {
        VStack(alignment: .leading, spacing: 32) {
            header
            Text(copy["library"]).font(.system(size: 46, weight: .semibold)).accessibilityIdentifier("libraryHeading")
            HStack(spacing: 42) {
                QuietVisual(elapsed: 0, motion: false).frame(width: 360, height: 310)
                VStack(alignment: .leading, spacing: 16) {
                    Text(copy["lesson"]).font(.system(size: 54, weight: .bold)).accessibilityIdentifier("lessonTitle")
                    Text("\(copy["practiceDuration"])  ·  \(copy["offline"])").font(.system(size: 30, weight: .semibold)).foregroundStyle(.cyan)
                    Text(copy["lessonDescription"]).font(.system(size: 32)).fixedSize(horizontal: false, vertical: true)
                    Text(copy["lessonScope"]).font(.system(size: 26)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 28) {
                button(copy["openLesson"], .open, identifier: "openLesson") { go(.lesson) }
                    .disabled(!copy.complete)
                button(copy["guide"], .guide, identifier: "openGuide") { go(.guide) }
                button(copy["settings"], .settings, identifier: "openSettings") { go(.settings) }
            }.defaultFocus($focus, .open)
            Text(copy["noAudio"]).font(.system(size: 26)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .onAppear { focus = .open }
    }

    private func toggleTransport() {
        guard !player.seeking else { return }
        switch player.transport {
        case .playing: player.pause()
        case .paused: player.resume()
        default: player.startLesson(volume: volume, rain: rain, cue: cue)
        }
        updateDisplayPolicy()
    }

    private var lesson: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text(copy["lesson"]).font(.system(size: 46, weight: .bold))
                Spacer()
                button(copy["back"], .back, identifier: "lessonBack") { go(.library) }
            }
            HStack(spacing: 64) {
                QuietVisual(elapsed: player.elapsed, motion: motionEnabled)
                    .frame(width: 490, height: 450)
                VStack(alignment: .leading, spacing: 28) {
                    Text(copy[player.captionKey]).font(.system(size: 47, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("caption")
                    if !motionEnabled {
                        Text(copy["staticVisual"]).font(.system(size: 27)).foregroundStyle(.secondary)
                            .accessibilityIdentifier("staticVisual")
                    }
                    ProgressView(value: min(1, player.elapsed / TVPlayback.duration))
                        .tint(.cyan).accessibilityHidden(true)
                    Text(time).font(.system(size: 36, weight: .semibold, design: .monospaced))
                        .accessibilityIdentifier("lessonClock")
                    Text(status).font(.system(size: 29)).foregroundStyle(.secondary)
                        .accessibilityIdentifier("transportStatus")
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 22) {
                button(copy[player.transport == .playing ? "pause" : player.transport == .paused ? "resume" : "start"],
                       .transport, identifier: "transport") { toggleTransport() }
                    .disabled(!copy.complete)
                button(copy["back10"], .back10, identifier: "back10") { player.seek(by: -10) }
                    .disabled(!player.lessonActive)
                button(copy["forward10"], .forward10, identifier: "forward10") { player.seek(by: 10) }
                    .disabled(!player.lessonActive)
                button(copy["stop"], .stop, identifier: "stop") { player.stop(); updateDisplayPolicy(); focus = .transport }
                    .disabled(!player.lessonActive)
            }.defaultFocus($focus, .transport)
            levelRow(copy["volume"], value: $volume, down: .volumeDown, up: .volumeUp, identifier: "lessonVolume")
                .frame(maxWidth: 780, alignment: .leading)
            Spacer(minLength: 0)
        }
        .onAppear { focus = .transport }
        .onPlayPauseCommand { if !player.seeking { toggleTransport() } }
    }

    private var guide: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack {
                Text(copy["guide"]).font(.system(size: 46, weight: .bold)).accessibilityIdentifier("guideHeading")
                Spacer()
                button(copy["back"], .back, identifier: "guideBackToLibrary") { go(.library) }
            }.defaultFocus($focus, .back)
            Text(copy["guideScope"]).font(.system(size: 28)).foregroundStyle(.secondary)
            if copy.guide.indices.contains(guideIndex) {
                let section = copy.guide[guideIndex]
                VStack(alignment: .leading, spacing: 16) {
                    Text(section.title).font(.system(size: 43, weight: .bold)).accessibilityIdentifier("guideSection")
                    Text(section.text).font(.system(size: 32)).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    button("‹", .guideBack, identifier: "guidePrevious") { guideIndex = max(0, guideIndex - 1) }
                        .disabled(guideIndex == 0).accessibilityLabel(Text(copy["previous"]))
                    Text("\(guideIndex + 1) / \(copy.guide.count)").font(.system(size: 32, design: .monospaced))
                    button("›", .guideNext, identifier: "guideNext") { guideIndex = min(copy.guide.count - 1, guideIndex + 1) }
                        .disabled(guideIndex + 1 == copy.guide.count).accessibilityLabel(Text(copy["next"]))
                }
            }
            Text(copy["stereoTest"]).font(.system(size: 37, weight: .semibold))
            Text(copy["stereoHint"]).font(.system(size: 29))
            HStack(spacing: 22) {
                button(copy["left"], .left, identifier: "stereoLeft") { player.stereo(left: true, volume: volume) }
                button(copy["right"], .right, identifier: "stereoRight") { player.stereo(left: false, volume: volume) }
                button(copy["stop"], .stop, identifier: "stereoStop") { player.stop() }
                Text(status).font(.system(size: 26)).accessibilityIdentifier("stereoStatus")
            }
            Text(copy["attribution"]).font(.system(size: 24)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }.onAppear { focus = .back }
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text(copy["settings"]).font(.system(size: 46, weight: .bold)).accessibilityIdentifier("settingsHeading")
                Spacer()
                button(copy["back"], .back, identifier: "settingsBack") { go(.library) }
            }
            HStack {
                Text(copy["motion"]).font(.system(size: 33, weight: .semibold))
                Spacer()
                button(copy[reducedMotion ? "on" : "off"], .motion, identifier: "motionToggle") { reducedMotion.toggle() }
                    .prefersDefaultFocus(true, in: settingsFocus)
            }
            levelRow(copy["volume"], value: $volume, down: .volumeDown, up: .volumeUp, identifier: "volume")
            levelRow(copy["rain"], value: $rain, down: .rainDown, up: .rainUp, identifier: "rain")
            levelRow(copy["cue"], value: $cue, down: .cueDown, up: .cueUp, identifier: "cue")
            Text(copy["setupAudio"]).font(.system(size: 26)).foregroundStyle(.secondary)
            HStack {
                Text(copy["language"]).font(.system(size: 33, weight: .semibold))
                Spacer()
                button("‹", .languageBack, identifier: "languagePrevious") { cycleLanguage(-1) }
                    .accessibilityLabel(Text(copy["decrease"] + " " + copy["language"]))
                Text(TVContent.languageNames[language] ?? copy["automatic"])
                    .font(.system(size: 31, weight: .medium)).frame(minWidth: 320)
                    .accessibilityIdentifier("languageValue")
                button("›", .languageNext, identifier: "languageNext") { cycleLanguage(1) }
                    .accessibilityLabel(Text(copy["increase"] + " " + copy["language"]))
            }
            Spacer(minLength: 0)
        }
        .focusScope(settingsFocus)
        .defaultFocus($focus, .motion, priority: .userInitiated)
        .onAppear {
            focus = .motion
            resetFocus(in: settingsFocus)
        }
    }

    private func bounded(_ value: Int) -> Int { min(100, max(0, value)) }
    private func levelRow(_ title: String, value: Binding<Int>, down: Control, up: Control, identifier: String) -> some View {
        HStack(spacing: 22) {
            Text(title).font(.system(size: 32, weight: .semibold))
            Spacer()
            button("−", down, identifier: identifier + "Down") { value.wrappedValue = max(0, bounded(value.wrappedValue) - 10) }
                .accessibilityLabel(Text(copy["decrease"] + " " + title))
            Text("\(bounded(value.wrappedValue))%").font(.system(size: 32, weight: .medium, design: .monospaced))
                .frame(width: 120).accessibilityIdentifier(identifier + "Value")
            button("+", up, identifier: identifier + "Up") { value.wrappedValue = min(100, bounded(value.wrappedValue) + 10) }
                .accessibilityLabel(Text(copy["increase"] + " " + title))
        }
    }

    private func cycleLanguage(_ offset: Int) {
        let options = TVContent.locales
        let current = options.firstIndex(of: language) ?? 0
        language = options[(current + offset + options.count) % options.count]
        guideIndex = 0
    }
}

/// Low-contrast, slow, decorative visual. Not a breathing metronome, Focus
/// signal, therapeutic claim or REBAL animation. The native clock freezes it
/// during pause and real-time seeking changes its phase rather than wall time.
private struct QuietVisual: View {
    let elapsed: Double
    let motion: Bool
    var body: some View {
        let scale = motion ? 0.89 + 0.11 * (1 + sin(elapsed * .pi / 6)) / 2 : 0.95
        ZStack {
            Circle().fill(RadialGradient(colors: [.cyan.opacity(0.26), .blue.opacity(0.12), .clear],
                                         center: .center, startRadius: 0, endRadius: 230))
            ForEach(0..<4) { index in
                Circle().strokeBorder(.cyan.opacity(0.17 + Double(index) * 0.06), lineWidth: 2)
                    .padding(CGFloat(index) * 36 + 18)
            }
            Circle().fill(.cyan.opacity(0.55)).frame(width: 16, height: 16)
        }
        .scaleEffect(scale).accessibilityHidden(true)
    }
}

@main
struct OCFTVProduct: App {
    var body: some Scene { WindowGroup { TVProductView() } }
}
