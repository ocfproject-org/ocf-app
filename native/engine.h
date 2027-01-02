// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
#if defined(_WIN32)
#define OCF_API __declspec(dllexport)
#else
#define OCF_API __attribute__((visibility("default")))
#endif
typedef struct ocf_engine ocf_engine;
#if defined(OCF_LABS_VISUAL_AUDIO)
// Single visual consumer. Read returns interleaved floating-point stereo at
// the native 48 kHz output clock. Stop the consumer before destroying e.
OCF_API void ocf_labs_visual_enable(ocf_engine* e, int enabled);
OCF_API uint32_t ocf_labs_visual_read(ocf_engine* e, float* interleaved,
                                   uint32_t max_frames);
#endif
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
// Experimental native diagnostic only; no UI binding or playback change.
OCF_API int ocf_labs_analysis_enable(ocf_engine* e, int enabled);
OCF_API int ocf_labs_analysis_latest(ocf_engine* e, uint64_t* first_frame,
                                    double* left_rms, double* right_rms);
typedef struct ocf_labs_spectrum {
  uint64_t first_frame;
  uint32_t sample_rate, pair_count, modulation_count, ambiguous;
  double left_hz[24], right_hz[24];
  uint32_t modulation_channel[2];
  double modulation_carrier_hz[2], modulation_rate_hz[2], modulation_depth[2];
} ocf_labs_spectrum;
OCF_API int ocf_labs_analysis_spectrum(ocf_engine* e, ocf_labs_spectrum* output);
#endif
enum { OCF_IDLE, OCF_PLAYING, OCF_PAUSED, OCF_EXPIRED, OCF_FAILED };
// File lanes: ambience, recorded bed or complete recording, scheduled speech.
// gains[3] is generic noise. noise_color is -1 for none, 0 white, 1 pink,
// 2 brown, 3 stereo-sweeping pink. File flags use the
// corresponding lane bit for whole-source repeat; the speech gap is relative
// to the end of its measured decoded length.
typedef struct ocf_mix_config {
  const char* files[3];
  float gains[4];
  int noise_color;
  unsigned int loop_mask;
  double stop_after;
  double fade;
  double speech_offset;
  double speech_length;
  double speech_gap;
  double ambience_crossfade;
} ocf_mix_config;
OCF_API int ocf_play_mix(ocf_engine* e, const ocf_mix_config* mix);
// Quick Play: lane 0 source, exactly one lane 1 file or generated noise.
// Reserve full primary headroom while changing its independent gain;
// epoch_ms == 0 keeps the ordinary pause-aware audio timer.
OCF_API int ocf_play_quick_mix(ocf_engine* e, const ocf_mix_config* mix, int64_t epoch_ms);
// Replaces only the generated-noise lane; keeps all three original file lanes.
OCF_API int ocf_play_mix_ambience(ocf_engine* e, const ocf_mix_config* mix, const char* ambience);
// Absolute UTC milliseconds since Unix epoch. Requires an end within the
// next 24 hours. A pause does not extend it. A positive stop_after can end
// playback sooner (e.g. file EOF plus a continuous background).
OCF_API int ocf_play_mix_until(ocf_engine* e, const ocf_mix_config* mix, int64_t epoch_ms);
// Ordered blocks at the native 48 kHz playback clock. Paths are copied.
typedef struct ocf_timeline_voice {
  const char* path;
  uint64_t start_frame;
  float gain;
} ocf_timeline_voice;
typedef struct ocf_timeline_block {
  const char* bed;
  uint64_t frames;
  const ocf_timeline_voice* voices;
  uint32_t voice_count;
  uint32_t bed_repeat;
  float bed_gain;
  // Frame coordinates at 48 kHz. For full sources, window fields are zero.
  // For a portable window, bed_offset is relative to the included file,
  // while edge envelopes use the coordinates of the original full source.
  uint64_t bed_offset;
  uint64_t bed_window_start;
  uint64_t bed_original_frames;
} ocf_timeline_block;
OCF_API int ocf_play_timeline_v2(ocf_engine* e, const ocf_timeline_block* blocks,
                              uint32_t count, double seconds, double fade);
// Independent, authored stereo texture. Samples are already enveloped.
typedef struct ocf_timeline_sweep {
  const char* path;
  uint64_t start_frame;
} ocf_timeline_sweep;
OCF_API int ocf_play_timeline_sweeps(ocf_engine* e, const ocf_timeline_block* blocks,
                                    uint32_t count, double seconds, double fade,
                                    const ocf_timeline_sweep* sweeps, uint32_t sweep_count);
