// SPDX-License-Identifier: Apache-2.0
// Explicit full offline rendered session from verified local lane files only.
#if OCF_TV_MEGA_DEV && OCF_TV_GUIDED_DEV && OCF_TV_RECORDING_DEV
import Foundation
import CryptoKit

private enum TVGuidedExportError:Error{case failed,cancelled}
final class TVGuidedExportJob:@unchecked Sendable {
    private let lock=NSLock();private var stopped=false
    private let notify:@Sendable(UInt64,UInt64)->Void
    init(progress:@escaping @Sendable (UInt64,UInt64)->Void){notify=progress}
    func cancel(){lock.lock();stopped=true;lock.unlock()}
    private func update(_ done:UInt64,_ total:UInt64)->Int32{lock.lock();let active = !stopped;lock.unlock();if active{notify(done,total)};return active ? 1:0}
    private func optionalCString<T>(_ value:String?,_ body:(UnsafePointer<CChar>?)->T)->T{if let value{return value.withCString{body($0)}};return body(nil)}
    struct Result:Sendable{let file:URL;let sha:String;let seconds:Double}
    func render(mix:TVVisualAudioVerified,prefs:TVVisualAudioPreferences,master:Double,cover:Data,output:URL)throws->Result{
        guard master.isFinite,(0...1).contains(master),mix.duration.isFinite,mix.duration>=26,mix.duration<=3600,!cover.isEmpty,cover.count<=2_097_152 else{throw TVGuidedExportError.failed}
        let file=output.appendingPathComponent("OCF-session.flac"),frames=UInt64((mix.duration*48_000).rounded()),context=Unmanaged.passUnretained(self).toOpaque()
        let callback:ocf_export_progress={done,total,context in guard let context else{return 0};return Unmanaged<TVGuidedExportJob>.fromOpaque(context).takeUnretainedValue().update(done,total)}
        let status=optionalCString(mix.bed?.url.path){bed in optionalCString(mix.narration?.url.path){voice in optionalCString(mix.ambience?.url.path){ambient in
            let voices:[ocf_timeline_voice]=voice.map{[ocf_timeline_voice(path:$0,start_frame:0,gain:Float(prefs.narrationGain))]} ?? []
            return voices.withUnsafeBufferPointer{buffer in
                var block=ocf_timeline_block(bed:bed,frames:frames,voices:buffer.baseAddress,voice_count:UInt32(buffer.count),bed_repeat:bed==nil ? 0:1,bed_gain:Float(prefs.bedGain),bed_offset:0,bed_window_start:0,bed_original_frames:0)
                return file.path.withCString{destination in "OCF Guided Session".withCString{title in cover.withUnsafeBytes{image in ocf_render_guided_visual_mix_flac_v1(&block,ambient,Float(prefs.ambienceGain),Float(master),destination,title,image.baseAddress?.assumingMemoryBound(to:UInt8.self),UInt32(cover.count),callback,context)}}}
            }
        }}}
        guard status==0,update(frames,frames) != 0 else{try? FileManager.default.removeItem(at:file);throw TVGuidedExportError.cancelled}
        let seconds=file.path.withCString{ocf_inspect_file($0)};guard seconds.isFinite,abs(seconds-mix.duration)<=0.025 else{try? FileManager.default.removeItem(at:file);throw TVGuidedExportError.failed}
        let input=try FileHandle(forReadingFrom:file);defer{try? input.close()};var digest=SHA256();while let bytes=try input.read(upToCount:1<<20),!bytes.isEmpty{guard update(frames,frames) != 0 else{throw TVGuidedExportError.cancelled};digest.update(data:bytes)}
        return Result(file:file,sha:digest.finalize().map{String(format:"%02x",$0)}.joined(),seconds:seconds)
    }
}
#endif
