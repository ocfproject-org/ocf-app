// SPDX-License-Identifier: Apache-2.0
#include "engine.h"
#if defined(OCF_LABS_VISUAL_AUDIO)
#include "labs_pcm_tap.hpp"
#endif
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
#include "labs_analysis_worker.hpp"
#endif
#include "mixer.hpp"

#define MA_NO_ENGINE
#define MA_NO_RESOURCE_MANAGER
#define MA_NO_NODE_GRAPH
// The normal engine must not silently play to a null device. A separate
// regression binary can explicitly use miniaudio's clock-paced test backend.
#if !defined(OCF_TEST_PACED_NULL_AUDIO)
#define MA_NO_NULL
#endif
#define MINIAUDIO_IMPLEMENTATION
#include "third_party/miniaudio.h"
#include "stream.hpp"
#include "timeline_render.hpp"

#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
#import <AVFoundation/AVFoundation.h>
#import <dispatch/dispatch.h>
#endif

#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstring>
#include <iterator>
#include <mutex>
#include <new>
#include <string>
#include <thread>

namespace {
constexpr auto rate = 48000u;
constexpr auto ramp = rate / 50;
static_assert(std::atomic<float>::is_always_lock_free);
static_assert(std::atomic<int>::is_always_lock_free);
static_assert(std::atomic<std::uint64_t>::is_always_lock_free);
static_assert(std::atomic<std::int64_t>::is_always_lock_free);
}

#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
namespace {
struct AppleAudioObserver {
  std::mutex lifetime;
  ocf_engine* engine = nullptr;
  id interruption = nil;
  id route = nil;
};
void observe_apple_audio(ocf_engine& e);
void stop_observing_apple_audio(ocf_engine& e) noexcept;
std::mutex apple_alert_preference_lock;
unsigned apple_alert_preference_leases = 0;
BOOL apple_previous_alert_preference = NO;
}
#endif

struct ocf_engine {
  // Dart and OS controls share this serial control domain; the callback never
  // acquires the mutex. Clock and mixer mutate off callback only after stop.
  std::mutex control;
  std::thread cleanup;
  std::thread track_worker;
  std::condition_variable track_work;
  std::shared_ptr<const std::string> track_path;
  std::uint64_t track_revision = 0;
  bool probe_track = false;
  std::uint64_t seek_frame = 0;
  std::atomic<std::uint64_t> track_length{0};
  std::atomic<int> seek_state{OCF_SEEK_IDLE};
  std::atomic<bool> done{false};
  std::atomic<bool> rerouted{false};
  std::atomic<int> state{OCF_IDLE};
  std::atomic<std::uint64_t> remaining{ocf::SessionClock::no_deadline};
  // Zero denotes the existing sample-clock timer. Set/cleared with device
  // stopped; readers and the paused cleanup worker also inspect this value.
  std::atomic<std::int64_t> wall_deadline_ms{0};
  std::uint64_t wall_fade_frames = 0;
  std::uint64_t wall_playback_limit = ocf::SessionClock::no_deadline;
  std::atomic<std::uint64_t> wall_playback_remaining{ocf::SessionClock::no_deadline};
  // -1 at the API boundary denotes playback with no single source timeline.
  std::atomic<std::uint64_t> track_frames{ocf::SessionClock::no_deadline};
  bool track_single_source = false;
  bool direct_recording = false;
  // EOF evidence survives cleanup, which can run before a UI poll.
  std::atomic<bool> track_completed{false};
  // Coverage is advanced by decoded frames consumed by the callback, not by
  // position jumps or silence inserted on underrun. Reset after device stop.
  std::uint64_t track_prefix = 0;
  std::atomic<bool> whole_track_receipt{false};
  std::uint64_t practice_id = 0;
  std::atomic<std::uint64_t> practice_receipt{0};
  std::atomic<float> master{.5f};
#if defined(__ANDROID__) || defined(OCF_TEST_PACED_NULL_AUDIO)
  std::atomic<bool> temporary_duck{false};
#endif
  float applied_master = -1.0f;
  ocf::Mixer mixer;
  std::unique_ptr<ocf::TimelineStream> timeline;
  std::uint64_t timeline_prefix = 0;
  std::atomic<bool> whole_timeline_receipt{false};
  std::atomic<std::uint64_t> timeline_length{0};
  std::atomic<std::uint64_t> timeline_frames{ocf::SessionClock::no_deadline};
  std::array<std::unique_ptr<ocf::PcmStream>, ocf::Mixer::file_lanes> files;
  std::unique_ptr<ocf::PcmStream> ambience;
  std::array<std::atomic<float>, 4> gains{};
  std::array<float, 4> applied_gains{};
  ocf::SpeechSchedule speech{};
  bool has_noise = false;
#if defined(OCF_LABS_VISUAL_AUDIO)
  ocf::LabsPcmTap labs_pcm;
#endif
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
  ocf::LabsAnalysisWorker labs_analysis;
#endif
  ma_device device{};
  bool initialized = false;
  bool started = false;
  // Set while output is stopped, before start. The callback publishes a
  // terminal drain deadline before publishing the logical terminal state.
  // Only the automatic cleanup worker honors it; explicit Stop/free/new
  // playback continue to close the output immediately.
  std::int64_t output_drain_ms = 0;
  std::atomic<std::int64_t> drain_until_ms{0};
  // A backend may start requesting frames before ma_device_start returns.
  std::atomic<bool> resume_starting{false};
#if defined(OCF_TEST_PACED_NULL_AUDIO)
  int test_resume_failure = 0;
  int test_device_opens = 0;
#endif
  // Guarded by control: only a pause owned by transient audio focus may auto-resume.
  bool focus_interrupted = false;
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
  std::shared_ptr<AppleAudioObserver> apple_audio_observer;
  bool apple_alert_preference_lease = false;
#endif
};