// Optional C1 ending markers at the same 48 kHz timeline clock. The tail
// and fades are profile constants, not arbitrary client parameters.
typedef struct ocf_timeline_c1 {
  uint64_t start_frame;
  uint64_t last_word_frame;
} ocf_timeline_c1;
OCF_API int ocf_play_timeline_effects(ocf_engine* e, const ocf_timeline_block* blocks,
                                     uint32_t count, double seconds, double fade,
                                     const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                     const ocf_timeline_c1* waking);
// End-relative custom timelines pass a resolved, half-open overlay window.
// Keep the marker-based entry points for previous native callers.
typedef struct ocf_timeline_c1_window {
  uint64_t start_frame;
  uint64_t end_frame;
} ocf_timeline_c1_window;
OCF_API int ocf_play_timeline_effects_v2(ocf_engine* e, const ocf_timeline_block* blocks,
                                        uint32_t count, double seconds, double fade,
                                        const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                        const ocf_timeline_c1_window* waking);
// Ordered, non-overlapping overlay windows on the shared 48 kHz timeline.
OCF_API int ocf_play_timeline_effects_v3(ocf_engine* e, const ocf_timeline_block* blocks,
                                        uint32_t count, double seconds, double fade,
                                        const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                        const ocf_timeline_c1_window* windows, uint32_t window_count);
OCF_API int ocf_play_timeline_effects_v4(ocf_engine* e, const ocf_timeline_block* blocks,
                                        uint32_t count, double seconds, double fade,
                                        const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                        const ocf_timeline_c1_window* windows, uint32_t window_count,
    uint64_t bed_transition_frames);
OCF_API int ocf_play_timeline_effects_v5(ocf_engine* e, const ocf_timeline_block* blocks,
                                        uint32_t count, double seconds, double fade,
                                        const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                        const ocf_timeline_c1_window* windows, uint32_t window_count,
    uint64_t bed_transition_frames, uint32_t mix_flags);
OCF_API int ocf_play_timeline_effects_v6(ocf_engine* e, const ocf_timeline_block* blocks,
                                        uint32_t count, double seconds, double fade,
                                        const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                        const ocf_timeline_c1_window* windows, uint32_t window_count,
    uint64_t bed_transition_frames, uint32_t mix_flags, const char* ambience);
#if defined(OCF_GUIDED_VISUAL_AUDIO)
// Guided visual single-block mix: looping bed and ambience, one-shot narration.
// The three gains are independent and retained across timeline seeks.
OCF_API int ocf_play_guided_visual_mix_v1(ocf_engine*, const ocf_timeline_block*,
    const char* ambience, float ambience_gain);
OCF_API int ocf_guided_visual_mix_gain_v1(ocf_engine*, uint32_t lane, float gain);
#endif
// Natural-end fade, distinct from any early timer stop; nullable ambience.
OCF_API int ocf_play_timeline_effects_v7(ocf_engine* e, const ocf_timeline_block* blocks,
                                        uint32_t count, double seconds, double fade,
                                        const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                        const ocf_timeline_c1_window* windows, uint32_t window_count,
    uint64_t bed_transition_frames, uint32_t mix_flags, const char* ambience,
    uint64_t final_fade_frames);
// Full ordered boundary array (one entry per adjacent pair); zero fade means
// Auto, cue 0/1/2 means none/chime/gong. Null + count zero preserves the
// preceding global semantics. Position is resolved by the caller from stable
// placement IDs before crossing this versioned ABI.
typedef struct ocf_timeline_join {
  uint64_t bed_transition_frames;
  uint32_t cue;
} ocf_timeline_join;
OCF_API int ocf_play_timeline_effects_v8(ocf_engine* e, const ocf_timeline_block* blocks,
                                        uint32_t count, double seconds, double fade,
                                        const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                        const ocf_timeline_c1_window* windows, uint32_t window_count,
    uint64_t bed_transition_frames, uint32_t mix_flags, const char* ambience,
    uint64_t final_fade_frames, const ocf_timeline_join* joins, uint32_t join_count);
// Optional periodic reminder within a single bed-backed block. Block index
// identifies a resolved placement; period is playback frames (not wall time).
// kind 1=chime, 2=gong, 3=user short clip. Only kind 3 has a path.
typedef struct ocf_interval_cue {
  uint32_t block_index;
  uint64_t period_frames;
  uint32_t kind;
  float gain;
  const char* path;
} ocf_interval_cue;
OCF_API int ocf_play_quick_mix_v2(ocf_engine*, const ocf_mix_config*, int64_t epoch_ms,
    uint32_t reserve_primary, const ocf_interval_cue* interval);
