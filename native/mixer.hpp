// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "session_clock.hpp"

#include <array>
#include <cmath>
#include <cstdint>

namespace ocf {

// Procedural ABI codes 0..2 are stable. Code 3 is not bundled rain.
enum class NoiseKind : std::uint8_t { white, pink, brown, sweeping_pink };

class Noise {
 public:
  explicit Noise(std::uint32_t seed) noexcept : random_(seed == 0 ? 1 : seed) {}

  float sample(NoiseKind kind) noexcept {
    random_ = step(random_);
    const float w = static_cast<float>(random_ >> 8) / 8388608.0f - 1.0f;
    if (kind == NoiseKind::white) return w;
    if (kind == NoiseKind::brown) {
      brown_ = std::clamp(.995f * brown_ + .025f * w, -1.0f, 1.0f);
      return brown_;
    }
    // Cascaded response approximation. This is generic colored noise, not
    // any OCF or Farfield reference profile.
    pink_[0] = .99886f * pink_[0] + w * .0555179f;
    pink_[1] = .99332f * pink_[1] + w * .0750759f;
    pink_[2] = .96900f * pink_[2] + w * .1538520f;
    pink_[3] = .86650f * pink_[3] + w * .3104856f;
    pink_[4] = .55000f * pink_[4] + w * .5329522f;
    pink_[5] = -.7616f * pink_[5] - w * .0168980f;
    const float result = (pink_[0] + pink_[1] + pink_[2] + pink_[3] +
                         pink_[4] + pink_[5] + pink_[6] + w * .5362f) * .11f;
    pink_[6] = w * .115926f;
    return std::clamp(result, -1.0f, 1.0f);
  }

  // Called only on a fresh lane before producing PCM. Use binary lifting
  // over xorshift state, then warm the bounded color filters near the seek.
  void skip_white(std::uint64_t samples) noexcept {
    if (!samples) return;
    std::array<std::uint32_t, 32> columns{}, squared{};
    for (unsigned i = 0; i < 32; ++i) columns[i] = step(1u << i);
    auto transform = [](const auto& basis, std::uint32_t state) {
      std::uint32_t result = 0;
      for (unsigned i = 0; i < 32; ++i)
        if (state & (1u << i)) result ^= basis[i];
      return result;
    };
    for (;;) {
      if (samples & 1) random_ = transform(columns, random_);
      if (!(samples >>= 1)) break;
      for (unsigned i = 0; i < 32; ++i) squared[i] = transform(columns, columns[i]);
      columns = squared;
    }
  }

 private:
  static std::uint32_t step(std::uint32_t value) noexcept {
    value ^= value << 13;
    value ^= value >> 17;
    return value ^ (value << 5);
  }
  std::uint32_t random_;
  float brown_ = 0;
  std::array<float, 7> pink_{};
};

class Gain {
 public:
  void target(float value, std::uint32_t frames) noexcept {
    target_ = std::isfinite(value) ? std::clamp(value, 0.0f, 1.0f) : 0.0f;
    frames_ = frames;
    if (frames_ == 0) value_ = target_;
    step_ = frames_ ? (target_ - value_) / static_cast<float>(frames_) : 0;
  }
  float advance() noexcept {
    if (frames_) {
      if (--frames_) value_ += step_;
      else value_ = target_;
    }
    return value_;
  }
 private:
  float value_ = 0;
  float target_ = 0;
  float step_ = 0;
  std::uint32_t frames_ = 0;
};

struct Stereo { float left{}, right{}; };

// A 20-second full left/right cycle on the 48 kHz playback clock. The
// pink filters retain independently seeded channels; bounded square-root
// gains give constant expected stereo power without touching other lanes.
// At either extreme both channels remain audible. No Focus signal is made.
inline Stereo sample_stereo_noise(Noise& left, Noise& right, NoiseKind kind,
                                  std::uint64_t frame) noexcept {
  Stereo sample{left.sample(kind), right.sample(kind)};
  if (kind == NoiseKind::sweeping_pink) {
    constexpr std::uint64_t period = 20ull * 48000;
    constexpr double tau = 6.2831853071795864769;
    const auto pan = .84f * static_cast<float>(std::sin(
        tau * static_cast<double>(frame % period) / period));
    sample.left *= std::sqrt(.5f * (1.f - pan));
    sample.right *= std::sqrt(.5f * (1.f + pan));
  }
  return sample;
}

// All buffers are borrowed from preallocated producer storage for this call.
// The UI never invokes this on the device thread or supplies per-frame logic.
class Mixer {
 public:
  static constexpr std::size_t file_lanes = 3; // ambience, bed/complete, speech
  static constexpr std::size_t noise_lane = 3;
  static constexpr float lane_headroom = .225f;
  static constexpr float bundled_ambience_sample_cap = .24f;

