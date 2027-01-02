// SPDX-License-Identifier: Apache-2.0
import Combine
import Foundation

/// The native 48 kHz timeline clock is the only source of lesson progress.
/// Layer gains belong to the assembled timeline; only master gain changes live.
@MainActor
final class TVPlayback: ObservableObject {
    enum Transport: String { case ready, playing, paused, stopped, finished, failed }
    enum Source: Equatable {
        case none, lesson, stereo
        #if OCF_TV_RECORDING_DEV
        case recording
        #if OCF_TV_GUIDED_DEV
        case guidedMix
        #if OCF_TV_MEGA_DEV
        case sourcePreview
        #endif
        #endif
        #endif
    }
    static let duration = 60.0
    static let cueSeconds: [UInt64] = [20, 40, 55]
    static let rate: UInt64 = 48_000

    private let engine = ocf_engine_new()
    @Published private(set) var transport: Transport = .ready
    @Published private(set) var source: Source = .none
    @Published private(set) var elapsed = 0.0
    @Published private(set) var seeking = false

    deinit { if let engine { ocf_engine_free(engine) } }

    var active: Bool { transport == .playing || transport == .paused }
    var lessonActive: Bool { source == .lesson && active }
    #if OCF_TV_RECORDING_DEV
    @Published private(set) var recordingDuration = 0.0
    #if OCF_TV_GUIDED_DEV
    @Published private(set) var guidedVerifiedOffer: TVRecordingOffer?
    @Published private(set) var guidedMixScene:String?
    @Published private(set) var guidedMixDuration=0.0
    @Published private(set) var managedRecordingKey:String?
    var guidedMixActive:Bool{source == .guidedMix && active}
    private func optionalCString<R>(_ value:String?,_ body:(UnsafePointer<CChar>?)->R)->R{if let value{return value.withCString{body($0)}};return body(nil)}
    /// Exact #591 shared engine visual mix, one owned native output. Explicit
    /// audio start only; never replace a recording or other playing route.
    func startGuidedMix(_ mix:TVVisualAudioVerified,prefs:TVVisualAudioPreferences,scene:String,volume:Int)->Bool{
        guard !active,let engine,prefs.hasAudio,mix.duration.isFinite,mix.duration>=26,mix.duration<=3600,(prefs.bed==nil)==(mix.bed==nil),(prefs.narration==nil)==(mix.narration==nil),(prefs.ambience==nil)==(mix.ambience==nil) else{return false}
        for row in [mix.bed,mix.narration,mix.ambience].compactMap({$0}) {let seconds=row.url.path.withCString{ocf_file_duration($0)};guard seconds.isFinite,seconds>0,abs(seconds-row.offer.seconds)<=0.005 else{return false}}
        stop();ocf_master(engine,Float(prefs.masterGain ?? Double(volume)/100))
        let result=optionalCString(mix.bed?.url.path){bedPath in optionalCString(mix.narration?.url.path){voicePath in optionalCString(mix.ambience?.url.path){ambiencePath in
            let voices:[ocf_timeline_voice]=voicePath.map{[ocf_timeline_voice(path:$0,start_frame:0,gain:Float(prefs.narrationGain))]} ?? []
            return voices.withUnsafeBufferPointer { buffer in
                var block=ocf_timeline_block(bed:bedPath,frames:UInt64((mix.duration*Double(Self.rate)).rounded()),voices:buffer.baseAddress,voice_count:UInt32(buffer.count),bed_repeat:bedPath==nil ? 0:1,bed_gain:Float(prefs.bedGain),bed_offset:0,bed_window_start:0,bed_original_frames:0)
                return ocf_play_guided_visual_mix_v1(engine,&block,ambiencePath,Float(prefs.ambienceGain))
            }
        }}}
        guard result==0,abs(ocf_timeline_duration(engine)-mix.duration)<0.01 else{fail();return false}
        source = .guidedMix;transport = .playing;elapsed=0;guidedMixScene=scene;guidedMixDuration=mix.duration;refresh();return true
    }
    /// Whole private recording, never implicitly classified or split into a mix lane.
    #if OCF_TV_MEGA_DEV
    var sourcePreviewActive:Bool{source == .sourcePreview && active}
    func startSourcePreview(_ receipt:TVPrivatePreviewReceipt,volume:Int)->Bool{
        guard !active,let engine,receipt.duration.isFinite,receipt.duration>0 else{return false};stop();ocf_master(engine,gain(volume))
        guard receipt.url.path.withCString({ocf_play_file_excerpt(engine,$0,0,min(30,receipt.duration))})==0 else{fail();return false}
        source = .sourcePreview;transport = .playing;refresh();return true
    }
    #endif
    func startManagedRecording(_ verified:TVVerifiedPrivateRecording,volume:Int)->Bool{
        guard !active,let engine else{return false};let item=verified.local
        let duration=item.url.path.withCString{ocf_file_duration($0)}
        guard duration.isFinite,duration>0,abs(duration-item.offer.seconds)<=0.01 else{return false}
        stop();ocf_master(engine,gain(volume))
        guard item.url.path.withCString({ocf_play_recording(engine,$0,0,0,0)})==0 else{fail();return false}
        source = .recording;transport = .playing;recordingDuration=duration;managedRecordingKey=item.offer.key;refresh();return true
    }
    func setGuidedMixGain(_ lane:Int,_ value:Double,scene:String)->Bool{guard guidedMixActive,guidedMixScene==scene,let engine,(0...2).contains(lane),value.isFinite,value>=0,value<=1 else{return false};return ocf_guided_visual_mix_gain_v1(engine,UInt32(lane),Float(value))==0}
    #endif
    var recordingActive: Bool { source == .recording && active }