namespace {
int pause_locked(ocf_engine& e, bool transient_focus);

#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
void invalidate_analysis(ocf_engine& e) noexcept {
  if (e.labs_analysis.feed.active()) e.labs_analysis.feed.invalidate();
}
#endif

void on_device_notification(const ma_device_notification* n) noexcept {
  if (n->type == ma_device_notification_type_rerouted) {
    auto& e = *static_cast<ocf_engine*>(n->pDevice->pUserData);
    if (e.state.load(std::memory_order_relaxed) == OCF_PLAYING) {
      e.rerouted.store(true, std::memory_order_release);
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
      invalidate_analysis(e);
#endif
    }
  }
}

std::int64_t wall_now_ms() noexcept {
  using namespace std::chrono;
  return duration_cast<milliseconds>(system_clock::now().time_since_epoch()).count();
}

std::int64_t steady_now_ms() noexcept {
  using namespace std::chrono;
  return duration_cast<milliseconds>(steady_clock::now().time_since_epoch()).count();
}

// The device has accepted the final callback buffer, not necessarily played
// it. Keep submitting silence for its negotiated buffer duration plus two
// periods of slack. A 100 ms floor also covers backend queue metadata that
// omits server buffering; limit silent retention to two seconds.
std::int64_t drain_budget_ms(const ma_device& device) noexcept {
  const auto& playback = device.playback;
  if (!playback.internalSampleRate || !playback.internalPeriodSizeInFrames) return 100;
  const auto milliseconds = std::ceil(
      1000.0 * playback.internalPeriodSizeInFrames *
      (static_cast<double>(playback.internalPeriods) + 2.0) / playback.internalSampleRate);
  return static_cast<std::int64_t>(std::clamp(milliseconds, 100.0, 2000.0));
}

void finish_output(ocf_engine& e, int terminal, bool drain) noexcept {
  if (drain && e.output_drain_ms > 0)
    e.drain_until_ms.store(steady_now_ms() + e.output_drain_ms, std::memory_order_relaxed);
  e.state.store(terminal, std::memory_order_release);
}

void output(ma_device* d, void* dest, const void*, ma_uint32 count) noexcept {
  auto& e = *static_cast<ocf_engine*>(d->pUserData);
  if (e.resume_starting.load(std::memory_order_acquire) ||
      e.state.load(std::memory_order_acquire) != OCF_PLAYING) {
    std::memset(dest, 0, sizeof(float) * 2 * count);
    return;
  }
  const auto deadline = e.wall_deadline_ms.load(std::memory_order_relaxed);
  if (deadline) {
    e.mixer.transport().sync_wall_budget(
        ocf::wall_budget_frames(deadline, wall_now_ms(), rate), e.wall_fade_frames,
        e.wall_playback_limit);
    if (e.mixer.transport().state() == ocf::SessionClock::State::expired) {
      std::memset(dest, 0, sizeof(float) * 2 * count);
      e.remaining.store(0, std::memory_order_relaxed);
      e.state.store(OCF_EXPIRED, std::memory_order_release);
      return;
    }
  }
  if (e.rerouted.load(std::memory_order_acquire)) {
    std::memset(dest, 0, sizeof(float) * 2 * count);
    return;
  }
  auto gain = e.master.load(std::memory_order_relaxed);
#if defined(__ANDROID__) || defined(OCF_TEST_PACED_NULL_AUDIO)
  if (e.temporary_duck.load(std::memory_order_relaxed)) gain *= .32f;
#endif
  if (gain != e.applied_master) {
    e.mixer.master(gain, ramp);
    e.applied_master = gain;
  }
  for (std::size_t lane = 0; lane < e.gains.size(); ++lane) {
    const auto next = e.gains[lane].load(std::memory_order_relaxed);
    if (next != e.applied_gains[lane]) {
      e.mixer.gain(lane, next, ramp);
      e.applied_gains[lane] = next;
    }
  }
  std::array<ocf::Stereo, 128> frames;
  std::array<std::array<ocf::Stereo, 128>, ocf::Mixer::file_lanes> input;
  std::array<ocf::Stereo, 128> ambience_input;
  static_assert(sizeof(ocf::Stereo) == 2 * sizeof(float));
  auto* ptr = static_cast<float*>(dest);
  std::uint64_t consumed = 0;
  for (ma_uint32 i = 0; i < count;) {
    const auto n = std::min<ma_uint32>(count - i, frames.size());
    auto& clock = e.mixer.transport();
    std::array<const ocf::Stereo*, ocf::Mixer::file_lanes> lanes{};
    const ocf::Stereo* ambience_lane = nullptr;
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
    // Only inspect an unmixed, decoded single-source block. The clock is the
    // engine's fixed-rate output stream, not an external DAC or file offset.
    const auto analysis_token = e.labs_analysis.feed.publication_token();
    const auto analysis_enabled = (analysis_token & 1u) != 0;
    const auto analysis_first = analysis_enabled ? clock.frame() : 0;
    bool analysis_complete = false;
#endif
    if (e.timeline) {
      const auto playable = clock.state() == ocf::SessionClock::State::playing
          ? static_cast<ma_uint32>(std::min<std::uint64_t>(n, clock.remaining())) : 0;
      auto& buffer = input[0];
      consumed += e.timeline->read(buffer.data(), playable);
      e.mixer.render_mix(frames.data(), n, buffer.data());
      std::memcpy(ptr + 2 * i, frames.data(), n * sizeof(ocf::Stereo));
#if defined(OCF_LABS_VISUAL_AUDIO) && defined(OCF_GUIDED_VISUAL_AUDIO)
      if (e.timeline->is_visual_mix()) e.labs_pcm.publish(frames.data(), n);
#endif
      i += n;
      continue;
    }
    if (clock.state() == ocf::SessionClock::State::playing) {
      const auto playable = static_cast<ma_uint32>(std::min<std::uint64_t>(n, clock.remaining()));
      if (e.ambience) {
        e.ambience->read(ambience_input.data(), playable);
        ambience_lane = ambience_input.data();
      }
      for (std::size_t lane = 0; lane < e.files.size(); ++lane) {
        auto& source = e.files[lane];
        if (!source) continue;
        auto& buffer = input[lane];
        lanes[lane] = buffer.data();
        if (lane != 2) {
          const auto available = source->read(buffer.data(), playable);
          if (lane == 0 && e.track_single_source) consumed += available;
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
          if (lane == 0 && analysis_enabled)
            analysis_complete = available == n && playable == n;
#endif
          continue;
        }
        const auto first_frame = clock.frame();
        for (ma_uint32 j = 0; j < playable;) {
          const auto at = e.speech.cursor(first_frame + j);
          if (at == ocf::SpeechSchedule::silent) {
            buffer[j++] = {};
          } else {
            const auto run = static_cast<ma_uint32>(
                std::min<std::uint64_t>(playable - j, e.speech.length - at));
            source->read(buffer.data() + j, run);
            j += run;
          }
        }
      }
    }
    if (e.direct_recording)
      e.mixer.render_recording(frames.data(), n, lanes[0]);
    else
      e.mixer.render(frames.data(), n, lanes, ambience_lane);
    std::memcpy(ptr + 2 * i, frames.data(), n * sizeof(ocf::Stereo));
#if defined(OCF_LABS_VISUAL_AUDIO)
    e.labs_pcm.publish(frames.data(), n);
#endif
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
    if (analysis_enabled) {
      if (analysis_complete && !e.files[1] && !e.files[2] && !e.has_noise &&
          !e.rerouted.load(std::memory_order_acquire) &&
          e.seek_state.load(std::memory_order_acquire) != OCF_SEEK_PENDING) {
        // Producer copies the already-rendered block after the audible write.
        // Feed subscription generation is the lifecycle epoch in this lane.
        e.labs_analysis.feed.publish_current(
            frames.data(), n, rate, analysis_first, 0, analysis_token);
      } else {
        invalidate_analysis(e);
      }
    }
#endif
    i += n;
  }
  if (consumed) {
    auto& elapsed = e.timeline ? e.timeline_frames : e.track_frames;
    const auto first = elapsed.fetch_add(consumed, std::memory_order_relaxed);
    auto& prefix = e.timeline ? e.timeline_prefix : e.track_prefix;
    if (first <= prefix) prefix = std::max(prefix, first + consumed);
  }
  auto& clock = e.mixer.transport();
  e.remaining.store(clock.remaining(), std::memory_order_relaxed);
  if (deadline && e.wall_playback_limit != ocf::SessionClock::no_deadline) {
    e.wall_playback_remaining.store(e.wall_playback_limit - clock.frame(),
                                    std::memory_order_relaxed);
  }
  if (clock.state() == ocf::SessionClock::State::expired) {
    // A relative timer is sample-clock exact. Do not discard the final
    // queued fade; logical expiry is immediate and the next callback is zero.
    // Absolute wall deadlines keep their existing hard cutoff behavior.
    finish_output(e, OCF_EXPIRED, deadline == 0);
  } else if (e.timeline) {
    const auto failed = e.timeline->error() != MA_SUCCESS;
    if (failed || e.timeline->drained()) {
      const auto length = e.timeline_length.load(std::memory_order_relaxed);
      if (!failed && length > 0 && e.timeline_prefix == length &&
          e.timeline_frames.load(std::memory_order_relaxed) == length)
        e.whole_timeline_receipt.store(true, std::memory_order_release);
      clock.stop();
      e.remaining.store(ocf::SessionClock::no_deadline, std::memory_order_relaxed);
      finish_output(e, failed ? OCF_FAILED : OCF_IDLE, !failed && deadline == 0);
    }
  } else if ((e.ambience && e.ambience->failure() != MA_SUCCESS) ||
      std::any_of(e.files.begin(), e.files.end(), [](const auto& file) {
      return file && file->failure() != MA_SUCCESS;
    })) {
    clock.stop();
    e.remaining.store(ocf::SessionClock::no_deadline, std::memory_order_relaxed);
    e.state.store(OCF_FAILED, std::memory_order_release);
  } else if (!e.has_noise && clock.state() == ocf::SessionClock::State::playing) {
    const bool backgrounds_done = (!e.files[0] || e.files[0]->drained()) &&
                                  (!e.files[1] || e.files[1]->drained());
    const bool speech_done = !e.files[2] || (!e.speech.repeat &&
        clock.frame() >= e.speech.offset + e.speech.length);
    if (backgrounds_done && speech_done) {
      if (e.track_single_source && e.track_frames.load(std::memory_order_relaxed) > 0) {
        if (e.track_prefix == e.track_frames.load(std::memory_order_relaxed)) {
          e.whole_track_receipt.store(true, std::memory_order_release);
          if (e.practice_id)
            e.practice_receipt.store(e.practice_id, std::memory_order_release);
        }
        e.track_completed.store(true, std::memory_order_release);
      }
      clock.stop();
      e.remaining.store(ocf::SessionClock::no_deadline, std::memory_order_relaxed);
      finish_output(e, OCF_IDLE, deadline == 0);
    }
  }
}

#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
void request_apple_alert_preference(ocf_engine& e) {
  if (e.apple_alert_preference_lease) return;
  std::lock_guard<std::mutex> lock(apple_alert_preference_lock);
  if (apple_alert_preference_leases == 0) {
    auto* session = [AVAudioSession sharedInstance];
    apple_previous_alert_preference = session.prefersNoInterruptionsFromSystemAlerts;
    if (![session setPrefersNoInterruptionsFromSystemAlerts:YES error:nullptr]) return;
  }
  ++apple_alert_preference_leases;
  e.apple_alert_preference_lease = true;
}

void release_apple_alert_preference(ocf_engine& e) {
  if (!e.apple_alert_preference_lease) return;
  std::lock_guard<std::mutex> lock(apple_alert_preference_lock);
  e.apple_alert_preference_lease = false;
  if (--apple_alert_preference_leases == 0) {
    [[AVAudioSession sharedInstance]
        setPrefersNoInterruptionsFromSystemAlerts:apple_previous_alert_preference error:nullptr];
  }
}
#endif

// Release only the output handle, not the mixer, decoders, playhead, or timer.
void release_output(ocf_engine& e) noexcept {
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
  invalidate_analysis(e);
#endif
  if (e.initialized) ma_device_uninit(&e.device);
  e.initialized = false;
  e.started = false;
  e.output_drain_ms = 0;
  e.drain_until_ms.store(0, std::memory_order_relaxed);
}

void close_device(ocf_engine& e) noexcept {
  release_output(e);
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
  release_apple_alert_preference(e);
#endif
  e.wall_deadline_ms.store(0, std::memory_order_relaxed);
  e.wall_fade_frames = 0;
  e.wall_playback_limit = ocf::SessionClock::no_deadline;
  e.wall_playback_remaining.store(ocf::SessionClock::no_deadline, std::memory_order_relaxed);
  e.focus_interrupted = false;
  e.rerouted.store(false, std::memory_order_release);
  for (auto& file : e.files) file.reset();
  e.ambience.reset();
  e.mixer.interval({});
  if (e.track_path || e.timeline) ++e.track_revision;
  e.timeline.reset();
  e.timeline_prefix = 0;
  e.timeline_length.store(0, std::memory_order_relaxed);
  e.timeline_frames.store(ocf::SessionClock::no_deadline, std::memory_order_relaxed);
  e.track_frames.store(ocf::SessionClock::no_deadline, std::memory_order_relaxed);
  e.track_single_source = false;
  e.direct_recording = false;
  e.track_prefix = 0;
  e.practice_id = 0;
  e.track_path.reset();
  e.probe_track = false;
  e.track_length.store(0, std::memory_order_relaxed);
  e.seek_state.store(OCF_SEEK_IDLE, std::memory_order_release);
}

int open_device(ocf_engine& e) noexcept {
  if (e.initialized) return 0;
#if defined(OCF_TEST_PACED_NULL_AUDIO)
  ++e.test_device_opens;
#endif
  auto cfg = ma_device_config_init(ma_device_type_playback);
  cfg.playback.format = ma_format_f32;
  cfg.playback.channels = 2;
  cfg.sampleRate = rate;
  cfg.dataCallback = output;
  cfg.notificationCallback = on_device_notification;
  cfg.pUserData = &e;
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
  // Ask before miniaudio activates its playback session. The OS can still
  // interrupt for an accepted call or full-screen incoming-call presentation.
  request_apple_alert_preference(e);
#endif
#if defined(OCF_TEST_PACED_NULL_AUDIO)
  const ma_backend backend = ma_backend_null;
  const auto result = ma_device_init_ex(&backend, 1, nullptr, &cfg, &e.device);
#else
  const auto result = ma_device_init(nullptr, &cfg, &e.device);
#endif
  e.initialized = result == MA_SUCCESS;
  if (e.initialized) e.output_drain_ms = drain_budget_ms(e.device);
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
  if (!e.initialized) release_apple_alert_preference(e);
#endif
  return result;
}

bool valid_timer(double seconds, double fade) noexcept {
  return std::isfinite(seconds) && std::isfinite(fade) && seconds >= 0 &&
         seconds <= 86400 && fade >= 0 && fade <= seconds &&
         (seconds == 0 || seconds >= 1.0 / rate);
}

void reset_clock(ocf_engine& e, double seconds, double fade) noexcept {
  e.mixer = ocf::Mixer{};
  e.applied_master = -1.0f;
  e.applied_gains.fill(-1.0f);
  const auto deadline = seconds > 0 ? static_cast<std::uint64_t>(std::llround(seconds * rate))
                                    : ocf::SessionClock::no_deadline;
  e.mixer.transport().start(deadline, static_cast<std::uint64_t>(std::llround(fade * rate)));
  e.remaining.store(deadline, std::memory_order_relaxed);
}

// Only called in the control domain after the callback is stopped.
bool expire_wall_timer(ocf_engine& e) noexcept {
  const auto deadline = e.wall_deadline_ms.load(std::memory_order_relaxed);
  if (!deadline || wall_now_ms() < deadline) return false;
  e.mixer.transport().sync_wall_budget(0, e.wall_fade_frames);
  e.remaining.store(0, std::memory_order_relaxed);
  e.state.store(OCF_EXPIRED, std::memory_order_release);
  close_device(e);
  return true;
}

int start_device(ocf_engine& e) noexcept {
  e.state.store(OCF_PLAYING, std::memory_order_release);
  auto code = ma_device_start(&e.device);
  e.started = code == MA_SUCCESS;
  if (!e.started) {
    close_device(e);
    e.mixer.transport().stop();
    e.state.store(OCF_IDLE, std::memory_order_release);
  }
  return code;
}

// Probe and prebuffer outside the control lock and never on the device or UI
// thread. A new session, stop, or natural completion invalidates old work.
void prepare_track(ocf_engine& e) {
  std::unique_lock<std::mutex> lock(e.control);
  while (true) {
    e.track_work.wait(lock, [&] {
      return e.done.load(std::memory_order_acquire) ||
          (e.track_path && e.probe_track) ||
          ((e.track_path || e.timeline) &&
            e.seek_state.load(std::memory_order_relaxed) == OCF_SEEK_PENDING);
    });
    if (e.done.load(std::memory_order_acquire)) return;
    const auto revision = e.track_revision;
    const auto path = e.track_path;
    const auto timeline = e.timeline ? e.timeline->plan() : nullptr;
    const bool probe = e.probe_track;
    e.probe_track = false;
    const auto frame = e.seek_frame;
    lock.unlock();
    double duration = -1;
    std::unique_ptr<ocf::PcmStream> staged;
    std::unique_ptr<ocf::TimelineStream> staged_timeline;
    if (probe) {
      try { duration = ocf_file_duration(path->c_str()); } catch (...) {}
    } else if (timeline) {
      try {
        ma_result code;
        staged_timeline = ocf::TimelineStream::reopen(timeline, frame, code);
      } catch (...) {}
    } else {
      try {
        ma_result code;
        staged = ocf::PcmStream::open(path->c_str(), false, rate, code, 0, frame);
      } catch (...) {}
    }
    lock.lock();
    if (e.done.load(std::memory_order_acquire)) return;
    if (revision != e.track_revision) continue;
    const auto state = e.state.load(std::memory_order_acquire);
    if (state != OCF_PLAYING && state != OCF_PAUSED) {
      e.seek_state.store(OCF_SEEK_IDLE, std::memory_order_release);
      continue;
    }
    if (probe) {
      if (std::isfinite(duration) && duration > 0 && duration <= 86400)
        e.track_length.store(std::llround(duration * rate), std::memory_order_relaxed);
      continue;
    }
    if ((!staged && !staged_timeline) ||
        (e.started && ma_device_stop(&e.device) != MA_SUCCESS)) {
      e.seek_state.store(OCF_SEEK_FAILED, std::memory_order_release);
      continue;
    }
    e.started = false;
    // Completion or an error could have occurred in the last device block.
    const auto stopped_state = e.state.load(std::memory_order_acquire);
    if (stopped_state != OCF_PLAYING && stopped_state != OCF_PAUSED) {
      e.seek_state.store(OCF_SEEK_IDLE, std::memory_order_release);
      continue;
    }
    if (staged_timeline) {
      e.timeline.swap(staged_timeline);
      e.timeline_frames.store(frame, std::memory_order_relaxed);
      auto& clock = e.mixer.transport();
      clock.reposition(frame);
      e.remaining.store(clock.remaining(), std::memory_order_relaxed);
    } else {
      e.files[0].swap(staged);
      e.track_frames.store(frame, std::memory_order_relaxed);
    }
    e.mixer.master(0, 0);
    e.applied_master = -1.f;
    if (stopped_state == OCF_PLAYING && start_device(e) != MA_SUCCESS) {
      e.state.store(OCF_FAILED, std::memory_order_release);
    }
    e.seek_state.store(OCF_SEEK_IDLE, std::memory_order_release);
    // Retiring a stream can join its producer; don't hold the control lock.
    lock.unlock();
    staged.reset();
    staged_timeline.reset();
    lock.lock();
  }
}
}

