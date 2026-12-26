// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "timeline.hpp"

namespace ocf {

inline std::optional<TimelineStream::OptionalMix> decode_timeline_mix(std::uint32_t flags) {
  const auto noise = flags & 0xfu, cue = (flags >> 4) & 0xfu;
  if (noise > 4 || cue > 2 || (flags >> 8)) return std::nullopt;
  return TimelineStream::OptionalMix{
      noise ? std::optional<NoiseKind>(static_cast<NoiseKind>(noise - 1)) : std::nullopt,
      static_cast<TimelineStream::TransitionCue>(cue), {}};
}


inline bool decode_interval_specs(TimelineStream::OptionalMix& mix,
    const ocf_interval_cue* input,std::size_t count,std::size_t blocks) {
  if((input==nullptr)!=(count==0) || count>blocks ||
      count>TimelineStream::block_limit) return false;
  for(std::size_t i=0;i<count;++i) {
    const auto& c=input[i];
    if((c.kind==3)!=(c.path!=nullptr) || (c.path && !*c.path)) return false;
    mix.intervals.push_back({c.block_index,c.period_frames,c.kind,c.gain,c.path?c.path:""});
  }
  return true;
}

inline std::unique_ptr<TimelineStream> open_timeline_mix(
    const ocf_timeline_block* blocks, std::size_t count, ma_result& result,
    const ocf_timeline_sweep* sweeps, std::size_t sweep_count,
    std::uint64_t stop, const ocf_timeline_c1* waking, bool offline = false,
    const ocf_timeline_c1_window* window = nullptr, std::size_t window_count = 1,
    std::optional<std::uint64_t> bed_transition_frames = std::nullopt,
    TimelineStream::OptionalMix mix = {std::nullopt, TimelineStream::TransitionCue::none, {}},
    std::uint64_t final_fade = 0, const ocf_timeline_join* joins = nullptr,
    std::size_t join_count = 0) {
  return TimelineStream::open(blocks, count, result, sweeps, sweep_count,
                              stop, waking, true, true, true, offline, window, window_count,
                              bed_transition_frames, mix, final_fade, joins, join_count);
}

// A finite offline render has no output device or underrun padding. Its
// master is chosen independently of the interactive speaker volume. This
// uses the same production timeline and frame-level mixer as playback.
template <typename Sink, typename Cancelled>
ma_result render_timeline_pcm(
    const ocf_timeline_block* blocks, std::size_t count,
    const ocf_timeline_sweep* sweeps, std::size_t sweep_count,
    std::uint64_t stop, std::uint64_t fade, const ocf_timeline_c1* waking,
    float master, Sink&& sink, Cancelled&& cancelled,
    const ocf_timeline_c1_window* window = nullptr, std::size_t window_count = 1,
    std::optional<std::uint64_t> bed_transition_frames = std::nullopt,
    TimelineStream::OptionalMix mix = {std::nullopt, TimelineStream::TransitionCue::none, {}},
    std::uint64_t final_fade = 0, const ocf_timeline_join* joins = nullptr,
    std::size_t join_count = 0) {
  try {
    if ((stop && stop > TimelineStream::frame_limit) || fade > stop ||
        !std::isfinite(master) || master < 0 || master > 1)
      return MA_INVALID_ARGS;
    if (cancelled()) return MA_CANCELLED;
    ma_result result = MA_ERROR;
    if(stop && fade) mix.interval_end=stop-fade;
    auto stream = open_timeline_mix(blocks, count, result, sweeps, sweep_count,
                                    stop, waking, true, window, window_count,
                                     bed_transition_frames, mix, final_fade, joins, join_count);
    if (!stream) return result;
    Mixer mix;
    mix.master(master, 0);
    mix.transport().start(stop ? stop : SessionClock::no_deadline, fade);
    std::array<Stereo, TimelineStream::batch> input{}, output{};
    const auto total = stream->length();
    std::uint64_t written = 0;
    while (written < total) {
      if (cancelled()) return MA_CANCELLED;
      const auto requested = static_cast<std::uint32_t>(
          std::min<std::uint64_t>(input.size(), total - written));
      const auto got = stream->read_offline(input.data(), requested);
      if (stream->error() != MA_SUCCESS) return stream->error();
      if (!got) return MA_INVALID_FILE;
      mix.render_mix(output.data(), got, input.data());
      result = sink(output.data(), got, written, total);
      if (result != MA_SUCCESS) return result;
      written += got;
    }
    return cancelled() ? MA_CANCELLED : MA_SUCCESS;
  } catch (const std::bad_alloc&) {
    return MA_OUT_OF_MEMORY;
  } catch (...) {
    return MA_ERROR;
  }
}

}  // namespace ocf
