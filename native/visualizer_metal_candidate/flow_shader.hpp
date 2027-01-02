// SPDX-License-Identifier: Apache-2.0
#pragma once
namespace ocf::metal_candidate {
// A single fixed-palette material inspired by ExperimentalVisualFlow.
// Nothing here evaluates or claims compatibility with Milkdrop presets.
inline constexpr char shader[] = R"METAL(
#include <metal_stdlib>
using namespace metal;
struct Uniforms { float phase, amplitude, width, height; };
kernel void native_flow(texture2d<float, access::write> out [[texture(0)]],
                        constant Uniforms& u [[buffer(0)]],
                        uint2 p [[thread_position_in_grid]]) {
  if (p.x >= out.get_width() || p.y >= out.get_height()) return;
  float2 xy = (float2(p) + 0.5f) / float2(u.width, u.height);
  float opacity = 0.0f;
  for (int strand = 0; strand < 7; ++strand) {
    float y = 0.5f + 0.071f * float(strand - 3) +
      u.amplitude * sin(xy.x * 6.283185307f + u.phase + float(strand) * 0.4f);
    float distance = abs(y - xy.y) * u.height;
    opacity = max(opacity, 1.0f - smoothstep(0.4f, 1.5f, distance));
  }
  const float3 background = float3(8., 15., 33.) / 255.f;
  const float3 ribbon = float3(57., 98., 121.) / 255.f;
  out.write(float4(mix(background, ribbon, opacity), 1.0f), p);
}
)METAL";
}