ocf_engine* ocf_engine_new() {
  auto* e = new (std::nothrow) ocf_engine;
  if (!e) return nullptr;
  try {
    e->track_worker = std::thread([e] { prepare_track(*e); });
    e->cleanup = std::thread([e] {
      while (!e->done.load(std::memory_order_acquire)) {
        if (e->rerouted.load(std::memory_order_acquire)) {
          std::lock_guard<std::mutex> lock(e->control);
          // An explicit Resume may already have opened a new output.
          if (e->rerouted.load(std::memory_order_relaxed)) {
            pause_locked(*e, false);
            e->rerouted.store(false, std::memory_order_release);
          }
        }
        const auto state = e->state.load(std::memory_order_acquire);
        const auto deadline = e->wall_deadline_ms.load(std::memory_order_relaxed);
        if (state == OCF_PAUSED && deadline && wall_now_ms() >= deadline) {
          std::lock_guard<std::mutex> lock(e->control);
          if (e->state.load(std::memory_order_acquire) == OCF_PAUSED)
            expire_wall_timer(*e);
        }
        if (state == OCF_EXPIRED || state == OCF_FAILED || state == OCF_IDLE) {
          std::lock_guard<std::mutex> lock(e->control);
          const auto now = e->state.load(std::memory_order_acquire);
          if (now == OCF_FAILED ||
              ((now == OCF_EXPIRED || now == OCF_IDLE) &&
               steady_now_ms() >= e->drain_until_ms.load(std::memory_order_relaxed)))
            close_device(*e);
        }
        std::this_thread::sleep_for(std::chrono::milliseconds(25));
      }
    });
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
    observe_apple_audio(*e);
#endif
  } catch (...) {
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
    stop_observing_apple_audio(*e);
#endif
    { std::lock_guard<std::mutex> lock(e->control);
      e->done.store(true, std::memory_order_release); }
    e->track_work.notify_one();
    if (e->track_worker.joinable()) e->track_worker.join();
    if (e->cleanup.joinable()) e->cleanup.join();
    delete e;
    return nullptr;
  }
  return e;
}