    func startRecording(_ verified: TVVerifiedRecording, volume: Int) {
        stop()
        guard let engine else { fail(); return }
        ocf_master(engine, gain(volume))
        let code = verified.url.path.withCString { ocf_play_recording(engine, $0, 0, 0, 0) }
        guard code == 0 else { fail(); return }
        // Track metadata may arrive asynchronously from the decoder. Do not
        // invent duration or fail a valid startup while it is still loading.
        recordingDuration = 0
        source = .recording
        #if OCF_TV_GUIDED_DEV
        guidedVerifiedOffer = verified.offer
        #endif
        transport = .playing
        refresh()
    }
    #endif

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

    func startLesson(volume: Int, rain: Int, cue: Int) {
        stop()
        guard let engine,
              let bed = Bundle.main.url(forResource: "rain", withExtension: "flac"),
              let marker = Bundle.main.url(forResource: "SettleCue", withExtension: "wav") else {
            fail(); return
        }
        // File paths and block/voice records are copied into the staged native
        // timeline before the C call returns, as guaranteed by engine.h.
        ocf_master(engine, gain(volume))
        let result = bed.path.withCString { bedPath in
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
        #if OCF_TV_RECORDING_DEV
        if recordingActive {
            guard let engine, !seeking, offset.isFinite, recordingDuration > 0 else { return }
            let current = ocf_track_elapsed(engine)
            guard current.isFinite, current >= 0 else { fail(); return }
            let target = min(max(0, recordingDuration - 0.05), max(0, current + offset))
            guard ocf_track_seek(engine, target) == 0 else { fail(); return }
            seeking = true
            refresh()
            return
        }
        #endif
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
        #if OCF_TV_RECORDING_DEV && OCF_TV_GUIDED_DEV
        if source == .guidedMix {
            let actual=ocf_timeline_elapsed(engine);if actual.isFinite,actual>=0{elapsed=min(guidedMixDuration,actual)}
            switch ocf_state(engine){case Int32(OCF_PLAYING):transport = .playing;case Int32(OCF_PAUSED):transport = .paused;case Int32(OCF_FAILED):fail();case Int32(OCF_IDLE),Int32(OCF_EXPIRED):let natural=elapsed>=guidedMixDuration-0.05 || ocf_state(engine)==Int32(OCF_EXPIRED) || ocf_take_whole_timeline_receipt(engine)==1;_ = ocf_stop(engine);source = .none;seeking=false;if natural{elapsed=guidedMixDuration;transport = .finished}else{transport = .stopped};default:fail()};return
        }
        #endif
        if source == .lesson {
            let actual = ocf_timeline_elapsed(engine)
            if actual.isFinite, actual >= 0 { elapsed = min(Self.duration, actual) }
        }
        #if OCF_TV_RECORDING_DEV
        if source == .recording {
            let duration = ocf_track_duration(engine)
            if duration.isFinite, duration > 0 { recordingDuration = duration }
            let actual = ocf_track_elapsed(engine)
            if actual.isFinite, actual >= 0 { elapsed = min(recordingDuration, actual) }
            switch ocf_state(engine) {
            case Int32(OCF_PLAYING): transport = .playing
            case Int32(OCF_PAUSED): transport = .paused
            case Int32(OCF_FAILED): fail()
            case Int32(OCF_IDLE), Int32(OCF_EXPIRED):
                let natural = (recordingDuration > 0 && elapsed >= recordingDuration - 0.05) ||
                    ocf_take_whole_track_receipt(engine) == 1
                _ = ocf_stop(engine)
                source = .none
                seeking = false
                if natural { elapsed = recordingDuration; transport = .finished }
                else { elapsed = 0; transport = .stopped }
            default: fail()
            }
            return
        }
        #endif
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
            _ = ocf_stop(engine)
            source = .none
            seeking = false
            if wasLesson && natural { elapsed = Self.duration; transport = .finished }
            else { transport = .stopped }
        default: fail()
        }
    }

    func stop() {
        if let engine { _ = ocf_stop(engine) }
        source = .none
        seeking = false
        elapsed = 0
        #if OCF_TV_RECORDING_DEV
        recordingDuration = 0
        #if OCF_TV_GUIDED_DEV
        guidedVerifiedOffer = nil
        guidedMixScene=nil;guidedMixDuration=0;managedRecordingKey=nil
        #endif
        #endif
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
