// SPDX-License-Identifier: Apache-2.0
import Foundation
import SwiftUI

/// Original silent procedural backdrop, independent of all audio and OCF
/// recordings. No flashes, metronome, timed breathing, or private Labs scenes.
private struct TVHorizon: View {
    let elapsed: Double
    let motion: Bool
    var body: some View {
        GeometryReader { geo in
            let phase = CGFloat(motion ? sin(elapsed / 37) : 0)
            let size = min(geo.size.width, geo.size.height)
            ZStack {
                LinearGradient(colors: [Color(red: 0.03, green: 0.07, blue: 0.16),
                                        Color(red: 0.06, green: 0.19, blue: 0.25),
                                        Color(red: 0.03, green: 0.08, blue: 0.16)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(RadialGradient(colors: [.cyan.opacity(0.26), .mint.opacity(0.07), .clear],
                                             center: .center, startRadius: 0, endRadius: size * 0.45))
                    .frame(width: size * 0.9, height: size * 0.9)
                    .offset(x: phase * size * 0.07, y: -size * 0.10)
                ForEach(0..<4) { index in
                    Ellipse().strokeBorder(.cyan.opacity(0.14), lineWidth: 2)
                        .frame(width: geo.size.width * (0.70 - CGFloat(index) * 0.11), height: size * (0.43 - CGFloat(index) * 0.065))
                        .offset(y: size * 0.12 + CGFloat(index) * 9 + phase * 6)
                }
            }
        }.accessibilityHidden(true)
    }
}

struct TVVisualPracticeView: View {
    let copy: TVContent
    let pack: TVCatalogPack?
    let audioStatus: String?
    let appReduceMotion: Bool
    @Binding var motionActive: Bool
    let close: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage("ocftv.visualMinutes") private var minutes = 5
    @AppStorage("ocftv.visualRepeat") private var repeating = false
    @AppStorage("ocftv.visualStatic") private var staticVisual = false
    @AppStorage("ocftv.visualExpanded") private var expanded = false
    @AppStorage("ocftv.visualCommandID") private var commandID = TVVisualPracticeSelection.commandIDs[0]
    @State private var clock = TVVisualClock()
    @State private var step = 0
    @FocusState private var focus: Control?
    private enum Control: Hashable { case transport, seekBack, seekForward, stop, close, duration, repeatMode, motion, expand, procedure, previousStep, nextStep }
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    private var motion: Bool { !staticVisual && !systemReduceMotion && !appReduceMotion }
    private var selected: (TVCatalogFunction, TVCatalogCommand)? { TVVisualPracticeSelection.procedure(commandID, pack: pack) }
    private var steps: [String] { selected?.1.steps ?? [] }
    private var time: String {
        func stamp(_ seconds: Double) -> String { let count = Int(seconds); return String(format: "%02d:%02d", count / 60, count % 60) }
        return stamp(clock.elapsed) + " / " + stamp(clock.duration)
    }

    private func control(_ title: String, _ id: Control, _ identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).font(.system(size: 30, weight: .semibold)).lineLimit(2) }
            .buttonStyle(.bordered).focused($focus, equals: id).accessibilityIdentifier(identifier)
    }
    private func toggle() { clock.toggle(now: now, repeating: repeating); wake() }
    private func wake() { motionActive = clock.transport == .playing && motion && scenePhase == .active }
    private func changeDuration() {
        guard !clock.active else { return }
        let choices = TVVisualClock.minutes
        let index = choices.firstIndex(of: minutes) ?? 0
        minutes = choices[(index + 1) % choices.count]
        clock.configure(minutes: minutes)
    }
    private func nextProcedure() {
        let choices = TVVisualPracticeSelection.commandIDs
        let index = choices.firstIndex(of: selected?.1.id ?? commandID) ?? 0
        commandID = choices[(index + 1) % choices.count]
        step = 0
    }
    private func leave() { clock.stop(); motionActive = false; close() }