void ocf_engine_free(ocf_engine* e) {
  if (!e) return;
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
  stop_observing_apple_audio(*e);
#endif
  { std::lock_guard<std::mutex> lock(e->control);
    e->done.store(true, std::memory_order_release); }
  e->track_work.notify_one();
  e->track_worker.join();
  e->cleanup.join();
  close_device(*e);
  delete e;
}

int32_t ocf_farfield_available([[maybe_unused]] const char* id) {
#if defined(OCF_FARFIELD)
  return id && *id && ocf::farfield_plan(id).data != nullptr;
#else
  return 0;
#endif
}

const char* ocf_farfield_preset_id([[maybe_unused]] uint32_t index) {
#if defined(OCF_FARFIELD)
  if (index < std::size(ocf::farfield_ids)) return ocf::farfield_ids[index];
#endif
  return nullptr;
}

const char* ocf_farfield_preset_title([[maybe_unused]] uint32_t index) {
#if defined(OCF_FARFIELD)
  static_assert(std::size(ocf::farfield_titles) == std::size(ocf::farfield_ids));
  if (index < std::size(ocf::farfield_titles)) return ocf::farfield_titles[index].data();
#endif
  return nullptr;
}

static int play_mix(ocf_engine* e, const ocf_mix_config* mix, bool track_single,
                    std::uint64_t start_frame = 0, std::uint64_t practice_id = 0,
                    bool direct_recording = false, std::int64_t wall_deadline_ms = 0,
                    const char* ambience = nullptr, bool reserve_quick_primary = false,
                    ocf::PeriodicInterval interval = {}) {
  if (!e || !mix || mix->noise_color < -1 || mix->noise_color > 3 ||
      mix->loop_mask > 7 ||
      (ambience && (!*ambience || mix->noise_color >= 0 || track_single || direct_recording)) ||
      !valid_timer(wall_deadline_ms && mix->stop_after == 0 ? 86400 : mix->stop_after,
                   mix->fade) ||
      !std::isfinite(mix->ambience_crossfade) || mix->ambience_crossfade < 0 ||
      mix->ambience_crossfade > .25) return MA_INVALID_ARGS;
  if (wall_deadline_ms) {
    const auto now = wall_now_ms();
    if (wall_deadline_ms <= now ||
        static_cast<std::uint64_t>(wall_deadline_ms) - static_cast<std::uint64_t>(now) >
            ocf::max_wall_budget_ms)
      return MA_INVALID_ARGS;
  }
  for (const auto level : mix->gains) {
    if (!std::isfinite(level) || level < 0 || level > 1) return MA_INVALID_ARGS;
  }
  ocf::SpeechSchedule speech{};
  if (mix->files[2]) {
    auto valid_seconds = [](double x) { return std::isfinite(x) && x >= 0 && x <= 86400; };
    if (!valid_seconds(mix->speech_offset) || !valid_seconds(mix->speech_length) ||
        !valid_seconds(mix->speech_gap) || mix->speech_length == 0) return MA_INVALID_ARGS;
    speech = {static_cast<std::uint64_t>(std::llround(mix->speech_offset * rate)),
              static_cast<std::uint64_t>(std::llround(mix->speech_length * rate)),
              static_cast<std::uint64_t>(std::llround(mix->speech_gap * rate)),
              (mix->loop_mask & 4) != 0};
    if (!speech.valid()) return MA_INVALID_ARGS;
  }
  decltype(e->files) staged;
  std::unique_ptr<ocf::PcmStream> staged_ambience;
  std::shared_ptr<const std::string> track_path;
  bool any = mix->noise_color >= 0;
  try {
    const auto hold = mix->stop_after > 0
        ? start_frame + static_cast<std::uint64_t>(std::llround(mix->stop_after * rate))
        : wall_deadline_ms ? 0 : ocf::PcmDecoder::single_pass;
    if (track_single) {
      // Retain a configured finite hold for duration probes and paused seeks.
      std::string path(mix->files[0]);
      if (ocf::PcmDecoder::is_preset(path) && mix->stop_after > 0 &&
          path.find('?') == std::string::npos)
        path += "?frames=" + std::to_string(hold);
      track_path = std::make_shared<const std::string>(std::move(path));
    }
    if (ambience) {
      ma_result status{};
      staged_ambience = ocf::PcmStream::open(ambience, true, rate, status);
      if (!staged_ambience) return status;
      any = true;
    }
    for (std::size_t lane = 0; lane < staged.size(); ++lane) {
      if (mix->files[lane]) {
        ma_result status;
        const bool repeat = (mix->loop_mask & (1u << lane)) != 0;
        const auto crossfade = lane == 0 ? static_cast<std::uint32_t>(
            std::llround(rate * mix->ambience_crossfade)) : 0;
        // Repeated scheduled clips still need a release at each speech gap.
        // A repeating background has no such boundary and never restarts.
        const auto lane_hold = lane == 2 ? speech.length : repeat ? 0 : hold;
        staged[lane] = ocf::PcmStream::open(mix->files[lane], repeat, rate, status,
            crossfade, lane == 0 ? start_frame : 0, lane_hold);
        if (!staged[lane]) return status;
        any = true;
      }
    }
  } catch (...) {
    return MA_OUT_OF_MEMORY;
  }
  if (!any) return MA_INVALID_ARGS;
  std::lock_guard<std::mutex> lock(e->control);
  if (wall_deadline_ms && wall_deadline_ms <= wall_now_ms()) return MA_INVALID_ARGS;
  if (practice_id) {
    const auto state = e->state.load(std::memory_order_acquire);
    if (state == OCF_PLAYING || state == OCF_PAUSED ||
        e->practice_receipt.load(std::memory_order_acquire))
      return MA_BUSY;
  }
  close_device(*e);
  e->track_completed.store(false, std::memory_order_release);
  e->whole_track_receipt.store(false, std::memory_order_release);
  e->state.store(OCF_IDLE, std::memory_order_release);
  const auto code = open_device(*e);
  if (code) return code;
  reset_clock(*e, mix->stop_after, mix->fade);
  e->mixer.reserve_quick_primary(reserve_quick_primary);
  e->mixer.interval(std::move(interval));
  if (wall_deadline_ms) {
    e->wall_fade_frames = static_cast<std::uint64_t>(std::llround(mix->fade * rate));
    e->wall_playback_limit = e->mixer.transport().remaining();
    e->wall_playback_remaining.store(e->wall_playback_limit, std::memory_order_relaxed);
    e->wall_deadline_ms.store(wall_deadline_ms, std::memory_order_relaxed);
    if (expire_wall_timer(*e)) return MA_INVALID_ARGS;
  }
  e->files = std::move(staged);
  e->ambience = std::move(staged_ambience);
  e->track_single_source = track_single;
  e->direct_recording = direct_recording;
  e->practice_id = practice_id;
  if (track_single) {
    e->track_frames.store(start_frame, std::memory_order_relaxed);
    e->track_path = std::move(track_path);
    e->probe_track = true;
    e->track_work.notify_one();
  }
  e->speech = speech;
  e->has_noise = mix->noise_color >= 0 || e->ambience != nullptr;
  e->mixer.noise(mix->noise_color >= 0, static_cast<ocf::NoiseKind>(std::max(0, mix->noise_color)));
  for (std::size_t i = 0; i < e->gains.size(); ++i) {
    e->gains[i].store(mix->gains[i], std::memory_order_relaxed);
  }
  return start_device(*e);
}

