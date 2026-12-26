// SPDX-License-Identifier: Apache-2.0
#include "flow_control.hpp"
#include <array>
#include <cassert>
#include <limits>
#include <iostream>
using namespace ocf::metal_candidate;
int main() {
  FrameInput i;
  auto a = plan(i, 320, 180);
  i.elapsed = 8.;
  auto b = plan(i, 320, 180);
  assert(a.uniforms.phase != b.uniforms.phase);
  assert(b.uniforms.amplitude == .12f);
  i.elapsed = 32.;
  const auto wrapped = plan(i, 320, 180);
  assert(wrapped.uniforms.phase == a.uniforms.phase);
  assert(wrapped.uniforms.amplitude == a.uniforms.amplitude);
  i.elapsed = 8.;
  i.source = Source::independent;
  const auto independent = plan(i,320,180).uniforms.amplitude;
  assert(independent != a.uniforms.amplitude);
  i.source = Source::measured;
  assert(plan(i,320,180).measurement_unavailable);
  assert(plan(i,320,180).uniforms.amplitude == independent);
  i.measured_verified = true; i.gap_hz = 4.;
  auto measured = plan(i,320,180);
  assert(!measured.measurement_unavailable);
  i.gap_hz = 12.;
  assert(plan(i,320,180).uniforms.amplitude != measured.uniforms.amplitude);
  i.gap_hz = std::numeric_limits<double>::quiet_NaN();
  assert(plan(i,320,180).measurement_unavailable);
  std::array<float,1024> samples;
  samples.fill(.25f);
  i.stereo = samples.data(); i.frames = 512; i.current_pcm = true;
  i.source = Source::audio;
  const auto original = samples;
  assert(plan(i,320,180).uniforms.amplitude > .08f);
  assert(samples == original);
  i.current_pcm = false;
  assert(plan(i,320,180).uniforms.amplitude == .08f);
  i.current_pcm = true; i.stereo = nullptr;
  assert(plan(i,320,180).uniforms.amplitude == .08f);
  i.stereo = samples.data(); i.frames = 0;
  assert(plan(i,320,180).uniforms.amplitude == .08f);
  i.frames = 513;
  assert(plan(i,320,180).uniforms.amplitude == .08f);
  i.frames = 512; samples[0] = std::numeric_limits<float>::infinity();
  assert(plan(i,320,180).uniforms.amplitude == .08f);
  i.source = Source::reference; i.reference_verified = false;
  assert(plan(i,320,180).uniforms.amplitude == independent);
  i.reference_verified = true; samples.fill(.25f);
  assert(plan(i,320,180).uniforms.amplitude != independent);
  i.reduced_motion = true;
  for (auto s : {Source::audio, Source::independent, Source::reference,
                 Source::measured, Source::flow}) {
    i.source = s;
    auto p = plan(i,320,180);
    assert(p.uniforms.phase == 0 && p.uniforms.amplitude == .08f);
    i.elapsed += 1000;
    auto q = plan(i,320,180);
    assert(p.uniforms.phase == q.uniforms.phase &&
           p.uniforms.amplitude == q.uniforms.amplitude);
  }
  i.reduced_motion = false; i.elapsed = std::numeric_limits<double>::infinity();
  assert(plan(i,320,180).uniforms.phase == 0);
  i.elapsed = -1.;
  assert(plan(i,320,180).uniforms.phase == 0);
  i.elapsed = std::numeric_limits<double>::quiet_NaN();
  assert(plan(i,320,180).uniforms.phase == 0);
  std::cout << "NATIVE_FLOW_CONTROL_PASS separate material; no GPU or ProjectM\n";
}
