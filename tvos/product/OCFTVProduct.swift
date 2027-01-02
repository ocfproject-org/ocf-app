// SPDX-License-Identifier: Apache-2.0
import SwiftUI
import UIKit

@MainActor
struct TVProductView: View {
    @StateObject private var player = TVPlayback()
    #if OCF_TV_RECORDING_DEV
    @StateObject private var recordings = TVRecordingStore()
    @State private var recordingDownloadsOnly = false
    @State private var recordingPage = 0
    @State private var selectedRecordingID: String?
    @State private var recordingRequest = UUID()
    #if OCF_TV_GUIDED_DEV
    @State private var guidedPresented = false
    @State private var guidedManualPresented = false
    @State private var guidedManualActivity = false
    @State private var quickPlayPresented = false
    #if OCF_TV_MEGA_DEV
    @StateObject private var sourceModel=TVPrivateSourcesModel()
    @State private var sourcesPresented=false
    @State private var sessionSource:TVVisualAudioLocal?
    #if DEBUG && targetEnvironment(simulator) && OCF_TV_MEGA_TEST
    @State private var sourceStorageFixtureStatus=""
    #endif
    #endif
    #endif
    #endif
    @AppStorage("ocftv.volume") private var volume = 30
    @AppStorage("ocftv.rain") private var rain = 65
    @AppStorage("ocftv.cue") private var cue = 35
    @AppStorage("ocftv.reducedMotion") private var reducedMotion = false
    @AppStorage("ocftv.language") private var language = "auto"
    @AppStorage("ocftv.favoriteFunctionIDs") private var favoriteFunctionIDs = ""
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.resetFocus) private var resetFocus
    @Namespace private var settingsFocus
    @State private var visualPresented = false
    @State private var visualMotionActive = false
    @State private var page: Page = .library
    @State private var guideIndex = 0
    @State private var catalogCategory = "all"
    @State private var catalogPage = 0
    @State private var favoritesOnly = false
    @State private var selectedFunctionID: String?
    @State private var functionPage = 0
    @FocusState private var focus: Control?

    private enum Page: Equatable {
        case library, lesson, guide, settings, catalog, functionGuide
        #if OCF_TV_RECORDING_DEV
        case recordingList, recordingDetails, recordingPlayer
        #endif
    }
    private enum Control: Hashable {
        case open, guide, settings, back, transport, back10, forward10, stop
        case volumeDown, volumeUp, motion, rainDown, rainUp, cueDown, cueUp
        case languageBack, languageNext, guideBack, guideNext, left, right
        case catalog, categoryBack, categoryNext, catalogBack, catalogNext, favoriteFilter, favoriteToggle, related
        case function(String), detailBack, detailNext, visual
        #if OCF_TV_RECORDING_DEV
        case browseRecordings, downloadedRecordings, recordingPrevious, recordingNext
        case recording(String), recordingDownload, recordingCancel, recordingRemove, recordingPlay
        #if OCF_TV_GUIDED_DEV
        case guided, guidedManual, quickPlay
        #if OCF_TV_MEGA_DEV
        case sources
        #endif
        #endif
        #endif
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
                #if OCF_TV_RECORDING_DEV && OCF_TV_GUIDED_DEV
                #if OCF_TV_MEGA_DEV
                if sourcesPresented {
                    TVPrivateSourcesView(model:sourceModel,player:player,copy:copy,volume:volume,close:{sourcesPresented=false;focus = .sources},use:{local in sessionSource=local;sourcesPresented=false;quickPlayPresented=true})
                } else { guidedContent }
                #else
                guidedContent
                #endif
                #else
                ordinaryContent
                #endif
            }
            .padding(.horizontal, overlayPresented ? 0 : 90)
            .padding(.vertical, overlayPresented ? 0 : 42)
        }
        .preferredColorScheme(.dark)
        #if DEBUG && targetEnvironment(simulator) && OCF_TV_MEGA_TEST && OCF_TV_MEGA_DEV && OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
        .overlay(alignment:.bottom){if ProcessInfo.processInfo.arguments.contains("-ocf-tv-source-storage-fixture") || ProcessInfo.processInfo.arguments.contains("-ocf-tv-source-ui-fixture"){Text(sourceStorageFixtureStatus).accessibilityIdentifier("tvSourceStorageFixtureStatus")}}
        .task{if ProcessInfo.processInfo.arguments.contains("-ocf-tv-source-storage-fixture"){var stage="prepare";do{try await TVPrivateSourcesStorageProof.run(stage:{stage=$0});sourceStorageFixtureStatus="PASS"}catch{let detail:String;if let storageError=error as? AppleSourceStorageError,case .keychain(let keyStage,let status)=storageError{detail="keychain-\(keyStage.rawValue)-\(status)"}else{detail=String(describing:type(of:error))};sourceStorageFixtureStatus="FAILED:\(stage):\(detail)"}}}
        .task{if ProcessInfo.processInfo.arguments.contains("-ocf-tv-source-ui-fixture"){do{try await sourceModel.prepareCachedUIFixture();sourceStorageFixtureStatus="PASS"}catch{sourceStorageFixtureStatus="FAILED"}}}
        #endif
        #if OCF_TV_RECORDING_DEV
        .task { await recordings.refresh() }
        #endif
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
                #if OCF_TV_MEGA_DEV && OCF_TV_RECORDING_DEV && OCF_TV_GUIDED_DEV
                if phase == .background{sourceModel.cancel()}
                #endif
                #if OCF_TV_RECORDING_DEV
                recordings.cancel()
                recordingRequest = UUID()
                #endif
                #if OCF_TV_RECORDING_DEV && OCF_TV_GUIDED_DEV
                // Guided transient inactive focus is not genuine background;
                // preserve actual visible playback and pause only on background.
                if phase == .background || !guidedPresented {
                    if player.transport == .playing { player.pause() }
                    if player.transport == .playing { player.stop() }
                }
                #else
                if player.transport == .playing { player.pause() }
                // A pending asynchronous seek must not leave audio or screen
                // wake active when the app moves away from the foreground.
                if player.transport == .playing { player.stop() }
                #endif
            }
            updateDisplayPolicy()
        }
        .onChange(of: volume) { _, value in player.setVolume(value) }
        .onChange(of: reducedMotion) { _, _ in updateDisplayPolicy() }
        .onChange(of: systemReduceMotion) { _, _ in updateDisplayPolicy() }
        .onDisappear {
            #if OCF_TV_RECORDING_DEV
            recordings.cancel()
            recordingRequest = UUID()
            #endif
            player.stop()
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    #if OCF_TV_RECORDING_DEV && OCF_TV_GUIDED_DEV
    @ViewBuilder private var guidedContent:some View {
                if quickPlayPresented, let payload=TVGuidedPayload.available {
                    #if OCF_TV_MEGA_DEV
                    TVGuidedAudioPanel(payload:payload,copy:copy,player:player,volume:$volume,scene:"quickPlay",close:{quickPlayPresented=false;focus = .quickPlay;updateDisplayPolicy()},browseRecordings:{quickPlayPresented=false;openRecordingList(downloaded:false)},sessionSource:sessionSource,browseSources:{quickPlayPresented=false;sourcesPresented=true})
                    #else
                    TVGuidedAudioPanel(payload:payload,copy:copy,player:player,volume:$volume,scene:"quickPlay",close:{quickPlayPresented=false;focus = .quickPlay;updateDisplayPolicy()},browseRecordings:{quickPlayPresented=false;openRecordingList(downloaded:false)})
                    #endif
                } else if guidedManualPresented, let payload=TVGuidedPayload.available, let root=TVGuidedPayload.bundleRoot {
                    TVGuidedManualView(payload:payload,root:root,copy:copy,reduced:!motionEnabled,player:player,volume:$volume,visualActivity:{ active in guidedManualActivity=active;updateDisplayPolicy() }) {
                        guidedManualActivity=false;guidedManualPresented=false; focus = .guidedManual;updateDisplayPolicy()
                    }
                } else if guidedPresented, let payload=TVGuidedPayload.available,
                   let root=TVGuidedPayload.bundleRoot, let item=selectedRecording,
                   let record=payload.reviewed(item) {
                    TVGuidedOverlay(player:player,payload:payload,root:root,record:record,copy:copy,
                                    reduceMotion:!motionEnabled,volume:$volume) {
                        guidedPresented=false; focus = .guided;updateDisplayPolicy()
                    }
                } else { ordinaryContent }
    }
    #endif

    private var overlayPresented: Bool {
        #if OCF_TV_RECORDING_DEV && OCF_TV_GUIDED_DEV
        #if OCF_TV_MEGA_DEV
        return visualPresented || guidedPresented || guidedManualPresented || quickPlayPresented || sourcesPresented
        #else
        return visualPresented || guidedPresented || guidedManualPresented || quickPlayPresented
        #endif
        #else
        return visualPresented
        #endif
    }

    private var ordinaryContent: some View {
        Group {
                if visualPresented {
                    TVVisualPracticeView(copy: copy, pack: catalogPack,
                        audioStatus: page == .lesson ? status : nil,
                        appReduceMotion: reducedMotion, motionActive: $visualMotionActive) {
                            visualPresented = false
                            visualMotionActive = false
                            focus = page == .lesson ? .transport : .open
                            updateDisplayPolicy()
                        }
                } else { switch page {
                case .library: library
                case .lesson: lesson.onExitCommand { go(.library) }
                case .guide: guide.onExitCommand { go(.library) }
                case .settings: settings.onExitCommand { go(.library) }
                case .catalog: catalog.onExitCommand { go(.library) }
                case .functionGuide: functionGuide.onExitCommand { returnToCatalog() }
                #if OCF_TV_RECORDING_DEV
                case .recordingList: recordingList.onExitCommand { go(.library) }
                case .recordingDetails: recordingDetails.onExitCommand { returnToRecordings() }
                case .recordingPlayer: recordingPlayer.onExitCommand { go(.recordingDetails) }
                #endif
                } }
            }
    }

    #if OCF_TV_RECORDING_DEV && OCF_TV_GUIDED_DEV
    private var quickPlayButton:some View {
        let playing = player.guidedMixActive && player.guidedMixScene == "quickPlay" || player.recordingActive && player.managedRecordingKey != nil
        let titles = playing ? ["en-US":"Now playing","es":"Reproduciendo","pt-BR":"Reproduzindo","fr":"Lecture en cours","zh-Hans":"正在播放"]:["en-US":"Quick Play","es":"Reproducción rápida","pt-BR":"Reprodução rápida","fr":"Lecture rapide","zh-Hans":"快速播放"]
        return button(titles[copy.locale] ?? "Quick Play",.quickPlay,identifier:"openQuickPlay") {quickPlayPresented=true}
    }
    private var guidedManualButton:some View {
        button(["en-US":"Detailed visual practice","es":"Práctica visual detallada","pt-BR":"Prática visual detalhada","fr":"Pratique visuelle détaillée","zh-Hans":"详细视觉练习"][copy.locale] ?? "Detailed visual practice",.guidedManual,identifier:"openManualDetailedVisual") {guidedManualPresented=true}
    }
    #endif

    private func updateDisplayPolicy() {
        let audioWake = page == .lesson && motionEnabled && player.source == .lesson && player.transport == .playing && !player.seeking
        let ordinaryWake=scenePhase == .active && (audioWake || (visualPresented && visualMotionActive))
        #if OCF_TV_RECORDING_DEV && OCF_TV_GUIDED_DEV
        let recordingWake=TVGuidedDisplayRetention.holds(foreground:scenePhase != .background,visible:guidedPresented,active:player.recordingActive,playing:player.transport == .playing)
        let manualWake=TVGuidedDisplayRetention.holds(foreground:scenePhase != .background,visible:guidedManualPresented,active:guidedManualActivity,playing:guidedManualActivity)
        UIApplication.shared.isIdleTimerDisabled=ordinaryWake || recordingWake || manualWake
        #else
        UIApplication.shared.isIdleTimerDisabled=ordinaryWake
        #endif
    }

    private func go(_ target: Page) {
        #if OCF_TV_RECORDING_DEV
        recordingRequest = UUID()
        if page == .recordingDetails && target != .recordingDetails { recordings.cancel() }
        #endif
        if target == .lesson { player.prepareLesson() } else { player.stop() }
        page = target
        if target == .guide { guideIndex = 0 }
        switch target {
        case .library: focus = .open
        case .lesson: focus = .transport
        case .guide: focus = .back
        case .settings: focus = .motion
        case .catalog: focus = visibleFunctions.first.map { Control.function($0.id) } ?? Control.favoriteFilter
        case .functionGuide: focus = .detailNext
        #if OCF_TV_RECORDING_DEV
        case .recordingList: focus = visibleRecordings.first.map { Control.recording($0.id) } ?? .back
        case .recordingDetails: focus = selectedRecording.map {
            recordings.saved.contains($0.id) ? Control.recordingPlay :
                recordings.activeID == $0.id ? Control.recordingCancel : Control.recordingDownload
        } ?? .back
        case .recordingPlayer: focus = .transport
        #endif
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
                button(copy["browseFunctions"], .catalog, identifier: "openCatalog") { enterCatalog() }
                button(copy["visualTitle"], .visual, identifier: "openVisualPractice") { visualPresented = true }
            }.defaultFocus($focus, .open)
            #if OCF_TV_RECORDING_DEV
            HStack(spacing: 28) {
                button(copy["browseRecordings"], .browseRecordings, identifier: "browseRecordings") {
                    openRecordingList(downloaded: false)
                }
                button(copy["downloadedRecordings"], .downloadedRecordings, identifier: "downloadedRecordings") {
                    openRecordingList(downloaded: true)
                }
                #if OCF_TV_GUIDED_DEV
                if TVGuidedPayload.available != nil { quickPlayButton; guidedManualButton }
                #if OCF_TV_MEGA_DEV
                if TVGuidedPayload.available != nil {button(["es":"Fuentes","pt-BR":"Fontes","fr":"Sources","zh-Hans":"音源"][copy.locale] ?? "Sources",.sources,identifier:"openSources"){sourcesPresented=true}}
                #endif
                #endif
            }
            #endif
            Text(copy["noAudio"]).font(.system(size: 26)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .onAppear { focus = .open }
    }

    // Public written catalog remains fully offline. Its stable IDs also key
    // user-owned favorites; no recording availability or remote cache is implied.
    private var writtenCatalogScope: String {
        #if OCF_TV_RECORDING_DEV
        return copy["recordingGuideScope"]
        #else
        return copy["catalogScope"]
        #endif
    }
    private let catalogPageSize = 6
    private var catalogPack: TVCatalogPack? { TVCatalog.pack(copy.locale) }
    private var favorites: Set<String> { Set(favoriteFunctionIDs.split(separator: ",").map(String.init)) }
    private var filteredFunctions: [TVCatalogFunction] {
        (catalogPack?.functions ?? []).filter {
            (catalogCategory == "all" || $0.category == catalogCategory) && (!favoritesOnly || favorites.contains($0.id))
        }
    }
    private var catalogPageCount: Int { max(1, (filteredFunctions.count + catalogPageSize - 1) / catalogPageSize) }
    private var visibleFunctions: [TVCatalogFunction] {
        let page = min(max(0, catalogPage), catalogPageCount - 1)
        return Array(filteredFunctions.dropFirst(page * catalogPageSize).prefix(catalogPageSize))
    }
    private var selectedFunction: TVCatalogFunction? {
        catalogPack?.functions.first { $0.id == selectedFunctionID }
    }
    private var categoryTitle: String {
        catalogPack?.categories.first { $0.id == catalogCategory }?.title ?? copy["allCategories"]
    }

    private func enterCatalog() {
        catalogCategory = "all"
        catalogPage = 0
        selectedFunctionID = nil
        favoritesOnly = false
        go(.catalog)
    }

    private func returnToCatalog() {
        catalogPage = min(catalogPage, catalogPageCount - 1)
        go(.catalog)
        if let id = selectedFunctionID, visibleFunctions.contains(where: {$0.id == id}) { focus = .function(id) }
    }

    private func chooseCategory(_ offset: Int) {
        let categories = ["all"] + (catalogPack?.categories.map(\.id) ?? [])
        let current = categories.firstIndex(of: catalogCategory) ?? 0
        catalogCategory = categories[(current + offset + categories.count) % categories.count]
        catalogPage = 0
    }

    private func openFunction(_ id: String) {
        guard catalogPack?.functions.contains(where: {$0.id == id}) == true else { return }
        selectedFunctionID = id
        functionPage = 0
        go(.functionGuide)
    }

    private func toggleFavorite(_ id: String) {
        guard catalogPack?.functions.contains(where: {$0.id == id}) == true else { return }
        var updated = favorites
        if updated.contains(id) { updated.remove(id) } else { updated.insert(id) }
        favoriteFunctionIDs = updated.sorted().joined(separator: ",")
    }

    private var catalog: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text(copy["catalogTitle"]).font(.system(size: 46, weight: .bold)).accessibilityIdentifier("catalogHeading")
                Spacer()
                button(copy["back"], .back, identifier: "catalogBackToLibrary") { go(.library) }
            }
            Text(writtenCatalogScope).font(.system(size: 27)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if catalogPack != nil {
                HStack(spacing: 18) {
                    Text(copy["category"]).font(.system(size: 31, weight: .semibold))
                    button("‹", .categoryBack, identifier: "categoryPrevious") { chooseCategory(-1) }
                        .accessibilityLabel(Text(copy["previous"] + " " + copy["category"]))
                    Text(categoryTitle).font(.system(size: 31, weight: .medium))
                        .frame(minWidth: 280).accessibilityIdentifier("categoryValue")
                    button("›", .categoryNext, identifier: "categoryNext") { chooseCategory(1) }
                        .accessibilityLabel(Text(copy["next"] + " " + copy["category"]))
                    Spacer()
                    button(copy["favoritesOnly"] + ": " + copy[favoritesOnly ? "on" : "off"], .favoriteFilter,
                           identifier: "favoriteFilter") { favoritesOnly.toggle(); catalogPage = 0 }
                }
                if visibleFunctions.isEmpty {
                    Text(copy["emptyCatalog"]).font(.system(size: 37)).foregroundStyle(.secondary)
                        .frame(height: 280, alignment: .center).accessibilityIdentifier("emptyCatalog")
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22), count: 3), spacing: 20) {
                        ForEach(visibleFunctions) { function in
                            Button { openFunction(function.id) } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text(function.title).font(.system(size: 32, weight: .semibold)).lineLimit(2)
                                        Spacer(minLength: 0)
                                        if favorites.contains(function.id) {
                                            Image(systemName: "star.fill").foregroundStyle(.yellow).accessibilityHidden(true)
                                        }
                                    }
                                    Text(function.id).font(.system(size: 24, design: .monospaced)).foregroundStyle(.secondary)
                                }.frame(maxWidth: .infinity, minHeight: 98, alignment: .leading)
                            }
                            .buttonStyle(.bordered)
                            .focused($focus, equals: .function(function.id))
                            .accessibilityIdentifier("function-" + function.id)
                            .accessibilityLabel(Text(function.title + ", " + function.id))
                        }
                    }
                }
                HStack {
                    button("‹", .catalogBack, identifier: "catalogPrevious") { catalogPage = max(0, catalogPage - 1) }
                        .disabled(catalogPage == 0).accessibilityLabel(Text(copy["previous"]))
                    Text("\(copy["page"]) \(min(catalogPage + 1, catalogPageCount)) / \(catalogPageCount)")
                        .font(.system(size: 30, design: .monospaced)).accessibilityIdentifier("catalogPageValue")
                    button("›", .catalogNext, identifier: "catalogNext") { catalogPage = min(catalogPageCount - 1, catalogPage + 1) }
                        .disabled(catalogPage + 1 >= catalogPageCount).accessibilityLabel(Text(copy["next"]))
                    Spacer()
                    Text("\(filteredFunctions.count)").font(.system(size: 30, design: .monospaced))
                        .accessibilityIdentifier("catalogCount")
                }
            } else {
                Text(copy["catalogUnavailable"]).font(.system(size: 35)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .defaultFocus($focus, visibleFunctions.first.map { Control.function($0.id) } ?? Control.favoriteFilter)
        .onAppear {
            if let id = selectedFunctionID, visibleFunctions.contains(where: {$0.id == id}) { focus = .function(id) }
            else { focus = visibleFunctions.first.map { Control.function($0.id) } ?? Control.favoriteFilter }
        }
    }

    private struct DetailPage {
        let title: String
        let paragraphs: [String]
        var relatedID: String? = nil
    }

    private func detailPages(_ function: TVCatalogFunction, _ pack: TVCatalogPack) -> [DetailPage] {
        var pages = [DetailPage(title: copy["overview"], paragraphs: [function.description, pack.preparation])]
        if !function.tip.isEmpty { pages.append(DetailPage(title: copy["explanation"], paragraphs: [function.tip])) }
        // Page by whole authored paragraphs, never truncate or reword a cue.
        func append(_ title: String, _ paragraphs: [String]) {
            var group: [String] = []
            var length = 0
            for paragraph in paragraphs where !paragraph.isEmpty {
                if !group.isEmpty && (length + paragraph.count > 360 || group.count >= 3) {
                    pages.append(DetailPage(title: title, paragraphs: group)); group = []; length = 0
                }
                group.append(paragraph); length += paragraph.count
            }
            if !group.isEmpty { pages.append(DetailPage(title: title, paragraphs: group)) }
        }
        for command in function.commands {
            let cue = command.displayCue
            let original = pack.provisionalText ? [copy["recordedCue"] + ": " + command.spokenCue] : []
            append(copy["procedure"] + " · " + cue,
                   original + command.steps.enumerated().map { "\($0.offset + 1). \($0.element)" })
            append(copy["usage"] + " · " + cue, [command.usage])
            append(copy["explanation"] + " · " + cue, [command.explanation])
        }
        append(copy["duration"], function.duration)
        for related in function.related {
            let title = pack.functions.first { $0.id == related.id }?.title ?? related.id
            pages.append(DetailPage(title: copy["related"] + " · " + title, paragraphs: [related.reason], relatedID: related.id))
        }
        return pages
    }

    private var functionGuide: some View {
        VStack(alignment: .leading, spacing: 28) {
            if let function = selectedFunction, let pack = catalogPack {
                let pages = detailPages(function, pack)
                let row = pages[min(max(0, functionPage), pages.count - 1)]
                HStack(spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(function.title).font(.system(size: 46, weight: .bold)).accessibilityIdentifier("functionHeading")
                        Text(function.id).font(.system(size: 28, design: .monospaced)).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                Text(pack.provisionalText ? copy["provisional"] : copy["catalogTitle"])
                    .font(.system(size: 26)).foregroundStyle(.cyan).accessibilityIdentifier("guideLocaleStatus")
                Text(row.title).font(.system(size: 41, weight: .semibold)).accessibilityIdentifier("functionSection")
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(Array(row.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                        Text(paragraph).font(.system(size: 36)).fixedSize(horizontal: false, vertical: true)
                    }
                }.accessibilityIdentifier("functionBody")
                Spacer(minLength: 0)
                // Keep every reading action in one visible remote focus row.
                // A diagonal jump to a detached header button cannot be
                // reached reliably by the native Siri Remote focus engine.
                HStack(spacing: 22) {
                    button("‹", .detailBack, identifier: "functionPrevious") { functionPage = max(0, functionPage - 1) }
                        .disabled(functionPage == 0).accessibilityLabel(Text(copy["previous"]))
                    Text("\(copy["page"]) \(functionPage + 1) / \(pages.count)").font(.system(size: 31, design: .monospaced))
                        .accessibilityIdentifier("functionPageValue")
                    button("›", .detailNext, identifier: "functionNext") { functionPage = min(pages.count - 1, functionPage + 1) }
                        .disabled(functionPage + 1 >= pages.count).accessibilityLabel(Text(copy["next"]))
                    button(copy[favorites.contains(function.id) ? "unfavorite" : "favorite"], .favoriteToggle,
                           identifier: "favoriteFunction") { toggleFavorite(function.id) }
                    if let id = row.relatedID, pack.functions.contains(where: {$0.id == id}) {
                        button(copy["openRelated"], .related, identifier: "openRelated") { openFunction(id) }
                    }
                    button(copy["backCatalog"], .back, identifier: "functionBack") { returnToCatalog() }
                    Spacer(minLength: 0)
                }.defaultFocus($focus, .detailNext)
                Text(writtenCatalogScope).font(.system(size: 25)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(copy["catalogUnavailable"]).font(.system(size: 35))
                button(copy["backCatalog"], .back, identifier: "functionBack") { returnToCatalog() }
                Spacer()
            }
        }.onAppear { focus = .detailNext }
    }

    #if OCF_TV_RECORDING_DEV
    private var filteredRecordings: [TVRecordingOffer] {
        recordings.offers.filter {
            !recordingDownloadsOnly || recordings.saved.contains($0.id) || recordings.partial[$0.id] != nil
        }
    }
    private var recordingPageCount: Int { max(1, (filteredRecordings.count + 5) / 6) }
    private var visibleRecordings: [TVRecordingOffer] {
        Array(filteredRecordings.dropFirst(min(max(0, recordingPage), recordingPageCount-1)*6).prefix(6))
    }
    private var selectedRecording: TVRecordingOffer? {
        recordings.offers.first { $0.id == selectedRecordingID }
    }
    private func openRecordingList(downloaded: Bool) {
        recordingDownloadsOnly = downloaded; recordingPage = 0; selectedRecordingID = nil
        go(.recordingList)
        Task { await recordings.refresh() }
    }
    private func returnToRecordings() {
        recordingPage = min(recordingPage, recordingPageCount-1)
        go(.recordingList)
        if let id = selectedRecordingID, visibleRecordings.contains(where: { $0.id == id }) {
            focus = .recording(id)
        }
    }
    private func recordingState(_ item: TVRecordingOffer) -> String {
        if recordings.activeID == item.id { return copy["recordingDownloading"] }
        if recordings.saved.contains(item.id) { return copy["recordingSaved"] }
        if recordings.partial[item.id] != nil { return copy["recordingPartial"] }
        return copy["recordingNotSaved"]
    }
    private func recordingTime(_ seconds: Double) -> String {
        let value = Int(max(0, seconds.isFinite ? seconds : 0))
        return String(format: "%02d:%02d", value/60, value%60)
    }
    private func recordingSize(_ bytes: Int64) -> String {
        String(format: "%.1f MiB", Double(bytes)/1_048_576)
    }
    private var recordingList: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text(copy[recordingDownloadsOnly ? "downloadedRecordings" : "browseRecordings"])
                    .font(.system(size: 46, weight: .bold)).accessibilityIdentifier("recordingListHeading")
                Spacer()
                button(copy["back"], .back, identifier: "recordingListBack") { go(.library) }
            }
            Text(copy[recordings.offers.first?.fixture == true ? "recordingFixtureScope" : "recordingScope"]).font(.system(size: 27)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(copy["recordingStorage"]): \(recordingSize(recordings.used)) / 512 MiB")
                .font(.system(size: 26)).accessibilityIdentifier("recordingStorage")
            if recordings.checking {
                ProgressView().accessibilityLabel(Text(copy["recordingChecking"])).accessibilityIdentifier("recordingChecking")
            }
            if visibleRecordings.isEmpty {
                Text(copy[recordingDownloadsOnly ? "recordingEmptyDownloads" : "recordingUnavailable"])
                    .font(.system(size: 34)).frame(height: 280)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 22), count: 3), spacing: 18) {
                    ForEach(visibleRecordings) { item in
                        Button {
                            selectedRecordingID = item.id
                            go(.recordingDetails)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(item.title).font(.system(size: 32, weight: .semibold)).lineLimit(2)
                                Text("\(item.locale) · \(item.edition) · \(recordingTime(item.duration))")
                                    .font(.system(size: 23)).foregroundStyle(.secondary)
                                Text(recordingState(item)).font(.system(size: 25)).foregroundStyle(.cyan)
                            }
                            .frame(maxWidth: .infinity, minHeight: 114, alignment: .leading)
                        }.buttonStyle(.bordered).focused($focus, equals: .recording(item.id))
                            .accessibilityIdentifier("recording-"+item.id)
                    }
                }
            }
            HStack(spacing: 22) {
                button("‹", .recordingPrevious, identifier: "recordingPrevious") {
                    recordingPage = max(0, recordingPage-1)
                }.disabled(recordingPage == 0).accessibilityLabel(Text(copy["previous"]))
                Text("\(min(recordingPage, recordingPageCount-1)+1) / \(recordingPageCount)")
                    .font(.system(size: 30)).accessibilityIdentifier("recordingPage")
                button("›", .recordingNext, identifier: "recordingNext") {
                    recordingPage = min(recordingPageCount-1, recordingPage+1)
                }.disabled(recordingPage >= recordingPageCount-1).accessibilityLabel(Text(copy["next"]))
                Spacer()
            }
            Spacer(minLength: 0)
        }.onAppear {
            focus = selectedRecordingID.flatMap { id in visibleRecordings.contains(where: {$0.id == id}) ? Control.recording(id) : nil }
                ?? visibleRecordings.first.map { Control.recording($0.id) } ?? .back
        }
    }
    private var recordingDetails: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                Text(copy["recordingDetails"]).font(.system(size: 45, weight: .bold))
                Spacer()
                button(copy["recordingBack"], .back, identifier: "recordingDetailBack") { returnToRecordings() }
            }
            if let item = selectedRecording {
                Text(item.title).font(.system(size: 48, weight: .bold)).accessibilityIdentifier("recordingTitle")
                Text("\(copy["recordingLanguage"]): \(item.locale) · \(copy["recordingVoice"]): \(item.voice)")
                    .font(.system(size: 30)).accessibilityIdentifier("recordingMetadata")
                Text("\(copy["recordingEdition"]): \(item.edition) · \(item.format.uppercased()) · \(recordingTime(item.duration)) · \(recordingSize(item.bytes))")
                    .font(.system(size: 29)).foregroundStyle(.secondary)
                Text(recordingState(item)).font(.system(size: 32, weight: .semibold)).accessibilityIdentifier("recordingState")
                if recordings.activeID == item.id {
                    ProgressView(value: min(1, Double(recordings.progress)/Double(item.bytes))).tint(.cyan)
                    Text("\(recordingSize(recordings.progress)) / \(recordingSize(item.bytes))")
                        .font(.system(size: 27)).accessibilityIdentifier("recordingProgress")
                }
                Text(copy[recordings.status]).font(.system(size: 28)).foregroundStyle(.secondary)
                    .accessibilityIdentifier("recordingFeedback")
                HStack(spacing: 22) {
                    if recordings.activeID == item.id {
                        button(copy["recordingCancel"], .recordingCancel, identifier: "cancelRecording") { recordings.cancel() }
                    } else {
                        if recordings.saved.contains(item.id) {
                            button(copy["recordingPlay"], .recordingPlay, identifier: "playRecording") { startVerifiedRecording(item) }
                        } else {
                            button(copy[recordings.partial[item.id] != nil ? "recordingResumeDownload" : "recordingDownload"],
                                   .recordingDownload, identifier: "downloadRecording") {
                                recordings.download(item)
                                focus = .recordingCancel
                            }.disabled(recordings.activeID != nil)
                        }
                        if recordings.saved.contains(item.id) || recordings.partial[item.id] != nil {
                            button(copy["recordingRemove"], .recordingRemove, identifier: "removeRecording") {
                                Task { await recordings.remove(item); focus = .recordingDownload }
                            }.disabled(recordings.activeID != nil)
                        }
                    }
                }
                Text(copy["recordingCacheScope"]).font(.system(size: 26)).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .onChange(of: recordings.activeID) { _, active in
            if active == nil, let item = selectedRecording, page == .recordingDetails {
                focus = recordings.saved.contains(item.id) ? .recordingPlay : .recordingDownload
            }
        }
        .onAppear {
            if let item = selectedRecording {
                focus = recordings.saved.contains(item.id) ? .recordingPlay :
                    recordings.activeID == item.id ? .recordingCancel : .recordingDownload
            }
        }
    }
    private func startVerifiedRecording(_ item: TVRecordingOffer) {
        // Cold validation may hash many bytes. A late result cannot start audio
        // after leaving the screen, changing selection, Stop or backgrounding.
        let request = UUID()
        recordingRequest = request
        Task {
            guard let verified = await recordings.verified(item), recordingRequest == request,
                  scenePhase == .active, selectedRecordingID == item.id,
                  page == .recordingDetails || page == .recordingPlayer else { return }
            go(.recordingPlayer)
            player.startRecording(verified, volume: volume)
        }
    }
    private var recordingPlayer: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack {
                Text(copy["recordingNowPlaying"]).font(.system(size: 46, weight: .bold))
                    .accessibilityIdentifier("recordingPlayerHeading")
                Spacer()
                button(copy["recordingBack"], .back, identifier: "recordingPlayerBack") { go(.recordingDetails) }
            }
            if let item = selectedRecording {
                Text(item.title).font(.system(size: 50, weight: .bold)).accessibilityIdentifier("recordingPlayingTitle")
                Text("\(item.locale) · \(item.voice) · \(item.edition)")
                    .font(.system(size: 32)).foregroundStyle(.secondary)
                if player.recordingDuration > 0 {
                    ProgressView(value: min(1, player.elapsed/player.recordingDuration)).tint(.cyan)
                }
                Text("\(recordingTime(player.elapsed)) / \(player.recordingDuration > 0 ? recordingTime(player.recordingDuration) : "--:--")")
                    .font(.system(size: 38, weight: .semibold, design: .monospaced))
                    .accessibilityIdentifier("recordingClock")
                Text(status).font(.system(size: 32)).accessibilityIdentifier("recordingTransportStatus")
                HStack(spacing: 22) {
                    button(copy[player.transport == .playing ? "pause" : player.transport == .paused ? "resume" : "start"],
                           .transport, identifier: "recordingTransport") {
                        if player.recordingActive {
                            if player.transport == .playing { player.pause() } else { player.resume() }
                        } else { startVerifiedRecording(item) }
                    }.disabled(player.seeking)
                    button(copy["back10"], .back10, identifier: "recordingBack10") { player.seek(by: -10) }
                        .disabled(!player.recordingActive || player.seeking || player.recordingDuration <= 0)
                    button(copy["forward10"], .forward10, identifier: "recordingForward10") { player.seek(by: 10) }
                        .disabled(!player.recordingActive || player.seeking || player.recordingDuration <= 0)
                    button(copy["stop"], .stop, identifier: "recordingStop") {
                        recordingRequest = UUID(); player.stop(); focus = .transport
                    }.disabled(!player.recordingActive)
                }.defaultFocus($focus, .transport)
                levelRow(copy["volume"], value: $volume, down: .volumeDown, up: .volumeUp, identifier: "recordingVolume")
                    .frame(maxWidth: 780, alignment: .leading)
                #if OCF_TV_GUIDED_DEV
                if player.recordingActive, player.guidedVerifiedOffer?.id == item.id,
                   TVGuidedPayload.available?.reviewed(item) != nil {
                    button(["en-US":"Guided visual meditation", "es":"Meditación visual guiada", "pt-BR":"Meditação visual guiada", "fr":"Méditation visuelle guidée", "zh-Hans":"引导式视觉冥想"][copy.locale] ?? "Guided visual meditation",
                           .guided, identifier:"openGuidedVisual") { guidedPresented=true }
                } else { Text(copy["recordingNoSync"]).font(.system(size: 27)).foregroundStyle(.secondary) }
                #else
                Text(copy["recordingNoSync"]).font(.system(size: 27)).foregroundStyle(.secondary)
                #endif
            }
            Spacer()
        }.onAppear { focus = .transport }
        .onPlayPauseCommand {
            guard player.recordingActive, !player.seeking else { return }
            if player.transport == .playing { player.pause() }
            else if player.transport == .paused { player.resume() }
        }
    }
    #endif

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
                button(copy["visualTitle"], .visual, identifier: "lessonVisualPractice") { visualPresented = true }
            }.defaultFocus($focus, .transport)
            #if OCF_TV_RECORDING_DEV && OCF_TV_GUIDED_DEV
            if TVGuidedPayload.available != nil { guidedManualButton }
            #endif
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
