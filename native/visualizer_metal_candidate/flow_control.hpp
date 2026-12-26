// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <algorithm>
#include <cmath>
#include <cstddef>
#include <cstdint>

namespace ocf::metal_candidate {
// Private, separate Native Flow material; does not implement Milkdrop.
// Caller supplies the existing visual-source choice and validated reading.
// No playback input, engine controls, pointer retention or allocation.
enum class Source { audio, independent, reference, measured, flow };
struct Uniforms {
  float phase;
  float amplitude;
  float width;
  float height;
};
static_assert(sizeof(Uniforms) == 16);
struct FrameInput {
  Source source = Source::flow;
  double elapsed = 0; // visual clock, frozen by host when paused/backgrounded
  bool reduced_motion = false;
  const float* stereo = nullptr; // passive copied samples, maximum 512 frames
  std::size_t frames = 0;
  bool current_pcm = false; // host checks current subscription/loss/source
  bool reference_verified = false; // existing pinned reference frame
  bool measured_verified = false; // existing unique/explicit reading
  double gap_hz = 0;
};
struct Plan {
  Uniforms uniforms;
  bool measurement_unavailable;
};

inline double safe_time(double seconds) {
  return std::isfinite(seconds) && seconds >= 0 ? seconds : 0.;
}
inline float pcm_rms(const FrameInput& input, float fallback) {
  if (!input.current_pcm || !input.stereo || input.frames == 0 ||
      input.frames > 512) return fallback;
  double sum = 0;
  for (std::size_t i = 0; i < input.frames * 2; ++i) {
    const float v = input.stereo[i];
    if (!std::isfinite(v)) return fallback;
    const double sample = std::clamp(v, -1.f, 1.f);
    sum += sample * sample;
  }
  return static_cast<float>(std::sqrt(sum / (input.frames * 2)));
}
inline Plan plan(const FrameInput& input, float width, float height) {
  constexpr double pi = 3.14159265358979323846;
  const double seconds = safe_time(input.elapsed);
  // Match the existing smooth flow's 32-second phase. The other
  // sources modulate only bounded ribbon geometry, not luminance.
  const double phase = 2 * pi * std::fmod(seconds, 32.) / 32.;
  const float independent = .10f + .02f * std::sin(2*pi*std::fmod(seconds, 9.)/9.);
  float amplitude = .12f;
  bool unavailable = false;
  switch (input.source) {
    case Source::audio:
      amplitude = .08f + .06f * pcm_rms(input, 0.f);
      break;
    case Source::independent:
      amplitude = independent;
      break;
    case Source::reference:
      amplitude = input.reference_verified
        ? .09f + .07f * pcm_rms(input, (independent-.09f)/.07f) : independent;
      break;
    case Source::measured: {
      unavailable = !input.measured_verified || !std::isfinite(input.gap_hz) ||
                    input.gap_hz < .65 || input.gap_hz > 20.;
      // Same gentle measured period as experimental_visual_source.dart.
      const double period = unavailable ? 9. : 20. - input.gap_hz * .4;
      amplitude = unavailable ? independent :
        .10f + .015f * std::sin(2*pi*std::fmod(seconds, period)/period);
      break;
    }
    case Source::flow: break;
  }
  // Reduced motion is static regardless of audio/reference/measured input.
  return {{input.reduced_motion ? 0.f : static_cast<float>(phase),
           input.reduced_motion ? .08f : amplitude, width, height}, unavailable};
}
} // namespace ocf::metal_candidate