OCF_API int ocf_play_timeline_effects_v9(ocf_engine* e, const ocf_timeline_block* blocks,
    uint32_t count, double seconds, double fade, const ocf_timeline_sweep* sweeps,
    uint32_t sweep_count, const ocf_timeline_c1_window* windows, uint32_t window_count,
    uint64_t bed_transition_frames, uint32_t mix_flags, const char* ambience,
    uint64_t final_fade_frames, const ocf_timeline_join* joins, uint32_t join_count,
    const ocf_interval_cue* intervals, uint32_t interval_count);
// Offline export uses a fresh staging path, canonical PNG cover and 48 kHz
// stereo timeline frames. Never overwrites the destination; removes partial
// output on error/cancel. Callback runs on the caller's thread, nonzero to
// continue. A (0,0) call precedes preparation; total becomes known at frame 0.
typedef int (*ocf_export_progress)(uint64_t frames, uint64_t total, void* context);
OCF_API int ocf_render_timeline_flac(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1* waking, const char* destination,
    const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context);
OCF_API int ocf_render_timeline_flac_v2(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* waking, const char* destination,
    const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context);
OCF_API int ocf_render_timeline_flac_v3(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context);
OCF_API int ocf_render_timeline_flac_v4(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context,
    uint64_t bed_transition_frames);
OCF_API int ocf_render_timeline_flac_v5(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context,
    uint64_t bed_transition_frames, uint32_t mix_flags);
OCF_API int ocf_render_timeline_flac_v6(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context,
    uint64_t bed_transition_frames, uint32_t mix_flags, const char* ambience);
OCF_API int ocf_render_timeline_flac_v7(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context,
    uint64_t bed_transition_frames, uint32_t mix_flags, const char* ambience,
    uint64_t final_fade_frames);
OCF_API int ocf_render_timeline_flac_v8(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context,
    uint64_t bed_transition_frames, uint32_t mix_flags, const char* ambience,
    uint64_t final_fade_frames, const ocf_timeline_join* joins, uint32_t join_count);
OCF_API int ocf_render_timeline_flac_v9(
    const ocf_timeline_block* blocks, uint32_t count,
    const ocf_timeline_sweep* sweeps, uint32_t sweep_count, uint64_t stop,
    uint64_t fade, const ocf_timeline_c1_window* windows, uint32_t window_count,
    const char* destination, const char* title, const uint8_t* png, uint32_t png_size,
    ocf_export_progress progress, void* context,
    uint64_t bed_transition_frames, uint32_t mix_flags, const char* ambience,
    uint64_t final_fade_frames, const ocf_timeline_join* joins, uint32_t join_count,
    const ocf_interval_cue* intervals, uint32_t interval_count);
#if defined(OCF_GUIDED_VISUAL_AUDIO)
// Export one ordinary guided visual mix with the selected fixed source and
// master gains. Same lane producer, consumption mixer and 48 kHz FLAC path
// as live playback; no interactive gain history or hidden normalization.
OCF_API int ocf_render_guided_visual_mix_flac_v1(
    const ocf_timeline_block* block, const char* ambience, float ambience_gain,
    float master_gain, const char* destination, const char* title,
    const uint8_t* png, uint32_t png_size, ocf_export_progress progress, void* context);
#endif
// The caller owns this token until the render worker exits. Cancellation may
// be requested from a separate thread, including an app's UI isolate.
typedef struct ocf_export_cancel ocf_export_cancel;
OCF_API ocf_export_cancel* ocf_export_cancel_new(void);
OCF_API void ocf_export_cancel_request(ocf_export_cancel*);
OCF_API int ocf_export_cancel_active(const ocf_export_cancel*);
OCF_API void ocf_export_cancel_free(ocf_export_cancel*);
// Publish a closed FLAC from a private staging directory on the same
// filesystem. Atomic no-replace; caller removes the staging directory.
OCF_API int ocf_publish_timeline_flac(const char* staged, const char* target);
// Once per uninterrupted coverage of the full timeline. A timeout is not EOF.
OCF_API int ocf_take_whole_timeline_receipt(ocf_engine* e);
OCF_API double ocf_timeline_elapsed(const ocf_engine* e);
// Seek on the assembled 48 kHz clock, clamped to the effective session end.
// Uses the same asynchronous seek state as single-track transport.
OCF_API double ocf_timeline_duration(const ocf_engine* e);
OCF_API int ocf_timeline_seek(ocf_engine* e, double seconds);
OCF_API void ocf_gain(ocf_engine* e, unsigned int lane, float gain);
OCF_API ocf_engine* ocf_engine_new(void);
OCF_API void ocf_engine_free(ocf_engine* e);
OCF_API int ocf_play_noise(ocf_engine* e, int noise, double seconds, double fade);
OCF_API int ocf_play_file(ocf_engine* e, const char* path, int repeat,
                          double seconds, double fade);
// Play a complete recording with only app volume and the optional timer.
OCF_API int ocf_play_recording(ocf_engine* e, const char* path, int repeat,
                               double seconds, double fade);