int ocf_play_mix(ocf_engine* e, const ocf_mix_config* mix) {
  return play_mix(e, mix, false);
}

// Mixed Quick Play keeps its original full-level primary reserve even
// while the user lowers lane 0. No changes to unrelated native entry points.
int ocf_play_quick_mix(ocf_engine* e, const ocf_mix_config* mix, int64_t epoch_ms) {
  if (!mix || !mix->files[0] || mix->files[2] || epoch_ms < 0 ||
      (mix->files[1] != nullptr) == (mix->noise_color >= 0)) return MA_INVALID_ARGS;
  return play_mix(e, mix, false, 0, 0, false, epoch_ms, nullptr, true);
}

int ocf_play_quick_mix_v2(ocf_engine* e,const ocf_mix_config* mix,int64_t epoch_ms,
                          uint32_t reserve_primary,const ocf_interval_cue* input) {
  if(!mix || !mix->files[0] || mix->files[2] || epoch_ms<0 || reserve_primary>1 ||
      mix->files[1] && mix->noise_color>=0 || !input || input->block_index ||
      input->period_frames<ocf::TimelineStream::min_period ||
      input->period_frames>ocf::TimelineStream::max_period ||
      input->kind<1 || input->kind>3 || !std::isfinite(input->gain) ||
      input->gain<0 || input->gain>1 || (input->kind==3)!=(input->path!=nullptr) ||
      (input->path && !*input->path)) return MA_INVALID_ARGS;
  try {
    ocf::PeriodicInterval cue;
    cue.period=input->period_frames;cue.kind=input->kind;cue.gain=input->gain;
    if(cue.kind==3) {
      ocf::PcmDecoder decoder;
      const auto cfg=ma_decoder_config_init(ma_format_f32,2,rate);
      auto status=decoder.open(input->path,cfg);
      if(status!=MA_SUCCESS)return status;
      ma_uint64 span=0,got=0;
      if(decoder.length(&span)!=MA_SUCCESS || !span ||
          span>ocf::TimelineStream::max_interval_span) return MA_INVALID_FILE;
      auto samples=std::make_shared<std::vector<ocf::Stereo>>(span);
      status=decoder.read(samples->data(),span,&got);
      if((status!=MA_SUCCESS && status!=MA_AT_END)||got!=span)return MA_INVALID_FILE;
      float peak=1.f;
      for(const auto& p:*samples){
        if(!std::isfinite(p.left)||!std::isfinite(p.right))return MA_INVALID_FILE;
        peak=std::max({peak,std::abs(p.left),std::abs(p.right)});
      }
      if(peak>1.f)for(auto& p:*samples){p.left/=peak;p.right/=peak;}
      cue.span=span;cue.samples=samples;
    } else cue.span=cue.kind==2?7ull*rate/10:38ull*rate/100;
    return play_mix(e,mix,false,0,0,false,epoch_ms,nullptr,reserve_primary!=0,std::move(cue));
  } catch (...) {return MA_OUT_OF_MEMORY;}
}

int ocf_play_mix_ambience(ocf_engine* e, const ocf_mix_config* mix, const char* ambience) {
  if (!ambience || !*ambience) return MA_INVALID_ARGS;
  return play_mix(e, mix, false, 0, 0, false, 0, ambience);
}

int ocf_play_mix_until(ocf_engine* e, const ocf_mix_config* mix, int64_t epoch_ms) {
  if (epoch_ms <= 0) return MA_INVALID_ARGS;
  return play_mix(e, mix, false, 0, 0, false, epoch_ms);
}

int ocf_play_timeline_v2(ocf_engine* e, const ocf_timeline_block* blocks,
                      uint32_t count, double seconds, double fade) {
  return ocf_play_timeline_sweeps(e, blocks, count, seconds, fade, nullptr, 0);
}

int ocf_play_timeline_sweeps(ocf_engine* e, const ocf_timeline_block* blocks,
                      uint32_t count, double seconds, double fade,
                      const ocf_timeline_sweep* sweeps, uint32_t sweep_count) {
  return ocf_play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count, nullptr);
}

static int play_timeline_effects(ocf_engine* e, const ocf_timeline_block* blocks,
                       uint32_t count, double seconds, double fade,
                       const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                       const ocf_timeline_c1* waking,
                       const ocf_timeline_c1_window* window, uint32_t window_count = 1,
                       std::optional<std::uint64_t> bed_transition_frames = std::nullopt,
                       ocf::TimelineStream::OptionalMix mix = {std::nullopt, ocf::TimelineStream::TransitionCue::none, {}},
                       std::uint64_t final_fade = 0, const ocf_timeline_join* joins = nullptr,
                       uint32_t join_count = 0) {
  if (!e || !valid_timer(seconds, fade)) return MA_INVALID_ARGS;
  ma_result status = MA_ERROR;
  if(seconds>0 && fade>0)
    mix.interval_end=static_cast<std::uint64_t>(std::llround(seconds*rate))-
      static_cast<std::uint64_t>(std::llround(fade*rate));
  std::unique_ptr<ocf::TimelineStream> staged;
  try { staged = ocf::open_timeline_mix(
      blocks, count, status, sweeps, sweep_count,
      seconds > 0 ? static_cast<std::uint64_t>(std::llround(seconds * rate)) : 0, waking, false, window, window_count,
      bed_transition_frames, mix, final_fade, joins, join_count); }
  catch (...) { return MA_OUT_OF_MEMORY; }
  if (!staged) return status;
  std::lock_guard<std::mutex> lock(e->control);
  close_device(*e);
  e->track_completed.store(false, std::memory_order_release);
  e->whole_track_receipt.store(false, std::memory_order_release);
  e->state.store(OCF_IDLE, std::memory_order_release);
  const auto code = open_device(*e);
  if (code) return code;
  reset_clock(*e, seconds, fade);
  e->timeline_length.store(staged->length(), std::memory_order_relaxed);
  e->timeline = std::move(staged);
  e->whole_timeline_receipt.store(false, std::memory_order_release);
  e->timeline_frames.store(0, std::memory_order_relaxed);
  return start_device(*e);
}

int ocf_play_timeline_effects(ocf_engine* e, const ocf_timeline_block* blocks,
                              uint32_t count, double seconds, double fade,
                              const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                              const ocf_timeline_c1* waking) {
  return play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count, waking, nullptr);
}

int ocf_play_timeline_effects_v2(ocf_engine* e, const ocf_timeline_block* blocks,
                                 uint32_t count, double seconds, double fade,
                                 const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                 const ocf_timeline_c1_window* waking) {
  return play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count, nullptr, waking);
}

int ocf_play_timeline_effects_v3(ocf_engine* e, const ocf_timeline_block* blocks,
                                 uint32_t count, double seconds, double fade,
                                 const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                 const ocf_timeline_c1_window* windows, uint32_t window_count) {
  if ((windows == nullptr) != (window_count == 0)) return MA_INVALID_ARGS;
  return play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count,
                               nullptr, windows, window_count);
}

