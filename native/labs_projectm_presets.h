// SPDX-License-Identifier: Apache-2.0
#ifndef OCF_LABS_PROJECTM_PRESETS_H
#define OCF_LABS_PROJECTM_PRESETS_H

#include <string_view>

namespace ocf::labs {

// OCF-authored (not gallery) MilkDrop composite shaders. Match dark background
// and peak color across scenes; no audio-driven exposure or timed flashes.
inline constexpr char kSquare[] = R"ocf([preset00]
MILKDROP_PRESET_VERSION=201
PSVERSION_WARP=0
PSVERSION_COMP=3
fDecay=0
warp=0
wave_a=0
comp_1=`shader_body
comp_2=`{
comp_3=`float2 p = uv - float2(0.5, 0.5);
comp_4=`p.x *= texsize.x / texsize.y;
comp_5=`float3 accum = float3(0.022, 0.034, 0.055);
comp_6=`for (int i = 0; i < 7; ++i) {
comp_7=`  float f = float(i);
comp_8=`  float phase = time * 0.32 - f * 0.42;
comp_9=`  float angle = f * 0.12 + 0.38 * sin(phase);
comp_10=`  float2 drift = 0.029 * float2(cos(phase), sin(phase)) * f / 6.0;
comp_11=`  float2 t = p - drift;
comp_12=`  float2 q = float2(t.x * cos(angle) - t.y * sin(angle), t.x * sin(angle) + t.y * cos(angle));
comp_13=`  float span = 0.062 + f * 0.090 + 0.016 * sin(phase);
comp_14=`  float dist = abs(max(abs(q.x), abs(q.y)) - span);
comp_15=`  float edge = 1.0 - smoothstep(0.002, 0.008, dist);
comp_16=`  float halo = 1.0 - smoothstep(0.005, 0.024, dist);
comp_17=`  float3 ink = lerp(float3(0.12, 0.56, 0.62), float3(0.34, 0.31, 0.53), f / 6.0);
comp_18=`  accum = max(accum, float3(0.022, 0.034, 0.055) + ink * (0.58 * edge + 0.16 * halo));
comp_19=`}
comp_20=`float point = 1.0 - smoothstep(0.005, 0.010, length(p));
comp_21=`ret = min(max(accum, float3(0.22, 0.44, 0.48) * point), float3(0.30, 0.47, 0.50));
comp_22=`}
)ocf";

inline constexpr char kOrbit[] = R"ocf([preset00]
MILKDROP_PRESET_VERSION=201
PSVERSION_WARP=0
PSVERSION_COMP=3
fDecay=0
warp=0
wave_a=0
comp_1=`shader_body
comp_2=`{
comp_3=`float2 p = uv - float2(0.5, 0.5);
comp_4=`p.x *= texsize.x / texsize.y;
comp_5=`float3 base = float3(0.022, 0.034, 0.055);
comp_6=`float3 accum = base;
comp_7=`for (int i = 0; i < 6; ++i) {
comp_8=`  float f = float(i);
comp_9=`  float phase = time * 0.27 - f * 0.48;
comp_10=`  float2 c = (0.012 + 0.009 * f) * float2(sin(phase), cos(phase));
comp_11=`  float2 q = p - c;
comp_12=`  float oval = length(q * float2(1.0, 1.12));
comp_13=`  float radius = 0.079 + f * 0.090 + 0.012 * sin(phase + 0.7);
comp_14=`  float d = abs(oval - radius);
comp_15=`  float band = 1.0 - smoothstep(0.002, 0.009, d);
comp_16=`  float glow = 1.0 - smoothstep(0.006, 0.025, d);
comp_17=`  float3 ink = lerp(float3(0.32, 0.51, 0.60), float3(0.43, 0.32, 0.52), f / 5.0);
comp_18=`  accum = max(accum, base + ink * (0.50 * band + 0.17 * glow));
comp_19=`}
comp_20=`float point = 1.0 - smoothstep(0.005, 0.010, length(p));
comp_21=`ret = min(max(accum, float3(0.22, 0.44, 0.48) * point), float3(0.30, 0.47, 0.50));
comp_22=`}
)ocf";

inline constexpr char kRibbons[] = R"ocf([preset00]
MILKDROP_PRESET_VERSION=201
PSVERSION_WARP=0
PSVERSION_COMP=3
fDecay=0
warp=0
wave_a=0
comp_1=`shader_body
comp_2=`{
comp_3=`float2 p = uv - float2(0.5, 0.5);
comp_4=`p.x *= texsize.x / texsize.y;
comp_5=`float3 base = float3(0.022, 0.034, 0.055);
comp_6=`float3 accum = base;
comp_7=`for (int i = 0; i < 7; ++i) {
comp_8=`  float f = float(i);
comp_9=`  float phase = time * 0.23 + f * 0.57;
comp_10=`  float tilt = 0.29 + 0.12 * sin(time * 0.18);
comp_11=`  float2 q = float2(p.x + tilt * p.y, p.y);
comp_12=`  float center = (f - 3.0) * 0.109 + 0.074 * sin(4.0 * q.x + phase);
comp_13=`  float d = abs(q.y - center);
comp_14=`  float band = 1.0 - smoothstep(0.002, 0.008, d);
comp_15=`  float glow = 1.0 - smoothstep(0.007, 0.026, d);
comp_16=`  float3 ink = lerp(float3(0.16, 0.52, 0.57), float3(0.40, 0.29, 0.54), f / 6.0);
comp_17=`  accum = max(accum, base + ink * (0.50 * band + 0.17 * glow));
comp_18=`}
comp_19=`float point = 1.0 - smoothstep(0.005, 0.010, length(p));
comp_20=`ret = min(max(accum, float3(0.22, 0.44, 0.48) * point), float3(0.30, 0.47, 0.50));
comp_21=`}
)ocf";

inline const char* presetData(std::string_view id) {
  if (id == "square") return kSquare;
  if (id == "orbit") return kOrbit;
  if (id == "ribbons") return kRibbons;
  return nullptr;
}

inline constexpr double kPresetTransitionSeconds = 1.6;

}  // namespace ocf::labs

#endif  // OCF_LABS_PROJECTM_PRESETS_H
