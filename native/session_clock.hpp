// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <algorithm>
#include <cstdint>
#include <limits>

namespace ocf {

// Absolute timer budgets use wall time, not elapsed playback time. A recipe
// can never request more than a day, even if the device clock jumps backward.
constexpr std::int64_t max_wall_budget_ms = 86400000;

[[nodiscard]] constexpr std::uint64_t wall_budget_frames(
    std::int64_t deadline_ms, std::int64_t now_ms, std::uint32_t rate) noexcept {
  if (deadline_ms <= now_ms) return 0;
  // Unsigned subtraction also keeps this well-defined for extreme clock values.
  const auto left = static_cast<std::uint64_t>(deadline_ms) -
                    static_cast<std::uint64_t>(now_ms);
  return std::min<std::uint64_t>(left, max_wall_budget_ms) * rate / 1000;
}

// Owned by the render thread. The device adapter applies commands at a block
// boundary; the policy below resolves timer and narration at individual frames.
class SessionClock {
 public:
  enum class State { stopped, playing, paused, expired };
  static constexpr auto no_deadline = std::numeric_limits<std::uint64_t>::max();

  struct Slice {
    std::uint32_t frames{};
    std::uint64_t first{};
  };

  void start(std::uint64_t deadline = no_deadline,
             std::uint64_t fade_frames = 0) noexcept {
    frame_ = 0;
    deadline_ = deadline;
    fade_ = deadline == no_deadline ? 0 : std::min(fade_frames, deadline);
    state_ = deadline == 0 ? State::expired : State::playing;
  }

  // The device must be stopped by the controller while repositioning.
  // Preserve paused state and the original absolute fade/deadline.
  void reposition(std::uint64_t frame) noexcept {
    if (state_ == State::playing || state_ == State::paused)
      frame_ = std::min(frame, deadline_);
  }

  // Synchronize only an absolute timer at callback boundaries. The relative
  // clock used by ordinary mixes is never synchronized and still pauses.
  void sync_wall_budget(std::uint64_t frames_left, std::uint64_t fade_frames,
                        std::uint64_t playback_limit = no_deadline) noexcept {
    if (state_ != State::playing && state_ != State::paused) return;
    const auto playable = playback_limit - std::min(frame_, playback_limit);
    deadline_ = frame_ + std::min({frames_left, playable, no_deadline - frame_ - 1});
    fade_ = std::min(fade_frames, deadline_);
    if (deadline_ == frame_) state_ = State::expired;
  }

  void pause() noexcept {
    if (state_ == State::playing) state_ = State::paused;
  }

  void resume() noexcept {
    if (state_ == State::paused) state_ = State::playing;
  }

  void stop() noexcept {
    state_ = State::stopped;
    frame_ = 0;
    fade_ = 0;
    deadline_ = no_deadline;
  }

  [[nodiscard]] Slice take(std::uint32_t requested) noexcept {
    if (state_ != State::playing) return {0, frame_};
    const auto playable = std::min<std::uint64_t>(requested, deadline_ - frame_);
    const Slice slice{static_cast<std::uint32_t>(playable), frame_};
    frame_ += playable;
    if (frame_ == deadline_) state_ = State::expired;
    return slice;
  }

  // The last playable frame is exactly silent for a non-zero fade. Outside
  // the slice returned from take(), the caller must write silence.
  [[nodiscard]] float timer_gain(std::uint64_t sample_frame) const noexcept {
    if (sample_frame >= deadline_) return 0.0f;
    const auto frames_left = deadline_ - sample_frame - 1;
    if (fade_ == 0 || frames_left >= fade_) return 1.0f;
    return static_cast<float>(frames_left) / static_cast<float>(fade_);
  }

  [[nodiscard]] State state() const noexcept { return state_; }
  [[nodiscard]] std::uint64_t frame() const noexcept { return frame_; }
  [[nodiscard]] std::uint64_t remaining() const noexcept {
    return deadline_ == no_deadline ? no_deadline : deadline_ - frame_;
  }

 private:
  State state_{State::stopped};
  std::uint64_t frame_{};
  std::uint64_t deadline_{no_deadline};
  std::uint64_t fade_{};
};

// One speech lane. A gap is measured from end of the decoded clip; zero
// specifies adjacent repetitions, not simultaneous voices. Invalid ranges
// cannot wrap back onto a previous part of the session.
struct SpeechSchedule {
  static constexpr auto silent = SessionClock::no_deadline;
  std::uint64_t offset{};
  std::uint64_t length{};
  std::uint64_t gap{};
  bool repeat{};

  [[nodiscard]] bool valid() const noexcept {
    return length > 0 && length <= silent - offset &&
           (!repeat || gap <= silent - length);
  }

  [[nodiscard]] std::uint64_t cursor(std::uint64_t frame) const noexcept {
    if (!valid() || frame < offset) return silent;
    auto local = frame - offset;
    if (repeat) local %= length + gap;
    return local < length ? local : silent;
  }
};

}  // namespace ocf