int ocf_play_timeline_effects_v4(ocf_engine* e, const ocf_timeline_block* blocks,
                                 uint32_t count, double seconds, double fade,
                                 const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                 const ocf_timeline_c1_window* windows, uint32_t window_count,
                                 uint64_t bed_transition_frames) {
  if ((windows == nullptr) != (window_count == 0)) return MA_INVALID_ARGS;
  return play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count,
                               nullptr, windows, window_count, bed_transition_frames);
}

int ocf_play_timeline_effects_v5(ocf_engine* e, const ocf_timeline_block* blocks,
                                 uint32_t count, double seconds, double fade,
                                 const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                 const ocf_timeline_c1_window* windows, uint32_t window_count,
                                 uint64_t bed_transition_frames, uint32_t mix_flags) {
  const auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix) return MA_INVALID_ARGS;
  if ((windows == nullptr) != (window_count == 0)) return MA_INVALID_ARGS;
  return play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count,
                               nullptr, windows, window_count,
                               bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt, *mix);
}

int ocf_play_timeline_effects_v6(ocf_engine* e, const ocf_timeline_block* blocks,
                                 uint32_t count, double seconds, double fade,
                                 const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                 const ocf_timeline_c1_window* windows, uint32_t window_count,
                                 uint64_t bed_transition_frames, uint32_t mix_flags,
                                 const char* ambience) {
  auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix || mix->noise || !ambience || !*ambience ||
      (windows == nullptr) != (window_count == 0)) return MA_INVALID_ARGS;
  try {
    mix->ambience = ambience;
    return play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count,
        nullptr, windows, window_count,
        bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt, *mix);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}

#if defined(OCF_GUIDED_VISUAL_AUDIO)
int ocf_play_guided_visual_mix_v1(ocf_engine* e, const ocf_timeline_block* block,
                             const char* ambience, float ambience_gain) {
  if (!e || !block || (ambience && !*ambience) || block->voice_count > 1 ||
      (block->voice_count && !block->voices) || !std::isfinite(ambience_gain) ||
      ambience_gain < 0 || ambience_gain > 1) return MA_INVALID_ARGS;
  try {
    ocf::TimelineStream::OptionalMix mix;
    if (ambience) mix.ambience = ambience;
    mix.visual_gains = std::make_shared<ocf::TimelineStream::VisualGains>(
        block->bed_gain, block->voice_count ? block->voices[0].gain : 0.f, ambience_gain);
    return play_timeline_effects(e, block, 1, 0, 0, nullptr, 0, nullptr,
        nullptr, 0, std::nullopt, mix);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}
int ocf_guided_visual_mix_gain_v1(ocf_engine* e, uint32_t lane, float gain) {
  if (!e) return MA_INVALID_ARGS;
  std::lock_guard<std::mutex> lock(e->control);
  const auto state = e->state.load(std::memory_order_acquire);
  if (!e->timeline || (state != OCF_PLAYING && state != OCF_PAUSED))
    return MA_INVALID_OPERATION;
  return e->timeline->set_visual_gain(lane, gain) ? MA_SUCCESS : MA_INVALID_ARGS;
}
#endif

int ocf_play_timeline_effects_v7(ocf_engine* e, const ocf_timeline_block* blocks,
                                 uint32_t count, double seconds, double fade,
                                 const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                 const ocf_timeline_c1_window* windows, uint32_t window_count,
                                 uint64_t bed_transition_frames, uint32_t mix_flags,
                                 const char* ambience, uint64_t final_fade) {
  auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix || (ambience && (!*ambience || mix->noise)) ||
      (windows == nullptr) != (window_count == 0)) return MA_INVALID_ARGS;
  try {
    if (ambience) mix->ambience = ambience;
    return play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count,
        nullptr, windows, window_count,
        bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt,
        *mix, final_fade);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}

int ocf_play_timeline_effects_v8(ocf_engine* e, const ocf_timeline_block* blocks,
                                 uint32_t count, double seconds, double fade,
                                 const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                 const ocf_timeline_c1_window* windows, uint32_t window_count,
                                 uint64_t bed_transition_frames, uint32_t mix_flags,
                                 const char* ambience, uint64_t final_fade,
                                 const ocf_timeline_join* joins, uint32_t join_count) {
  auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix || (ambience && (!*ambience || mix->noise)) ||
      (windows == nullptr) != (window_count == 0)) return MA_INVALID_ARGS;
  try {
    if (ambience) mix->ambience = ambience;
    return play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count,
        nullptr, windows, window_count,
        bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt,
        *mix, final_fade, joins, join_count);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}

int ocf_play_timeline_effects_v9(ocf_engine* e, const ocf_timeline_block* blocks,
                                 uint32_t count, double seconds, double fade,
                                 const ocf_timeline_sweep* sweeps, uint32_t sweep_count,
                                 const ocf_timeline_c1_window* windows, uint32_t window_count,
                                 uint64_t bed_transition_frames, uint32_t mix_flags,
                                 const char* ambience, uint64_t final_fade,
                                 const ocf_timeline_join* joins, uint32_t join_count, const ocf_interval_cue* intervals, uint32_t interval_count) {
  auto mix = ocf::decode_timeline_mix(mix_flags);
  if (!mix || (ambience && (!*ambience || mix->noise)) ||
      (windows == nullptr) != (window_count == 0)) return MA_INVALID_ARGS;
  try {
    if (!ocf::decode_interval_specs(*mix,intervals,interval_count,count)) return MA_INVALID_ARGS;
    if (ambience) mix->ambience = ambience;
    return play_timeline_effects(e, blocks, count, seconds, fade, sweeps, sweep_count,
        nullptr, windows, window_count,
        bed_transition_frames ? std::optional<uint64_t>(bed_transition_frames) : std::nullopt,
        *mix, final_fade, joins, join_count);
  } catch (...) { return MA_OUT_OF_MEMORY; }
}

int ocf_take_whole_timeline_receipt(ocf_engine* e) {
  return e && e->whole_timeline_receipt.exchange(false, std::memory_order_acq_rel);
}

double ocf_timeline_elapsed(const ocf_engine* e) {
  if (!e) return -1;
  const auto frames = e->timeline_frames.load(std::memory_order_relaxed);
  return frames == ocf::SessionClock::no_deadline ? -1 : static_cast<double>(frames) / rate;
}

int ocf_play_noise(ocf_engine* e, int noise, double seconds, double fade) {
  if (noise < 0) return MA_INVALID_ARGS;
  ocf_mix_config mix{};
  mix.noise_color = noise;
  mix.gains[3] = .85f;
  mix.stop_after = seconds;
  mix.fade = fade;
  return ocf_play_mix(e, &mix);
}

int ocf_play_file(ocf_engine* e, const char* path, int repeat,
                  double seconds, double fade) {
  if (!path) return MA_INVALID_ARGS;
  ocf_mix_config mix{};
  mix.noise_color = -1;
  mix.files[0] = path;
  mix.gains[0] = 1.f;
  mix.loop_mask = repeat != 0 ? 1 : 0;
  mix.stop_after = seconds;
  mix.fade = fade;
  return play_mix(e, &mix, repeat == 0);
}

int ocf_play_recording(ocf_engine* e, const char* path, int repeat,
                       double seconds, double fade) {
  if (!path || !*path) return MA_INVALID_ARGS;
  ocf_mix_config mix{};
  mix.noise_color = -1;
  mix.files[0] = path;
  mix.gains[0] = 1.f;
  mix.loop_mask = repeat != 0 ? 1 : 0;
  mix.stop_after = seconds;
  mix.fade = fade;
  return play_mix(e, &mix, repeat == 0, 0, 0, true);
}

int ocf_play_practice_file(ocf_engine* e, const char* path, uint64_t practice_id) {
  if (!path || !practice_id) return MA_INVALID_ARGS;
  ocf_mix_config mix{};
  mix.noise_color = -1;
  mix.files[0] = path;
  mix.gains[0] = 1.f;
  return play_mix(e, &mix, true, 0, practice_id, true);
}

uint64_t ocf_take_practice_receipt(ocf_engine* e) {
  return e ? e->practice_receipt.exchange(0, std::memory_order_acq_rel) : 0;
}

