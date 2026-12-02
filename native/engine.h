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
enum { OCF_IDLE, OCF_PLAYING, OCF_PAUSED, OCF_EXPIRED, OCF_FAILED };
// File lanes: ambience, recorded bed or complete recording, scheduled speech.
// gains[3] is generic noise. noise_color is -1 for none. File flags use the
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
// Copies [from, to) at its native sample rate to a new float PCM WAV.
// Destination must be a fresh, dedicated staging path. Caller removes it on
// failure and verifies the finalized file before adding it to the library.
OCF_API int ocf_extract_clip(const char* source, const char* destination,
                             double from, double to);
// A compact timeline window must match actual 48 kHz source geometry.
OCF_API int ocf_extract_timeline_window(const char* source, const char* destination,
                                       uint64_t from, uint64_t to, uint64_t length);
OCF_API double ocf_file_duration(const char* path);
OCF_API double ocf_inspect_file(const char* path);
OCF_API int ocf_pause(ocf_engine* e);
OCF_API int ocf_resume(ocf_engine* e);
OCF_API int ocf_stop(ocf_engine* e);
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