    var body: some View {
        ZStack {
            // Expanded mode uses the entire TV backdrop, keeping native
            // transport and manual-step controls visible and focusable.
            if expanded { TVHorizon(elapsed: clock.elapsed, motion: motion).ignoresSafeArea() }
            VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(copy["visualTitle"]).font(.system(size: 46, weight: .bold)).accessibilityIdentifier("visualHeading")
                Spacer()
                Text(copy[clock.transport.rawValue]).font(.system(size: 30)).accessibilityIdentifier("visualStatus")
                Text(time).font(.system(size: 36, design: .monospaced)).accessibilityIdentifier("visualClock")
            }
            Text(copy["visualScope"]).font(.system(size: 26)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if let audioStatus {
                HStack(spacing: 28) {
                    Text(copy["visualAudioSeparate"] + ": " + audioStatus).foregroundStyle(.cyan)
                        .accessibilityIdentifier("visualAudioStatus")
                    Text(copy["visualRemote"]).foregroundStyle(.secondary)
                }.font(.system(size: 26))
            }
            ZStack {
                if !expanded {
                    TVHorizon(elapsed: clock.elapsed, motion: motion)
                        .clipShape(RoundedRectangle(cornerRadius: 28))
                }
                HStack(alignment: .center) {
                    if expanded { Spacer(minLength: 0) } else { Spacer().frame(width: 530) }
                    VStack(alignment: .leading, spacing: 16) {
                        if let selection = selected {
                            Text(selection.0.title + " · " + selection.1.displayCue).font(.system(size: 35, weight: .semibold))
                                .accessibilityIdentifier("visualProcedure")
                            if pack?.provisionalText == true {
                                Text(copy["recordedCue"] + ": " + selection.1.spokenCue).font(.system(size: 25)).foregroundStyle(.secondary)
                            }
                            Text("\(copy["visualStep"]) \(min(step + 1, steps.count)) / \(steps.count)").font(.system(size: 26))
                                .accessibilityIdentifier("visualStepIndex")
                            Text(steps[min(step, steps.count - 1)]).font(.system(size: 42, weight: .medium))
                                .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("visualStepText")
                        } else {
                            Text(copy["visualNoGuide"]).font(.system(size: 35)).fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("visualNoGuide")
                        }
                        Text(copy["visualManual"]).font(.system(size: 26)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !motion { Text(copy["staticVisual"]).font(.system(size: 25)).accessibilityIdentifier("visualStaticStatus") }
                    }
                    .padding(28).frame(maxWidth: expanded ? 960 : .infinity, alignment: .leading)
                    .background(.black.opacity(0.63), in: RoundedRectangle(cornerRadius: 22))
                    Spacer(minLength: 0)
                }.padding(28)
            }.frame(maxHeight: .infinity)
            ProgressView(value: min(1, clock.elapsed / clock.duration)).tint(.cyan).accessibilityHidden(true)
            HStack(spacing: 14) {
                control(copy[clock.transport == .playing ? "pause" : clock.transport == .paused ? "resume" : "start"], .transport, "visualTransport") { toggle() }
                control("−30 s", .seekBack, "visualSeekBack") { clock.seek(by: -30, now: now, repeating: repeating) }.disabled(!clock.active).accessibilityLabel(Text(copy["visualSeekBack"]))
                control("+30 s", .seekForward, "visualSeekForward") { clock.seek(by: 30, now: now, repeating: repeating) }.disabled(!clock.active).accessibilityLabel(Text(copy["visualSeekForward"]))
                control(copy["stop"], .stop, "visualStop") { clock.stop(); wake(); focus = .transport }.disabled(!clock.active)
                control(copy["visualPreviousStep"], .previousStep, "visualPreviousStep") { step = max(0, step - 1) }.disabled(step == 0 || steps.isEmpty)
                control(copy["visualNextStep"], .nextStep, "visualNextStep") { step = min(steps.count - 1, step + 1) }.disabled(steps.isEmpty || step + 1 >= steps.count)
                Spacer(minLength: 0)
                control(copy["visualBack"], .close, "visualClose") { leave() }
            }.defaultFocus($focus, .transport)
            HStack(spacing: 14) {
                control(copy["visualDuration"] + ": \(minutes) min", .duration, "visualDuration") { changeDuration() }.disabled(clock.active)
                control(copy["visualRepeat"] + ": " + copy[repeating ? "on" : "off"], .repeatMode, "visualRepeat") { repeating.toggle() }
                control(copy["visualMotion"] + ": " + copy[motion ? "on" : "off"], .motion, "visualMotion") { staticVisual.toggle(); wake() }.disabled(systemReduceMotion || appReduceMotion)
                control(copy[expanded ? "visualCompact" : "visualExpand"], .expand, "visualExpand") { expanded.toggle() }
                control(copy["visualChooseGuide"], .procedure, "visualChooseGuide") { nextProcedure() }.disabled(selected == nil)
                Spacer(minLength: 0)
            }
            }
            .padding(.horizontal, 90).padding(.vertical, 42)
        }
        .onAppear {
            let safe = TVVisualClock.minutes.contains(minutes) ? minutes : 5
            minutes = safe; clock.configure(minutes: safe); step = 0; focus = .transport; wake()
        }
        .task {
            while !Task.isCancelled {
                if clock.transport == .playing { clock.refresh(now: now, repeating: repeating); wake() }
                do { try await Task.sleep(nanoseconds: 100_000_000) } catch { break }
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { clock.pause(now: now, repeating: repeating) }; wake() }
        .onChange(of: systemReduceMotion) { _, _ in wake() }
        .onChange(of: appReduceMotion) { _, _ in wake() }
        .onDisappear { motionActive = false }
        .onPlayPauseCommand { toggle() }
        .onExitCommand { leave() }
    }
}