int ocf_play_file_excerpt(ocf_engine* e, const char* path, double from, double to) {
  if (!path || !*path || !std::isfinite(from) || !std::isfinite(to) ||
      from < 0 || to <= from || to > 86400) return MA_INVALID_ARGS;
  const auto start = static_cast<uint64_t>(std::llround(from * rate));
  const auto end = static_cast<uint64_t>(std::llround(to * rate));
  if (end <= start) return MA_INVALID_ARGS;
  ocf_mix_config mix{};
  mix.noise_color = -1;
  mix.files[0] = path;
  mix.gains[0] = 1.f;
  mix.stop_after = static_cast<double>(end - start) / rate;
  return play_mix(e, &mix, true, start);
}

void ocf_gain(ocf_engine* e, unsigned int lane, float gain) {
  if (e && lane < e->gains.size() && std::isfinite(gain))
    e->gains[lane].store(std::clamp(gain, 0.0f, 1.0f), std::memory_order_relaxed);
}

double ocf_file_duration(const char* path) {
  if (!path || !*path) return -1;
  ocf::PcmDecoder decoder;
  const auto cfg = ma_decoder_config_init(ma_format_f32, 2, rate);
  if (decoder.open(path, cfg) != MA_SUCCESS) return -1;
  ma_uint64 length = 0, sample_frames = 0;
  std::array<float, 1024> first{};
  const auto result = decoder.length(&length);
  const auto sample = decoder.read(first.data(), 512, &sample_frames);
  const bool valid = result == MA_SUCCESS && length >= sample_frames &&
                     sample_frames == std::min<ma_uint64>(512, length) && sample_frames > 0 &&
                     (sample == MA_SUCCESS || sample == MA_AT_END);
  return valid ? static_cast<double>(length) / rate : -1;
}

double ocf_inspect_file(const char* path) {
  if (!path || !*path) return -1;
  // A compiled plan has a known hold and no file payload to scan.
  if (ocf::PcmDecoder::is_preset(path)) return ocf_file_duration(path);
  ma_decoder decoder{};
  const auto cfg = ma_decoder_config_init(ma_format_f32, 2, rate);
  if (ocf::open_decoder(path, &cfg, &decoder) != MA_SUCCESS) return -1;
  ma_uint64 expected = 0, total = 0;
  const auto measured = ma_decoder_get_length_in_pcm_frames(&decoder, &expected);
  std::array<float, 8192> block{};
  ma_result decoded = MA_SUCCESS;
  while (decoded == MA_SUCCESS && total <= 86400ull * rate) {
    ma_uint64 count = 0;
    decoded = ma_decoder_read_pcm_frames(&decoder, block.data(), block.size() / 2, &count);
    total += count;
    if (!count) break;
  }
  ma_decoder_uninit(&decoder);
  if (total == 0 || total > 86400ull * rate ||
      (decoded != MA_SUCCESS && decoded != MA_AT_END)) return -1;
  if (measured == MA_SUCCESS && expected && (expected > total + 1 || total > expected + 1))
    return -1;
  return static_cast<double>(total) / rate;
}

namespace {
int pause_locked(ocf_engine& e, bool transient_focus) {
  // An explicit pause, route-loss pause, or permanent loss revokes ownership
  // even when the engine is already paused. Repeated transient losses do not.
  if (!transient_focus) e.focus_interrupted = false;
  if (e.state.load(std::memory_order_acquire) != OCF_PLAYING || !e.started) {
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
    if (!transient_focus) release_apple_alert_preference(e);
#endif
    return 0;
  }
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
  invalidate_analysis(e);
#endif
  const auto code = ma_device_stop(&e.device);
  if (!code) {
    e.started = false;
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
    if (!transient_focus) release_apple_alert_preference(e);
#endif
    e.mixer.transport().pause();
    if (e.mixer.transport().state() == ocf::SessionClock::State::paused) {
      e.focus_interrupted = transient_focus;
      e.state.store(OCF_PAUSED, std::memory_order_release);
    }
  }
  return code;
}

int resume_locked(ocf_engine& e, bool deliberate = false) {
  e.focus_interrupted = false;
  if (e.state.load(std::memory_order_acquire) != OCF_PAUSED) return 0;
  if (expire_wall_timer(e)) return 0;
  // Focus gain must not reopen an output after an interrupted handoff.
  if (!deliberate && (!e.initialized || e.rerouted.load(std::memory_order_acquire))) return 0;
#if defined(__ANDROID__) || defined(OCF_TEST_PACED_NULL_AUDIO)
  if (deliberate) {
    // Android can switch routes while a stopped backend sends no callback.
    // Resolve the current default at explicit Resume, not on a polling timer.
    release_output(e);
    e.rerouted.store(false, std::memory_order_release);
  }
#endif
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
  request_apple_alert_preference(e);
  if (![[AVAudioSession sharedInstance] setActive:YES error:nullptr]) {
    release_apple_alert_preference(e);
    return MA_ERROR;
  }
#endif
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
  invalidate_analysis(e);
#endif
  e.resume_starting.store(true, std::memory_order_release);
  int code = 0;
#if defined(OCF_TEST_PACED_NULL_AUDIO)
  const auto failure = e.test_resume_failure;
  e.test_resume_failure = 0;
  if (failure == 1) code = MA_ERROR;
#endif
  if (!code) code = open_device(e);
#if defined(OCF_TEST_PACED_NULL_AUDIO)
  if (!code && failure == 2) code = MA_ERROR;
#endif
  if (!code && expire_wall_timer(e)) {
    e.resume_starting.store(false, std::memory_order_release);
    return 0;
  }
  if (!code) code = ma_device_start(&e.device);
  if (!code) {
    e.started = true;
    e.mixer.transport().resume();
    e.state.store(OCF_PLAYING, std::memory_order_release);
  } else {
    // Keep the exact paused session for a later deliberate retry. In
    // particular, never fall back to a second output after a failed start.
    release_output(e);
#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
    release_apple_alert_preference(e);
#endif
  }
  e.resume_starting.store(false, std::memory_order_release);
  return code;
}
}

#if defined(MA_APPLE_MOBILE) && TARGET_OS_IOS
namespace {
void observe_apple_audio(ocf_engine& e) {
  auto observer = std::make_shared<AppleAudioObserver>();
  observer->engine = &e;
  e.apple_audio_observer = observer;
  auto* center = [NSNotificationCenter defaultCenter];
  auto* session = [AVAudioSession sharedInstance];
  observer->interruption = [center addObserverForName:AVAudioSessionInterruptionNotification
      object:session queue:nil usingBlock:^(NSNotification* note) {
    NSNumber* type = note.userInfo[AVAudioSessionInterruptionTypeKey];
    if (!type) return;
    const auto kind = type.unsignedIntegerValue;
    NSNumber* options = note.userInfo[AVAudioSessionInterruptionOptionKey];
    const bool should_resume =
        (options.unsignedIntegerValue & AVAudioSessionInterruptionOptionShouldResume) != 0;
    // Avoid taking the engine lock synchronously inside a Core Audio call.
    dispatch_async(dispatch_get_main_queue(), ^{
      std::lock_guard<std::mutex> lifetime(observer->lifetime);
      auto* engine = observer->engine;
      if (!engine) return;
      std::lock_guard<std::mutex> lock(engine->control);
      if (kind == AVAudioSessionInterruptionTypeBegan) {
        pause_locked(*engine, true);
      } else if (kind == AVAudioSessionInterruptionTypeEnded && engine->focus_interrupted) {
        if (!should_resume || engine->rerouted.load(std::memory_order_acquire)) {
          engine->focus_interrupted = false;
          release_apple_alert_preference(*engine);
        } else {
          resume_locked(*engine);
        }
      }
    });
  }];
  observer->route = [center addObserverForName:AVAudioSessionRouteChangeNotification
      object:session queue:nil usingBlock:^(NSNotification* note) {
    NSNumber* reason = note.userInfo[AVAudioSessionRouteChangeReasonKey];
    if (reason.unsignedIntegerValue != AVAudioSessionRouteChangeReasonOldDeviceUnavailable)
      return;
    dispatch_async(dispatch_get_main_queue(), ^{
      std::lock_guard<std::mutex> lifetime(observer->lifetime);
      if (observer->engine) ocf_pause(observer->engine);
    });
  }];
}

void stop_observing_apple_audio(ocf_engine& e) noexcept {
  auto observer = std::move(e.apple_audio_observer);
  if (!observer) return;
  {
    std::lock_guard<std::mutex> lifetime(observer->lifetime);
    observer->engine = nullptr;
  }
  auto* center = [NSNotificationCenter defaultCenter];
  if (observer->interruption) [center removeObserver:observer->interruption];
  if (observer->route) [center removeObserver:observer->route];
}
}
#endif