  SessionClock& transport() noexcept { return transport_; }
  void noise(bool enabled, NoiseKind kind) noexcept {
    noise_enabled_ = enabled;
    noise_kind_ = kind;
  }
  // Quick Play reserves the source's full-level headroom so reducing just
  // that source cannot raise the background. Other mixes retain their
  // existing gain-dependent headroom; no signal-dependent processing.
  void reserve_quick_primary(bool enabled) noexcept {
    reserve_quick_primary_ = enabled;
  }
  void gain(std::size_t lane, float level, std::uint32_t ramp) noexcept {
    if (lane < levels_.size()) levels_[lane].target(level, ramp);
  }
  void master(float level, std::uint32_t ramp) noexcept {
    master_.target(level, ramp);
  }
  void render(Stereo* output, std::uint32_t frames,
              const std::array<const Stereo*, file_lanes>& files,
              const Stereo* ambience = nullptr) noexcept {
    const auto part = transport_.take(frames);
    for (std::uint32_t i = 0; i < part.frames; ++i) {
      Stereo mix{};
      float active_gain = 0.f;
      for (std::size_t lane = 0; lane < file_lanes; ++lane) {
        const auto g = levels_[lane].advance();
        if (const auto* samples = files[lane]) {
          active_gain += (reserve_quick_primary_ && lane == 0) ? 1.f : g;
          mix.left += safe(samples[i].left) * g;
          mix.right += safe(samples[i].right) * g;
        }
      }
      const auto g = levels_[noise_lane].advance();
      if (noise_enabled_) {
        active_gain += g;
        const auto sample = sample_stereo_noise(noise_left_, noise_right_, noise_kind_,
                                                part.first + i);
        mix.left += sample.left * g;
        mix.right += sample.right * g;
      } else if (ambience) {
        // The existing rain/ocean clips are bounded below .24 full scale.
        // The fourth lane keeps its own level and reserves that known bound.
        active_gain += bundled_ambience_sample_cap * g;
        mix.left += std::clamp(safe(ambience[i].left), -bundled_ambience_sample_cap,
                               bundled_ambience_sample_cap) * g;
        mix.right += std::clamp(safe(ambience[i].right), -bundled_ambience_sample_cap,
                                bundled_ambience_sample_cap) * g;
      }
      // No signal-dependent gain: preserve the configured relative lane
      // levels and use headroom only when their combined bound exceeds unity.
      // Both channels use the same gain; inactive lanes reserve nothing.
      const auto out = master_.advance() / std::max(1.f, active_gain) *
                       transport_.timer_gain(part.first + i);
      output[i] = {mix.left * out, mix.right * out};
    }
    std::fill(output + part.frames, output + frames, Stereo{});
  }

  // One complete recording needs no lane headroom. The volume and sleep
  // timer still apply, and neither can amplify the decoded track.
  void render_recording(Stereo* output, std::uint32_t frames,
                        const Stereo* input) noexcept {
    const auto part = transport_.take(frames);
    for (std::uint32_t i = 0; i < part.frames; ++i) {
      const auto amp = master_.advance() * transport_.timer_gain(part.first + i);
      output[i] = input ? Stereo{safe(input[i].left) * amp, safe(input[i].right) * amp}
                        : Stereo{};
    }
    std::fill(output + part.frames, output + frames, Stereo{});
  }

  // The timeline producer already applies lane gain and headroom. Keep
  // master and the audio-clock timer on the same device path as other modes.
  void render_mix(Stereo* output, std::uint32_t frames, const Stereo* input) noexcept {
    const auto part = transport_.take(frames);
    for (std::uint32_t i = 0; i < part.frames; ++i) {
      const auto amp = master_.advance() * transport_.timer_gain(part.first + i);
      output[i] = {input[i].left * amp, input[i].right * amp};
    }
    std::fill(output + part.frames, output + frames, Stereo{});
  }

 private:
  static float safe(float x) noexcept {
    return std::isfinite(x) ? std::clamp(x, -1.0f, 1.0f) : 0.0f;
  }
  SessionClock transport_;
  Noise noise_left_{0xd8372309}, noise_right_{0x74a2bf19};
  std::array<Gain, 4> levels_{};
  Gain master_{};
  bool reserve_quick_primary_ = false;
  bool noise_enabled_ = false;
  NoiseKind noise_kind_ = NoiseKind::white;
};
}  // namespace ocf