// Bind a nonzero caller-owned ID to one non-looping whole-file play.
// An earned receipt survives Stop and untagged playback; the UI consumes
// it before starting the next tagged recording. Zero means no receipt.
OCF_API int ocf_play_practice_file(ocf_engine* e, const char* path, uint64_t practice_id);
OCF_API uint64_t ocf_take_practice_receipt(ocf_engine* e);
// Preview an exact region in original-file coordinates. No trimming or fade.
OCF_API int ocf_play_file_excerpt(ocf_engine* e, const char* path, double from, double to);
OCF_API int ocf_clip_view(const char* path, double from, double to,
                          uint32_t columns, uint32_t bands, float* output);
// Copies [from, to) at its native sample rate to a new float PCM WAV.
// Destination must be a fresh, dedicated staging path. Caller removes it on
// failure and verifies the finalized file before adding it to the library.
OCF_API int ocf_extract_clip(const char* source, const char* destination,
                             double from, double to);
// Lossless, native-rate integer source window. 1 indicates float/unsupported precision.
OCF_API int ocf_extract_source_flac(const char* source,const char* destination,double from,double to);
// Whole integer PCM WAV recording -> FLAC, then independent decoded equality.
OCF_API int ocf_encode_recording_flac(const char* source,const char* destination);
// A compact timeline window must match actual 48 kHz source geometry.
OCF_API int ocf_extract_timeline_window(const char* source, const char* destination,
                                       uint64_t from, uint64_t to, uint64_t length);
// Bounded offline decode of a selected M4A (or supported Ogg) to fresh PCM WAV.
OCF_API int ocf_normalize_selected_audio(const char* source, const char* destination, int ogg);
// Cancellation token is an owned private path; its creation requests a bounded decode stop.
OCF_API int ocf_normalize_selected_audio_v2(const char* source, const char* destination, int ogg, const char* cancel_path);
OCF_API int64_t ocf_audio_storage_available(const char* path);
OCF_API double ocf_file_duration(const char* path);
OCF_API double ocf_inspect_file(const char* path);
OCF_API int ocf_pause(ocf_engine* e);
OCF_API int ocf_resume(ocf_engine* e);
#if defined(OCF_TEST_PACED_NULL_AUDIO)
// Test-only: return the open attempts and inject one resume failure
// (1: open, 2: start). This is absent from the production ABI.
OCF_API int ocf_test_resume_output(ocf_engine* e, int fail_next);
#endif
// Paired OS focus transitions, never an explicit user play/pause.
OCF_API int ocf_pause_for_audio_focus(ocf_engine* e);
OCF_API int ocf_resume_from_audio_focus(ocf_engine* e);
OCF_API int ocf_stop(ocf_engine* e);
#if defined(__ANDROID__) || defined(OCF_TEST_PACED_NULL_AUDIO)
OCF_API void ocf_temporary_duck(ocf_engine* e, int ducked);
#endif
OCF_API void ocf_master(ocf_engine* e, float gain);
OCF_API int ocf_state(const ocf_engine* e);
OCF_API double ocf_remaining(const ocf_engine* e);
// Decoded audio frames consumed by the device renderer, excluding underruns
// and pause; -1 for mixes, looping tracks, noise, or no active track.
OCF_API double ocf_track_elapsed(const ocf_engine* e);
// Known decoded duration after background probing; -1 if unavailable.
OCF_API double ocf_track_duration(const ocf_engine* e);
// Natural EOF of a non-looping single track. Survives device cleanup until
// an explicit stop or a new playback, unlike the live elapsed/duration.
OCF_API int ocf_track_completed(const ocf_engine* e);
// Take a single natural EOF receipt only if decoded frames covered the
// source from its beginning without a remaining gap. Explicit Stop or any
// new playback supersedes it. Polling elapsed never produces a receipt.
OCF_API int ocf_take_whole_track_receipt(ocf_engine* e);
enum { OCF_SEEK_IDLE, OCF_SEEK_PENDING, OCF_SEEK_FAILED };
// Prebuffer requested frame off the device thread; preserve pause and timer.
OCF_API int ocf_track_seek(ocf_engine* e, double seconds);
OCF_API int ocf_track_seek_state(const ocf_engine* e);
#ifdef __cplusplus
}
#endif

#ifdef __cplusplus
extern "C" {
#endif
typedef struct ocf_recorder ocf_recorder;
OCF_API int ocf_record_start(const char* path, ocf_recorder** out);
// Stops capture, drains buffered samples and finalizes the WAV. It consumes
// the handle whether or not the recording succeeds.
OCF_API int ocf_record_finish(ocf_recorder* recorder);
#ifdef __cplusplus
}
#endif