int ocf_pause(ocf_engine* e) {
  if (!e) return MA_INVALID_ARGS;
  std::lock_guard<std::mutex> lock(e->control);
  return pause_locked(*e, false);
}

int ocf_resume(ocf_engine* e) {
  if (!e) return MA_INVALID_ARGS;
  std::lock_guard<std::mutex> lock(e->control);
  return resume_locked(*e, true);
}

#if defined(OCF_TEST_PACED_NULL_AUDIO)
int ocf_test_resume_output(ocf_engine* e, int fail_next) {
  std::lock_guard<std::mutex> lock(e->control);
  e->test_resume_failure = fail_next;
  return e->test_device_opens;
}
#endif

int ocf_pause_for_audio_focus(ocf_engine* e) {
  if (!e) return MA_INVALID_ARGS;
  std::lock_guard<std::mutex> lock(e->control);
  return pause_locked(*e, true);
}

int ocf_resume_from_audio_focus(ocf_engine* e) {
  if (!e) return MA_INVALID_ARGS;
  std::lock_guard<std::mutex> lock(e->control);
  // Do not start a stream on a rerouted device while cleanup handles the route.
  if (e->rerouted.load(std::memory_order_acquire)) e->focus_interrupted = false;
  return e->focus_interrupted ? resume_locked(*e) : 0;
}

int ocf_stop(ocf_engine* e) {
  if (!e) return MA_INVALID_ARGS;
  std::lock_guard<std::mutex> lock(e->control);
  close_device(*e);
  e->track_completed.store(false, std::memory_order_release);
  e->whole_track_receipt.store(false, std::memory_order_release);
  e->mixer.transport().stop();
  e->remaining.store(ocf::SessionClock::no_deadline, std::memory_order_relaxed);
  e->state.store(OCF_IDLE, std::memory_order_release);
  return 0;
}

#if defined(__ANDROID__) || defined(OCF_TEST_PACED_NULL_AUDIO)
void ocf_temporary_duck(ocf_engine* e, int ducked) {
  if (e) e->temporary_duck.store(ducked != 0, std::memory_order_relaxed);
}
#endif

void ocf_master(ocf_engine* e, float gain) {
  if (e && std::isfinite(gain)) e->master.store(std::clamp(gain, 0.0f, 1.0f));
}

int ocf_state(const ocf_engine* e) {
  return e ? e->state.load(std::memory_order_acquire) : OCF_IDLE;
}

double ocf_remaining(const ocf_engine* e) {
  if (!e) return -1;
  const auto state = e->state.load(std::memory_order_acquire);
  const auto deadline = e->wall_deadline_ms.load(std::memory_order_relaxed);
  if (deadline && (state == OCF_PLAYING || state == OCF_PAUSED))
    return static_cast<double>(
        std::min(ocf::wall_budget_frames(deadline, wall_now_ms(), rate),
                 e->wall_playback_remaining.load(std::memory_order_relaxed))) / rate;
  const auto frames = e->remaining.load(std::memory_order_relaxed);
  return frames == ocf::SessionClock::no_deadline ? -1 : static_cast<double>(frames) / rate;
}


double ocf_track_elapsed(const ocf_engine* e) {
  if (!e) return -1;
  const auto frames = e->track_frames.load(std::memory_order_relaxed);
  return frames == ocf::SessionClock::no_deadline ? -1 : static_cast<double>(frames) / rate;
}


int ocf_track_completed(const ocf_engine* e) {
  return e && e->track_completed.load(std::memory_order_acquire);
}

int ocf_take_whole_track_receipt(ocf_engine* e) {
  return e && e->whole_track_receipt.exchange(false, std::memory_order_acq_rel);
}

double ocf_track_duration(const ocf_engine* e) {
  if (!e) return -1;
  const auto frames = e->track_length.load(std::memory_order_relaxed);
  return frames == 0 ? -1 : static_cast<double>(frames) / rate;
}

double ocf_timeline_duration(const ocf_engine* e) {
  if (!e) return -1;
  const auto frames = e->timeline_length.load(std::memory_order_relaxed);
  return frames ? static_cast<double>(frames) / rate : -1;
}

static int request_seek(ocf_engine* e, double seconds, bool timeline) {
  if (!e || !std::isfinite(seconds) || seconds < 0 || seconds > 86400)
    return MA_INVALID_ARGS;
  std::lock_guard<std::mutex> lock(e->control);
  const auto state = e->state.load(std::memory_order_acquire);
  const auto length = (timeline ? e->timeline_length : e->track_length)
      .load(std::memory_order_relaxed);
  if (!(timeline ? bool(e->timeline) : bool(e->track_path)) || !length ||
      (state != OCF_PLAYING && state != OCF_PAUSED))
    return MA_INVALID_OPERATION;
  if (e->seek_state.load(std::memory_order_relaxed) == OCF_SEEK_PENDING)
    return MA_BUSY;
  const auto frame = static_cast<std::uint64_t>(std::llround(seconds * rate));
  if (frame > length) return MA_OUT_OF_RANGE;
  e->seek_frame = std::min(frame, length - 1);
#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
  invalidate_analysis(*e);
#endif
  e->seek_state.store(OCF_SEEK_PENDING, std::memory_order_relaxed);
  e->track_work.notify_one();
  return MA_SUCCESS;
}

int ocf_track_seek(ocf_engine* e, double seconds) {
  return request_seek(e, seconds, false);
}

int ocf_timeline_seek(ocf_engine* e, double seconds) {
  return request_seek(e, seconds, true);
}

int ocf_track_seek_state(const ocf_engine* e) {
  return e ? e->seek_state.load(std::memory_order_acquire) : OCF_SEEK_IDLE;
}

#if defined(OCF_LABS_VISUAL_AUDIO)
extern "C" OCF_API void ocf_labs_visual_enable(ocf_engine* e, int enabled) {
  if (e) e->labs_pcm.enable(enabled != 0);
}

extern "C" OCF_API uint32_t ocf_labs_visual_read(
    ocf_engine* e, float* interleaved, uint32_t max_frames) {
  return e ? e->labs_pcm.read(interleaved, max_frames) : 0;
}
#endif

#if defined(OCF_LABS_CONTINUOUS_ANALYSIS)
int ocf_labs_analysis_enable(ocf_engine* e, int enabled) {
  if (!e) return MA_INVALID_ARGS;
  std::lock_guard<std::mutex> lock(e->control);
  try {
    e->labs_analysis.set_enabled(enabled != 0);
    return MA_SUCCESS;
  } catch (...) {
    return MA_ERROR;
  }
}

int ocf_labs_analysis_latest(ocf_engine* e, uint64_t* first_frame,
                             double* left_rms, double* right_rms) {
  if (!e || !first_frame || !left_rms || !right_rms ||
      e->state.load(std::memory_order_acquire) != OCF_PLAYING ||
      e->seek_state.load(std::memory_order_acquire) == OCF_SEEK_PENDING) return 0;
  ocf::LabsAnalysisWorker::Sample sample;
  if (!e->labs_analysis.latest(sample)) return 0;
  *first_frame = sample.first_frame;
  *left_rms = sample.left_rms;
  *right_rms = sample.right_rms;
  return 1;
}

int ocf_labs_analysis_spectrum(ocf_engine* e, ocf_labs_spectrum* output) {
  if (!e || !output || e->state.load(std::memory_order_acquire) != OCF_PLAYING ||
      e->seek_state.load(std::memory_order_acquire) == OCF_SEEK_PENDING) return 0;
  ocf::LabsAnalysisWorker::Sample sample;
  if (!e->labs_analysis.latest(sample)) return 0;
  *output = {};
  output->first_frame = sample.first_frame;
  output->sample_rate = sample.stamp.sample_rate;
  const auto& result = sample.spectrum;
  output->pair_count = result.pair_count;
  output->modulation_count = result.modulation_count;
  output->ambiguous = result.ambiguous;
  for (unsigned i = 0; i < result.pair_count; ++i) {
    output->left_hz[i] = result.pairs[i].left_hz;
    output->right_hz[i] = result.pairs[i].right_hz;
  }
  for (unsigned i = 0; i < result.modulation_count; ++i) {
    output->modulation_channel[i] = result.modulation[i].channel;
    output->modulation_carrier_hz[i] = result.modulation[i].carrier_hz;
    output->modulation_rate_hz[i] = result.modulation[i].rate_hz;
    output->modulation_depth[i] = result.modulation[i].depth;
  }
  return 1;
}
#endif
