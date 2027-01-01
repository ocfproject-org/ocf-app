// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "pcm_decoder.hpp"
#include "engine.h"
#include "pcm_queue.hpp"

#include <chrono>
#include <cmath>
#include <optional>
#include <memory>
#include <string>
#include <thread>
#include <unordered_map>
#include <utility>
#include <vector>

namespace ocf {

// One bounded mixed ring for a timeline. The decoder and all of its files and
// mixing work belong to the producer. Device-side read never waits or opens a
// file, and stage position is counted in the same frames as its PCM.
class TimelineStream {
 public:
  static constexpr std::uint32_t rate = 48000;
  static constexpr std::uint32_t batch = 512;
  static constexpr std::uint32_t join = 480;
  static constexpr std::uint64_t frame_limit = 86400ull * rate;
  static constexpr std::size_t block_limit = 64;
  static constexpr std::size_t voice_limit = 8;
  static constexpr std::uint64_t sweep_frames = 34ull * rate;
  static constexpr std::uint64_t sweep_before = 30ull * rate;
  static constexpr std::uint64_t blend_max = 3ull * rate / 2;
  static constexpr std::uint64_t minimum_requested_blend = rate / 4;
  static constexpr std::uint64_t maximum_requested_blend = 10ull * rate;
  // Unreachable by any finite source, even with an offset and two joins.
  static constexpr std::uint64_t continuous_length = 2 * (frame_limit + maximum_requested_blend);
  // Live and offline-export timelines share a fixed session-wide gain
  // budget. Only the final shared stereo overshoot guard uses sample peaks.
  static constexpr float live_mix_peak = 1.f;
  // The existing rain/ocean assets peak below .24. Quick Play's default
  // layer gain is .25; reserve the complete authored .06 peak bound.
  static constexpr float ambience_gain = .25f;
  static constexpr float ambience_sample_cap = Mixer::bundled_ambience_sample_cap;
  static constexpr std::uint64_t blend_min = rate / 8;
  static constexpr std::uint64_t taper_max = rate / 3;
  static constexpr std::uint64_t natural_fade = 4ull * rate;
  static constexpr std::uint64_t final_fade_max = 300ull * rate;
  static constexpr std::uint64_t waking_tail = 30ull * rate;

  enum class TransitionCue { none, chime, gong };
  struct IntervalSpec {
    std::uint32_t block_index;
    std::uint64_t period;
    std::uint32_t kind;
    float gain;
    std::string path;
  };
  struct IntervalCue : PeriodicInterval {
    std::uint64_t through=0;
  };
  static constexpr std::uint64_t min_period = 60ull*rate, max_period = 60*60ull*rate;
  static constexpr std::uint64_t max_interval_span = 8ull*rate;
  static constexpr float interval_peak = .15f;
#if defined(OCF_GUIDED_VISUAL_AUDIO)
  // Dedicated visual-practice gain state survives a seek's Plan reopen.
  // Ordinary timeline rendering never allocates this state or the lane queue.
  struct VisualGains {
    std::array<std::atomic<float>, 3> target;
    VisualGains(float bed, float voice, float ambience) : target{bed, voice, ambience} {}
  };
  struct VisualFrame { Stereo bed{}, voice{}, ambience{}; };
#endif
  struct OptionalMix {
    std::optional<NoiseKind> noise;
    TransitionCue cue;
    std::string ambience;
    std::vector<IntervalSpec> intervals;
#if defined(OCF_GUIDED_VISUAL_AUDIO)
    std::shared_ptr<VisualGains> visual_gains;
#endif
    std::optional<std::uint64_t> interval_end; // early audio timer fade starts here
    OptionalMix(std::optional<NoiseKind> noise=std::nullopt,TransitionCue cue=TransitionCue::none,std::string ambience={},
        std::vector<IntervalSpec> intervals={}) : noise(noise), cue(cue),
        ambience(std::move(ambience)),intervals(std::move(intervals)) {}
  };

  struct Plan;
  using PlanPtr = std::shared_ptr<const Plan>;
  PlanPtr plan() const noexcept { return plan_; }
  std::uint64_t length() const noexcept { return plan_->limit; }
  const std::vector<std::uint64_t>& transition_starts() const noexcept {
    return plan_->transition_starts;
  }

  static std::unique_ptr<TimelineStream> open(const ocf_timeline_block* input,
                                              std::size_t count,
                                              ma_result& result,
                                              const ocf_timeline_sweep* sweeps = nullptr,
                                              std::size_t sweep_count = 0,
                                              std::uint64_t stop = 0,
                                              const ocf_timeline_c1* waking = nullptr,
                                              bool blend_sweep_beds = false,
                                              bool soften_natural_end = false,
                                              bool live_timeline_mix = false,
                                              bool offline = false,
                                              const ocf_timeline_c1_window* windows = nullptr,
                                              std::size_t window_count = 1,
                                              std::optional<std::uint64_t> bed_transition_frames = std::nullopt,
                                              OptionalMix mix = {std::nullopt, TransitionCue::none, {}},
                                              std::uint64_t final_fade = 0,
                                              const ocf_timeline_join* joins = nullptr,
                                              std::size_t join_count = 0) {
    result = MA_INVALID_ARGS;
    if (!input || count == 0 || count > block_limit ||
        sweep_count >= count || (sweep_count && !sweeps) ||
        (mix.noise && !mix.ambience.empty())) return {};
#if defined(OCF_GUIDED_VISUAL_AUDIO)
    if (mix.visual_gains && (count != 1 || offline || sweep_count || waking || windows ||
        bed_transition_frames || joins || final_fade || stop || mix.noise ||
        mix.cue != TransitionCue::none || !mix.intervals.empty() ||
        input[0].voice_count > 1 || (input[0].bed && !input[0].bed_repeat) ||
        input[0].bed_offset || input[0].bed_window_start || input[0].bed_original_frames ||
        (input[0].voice_count && (!input[0].voices || input[0].voices[0].start_frame)) ||
        (!input[0].bed && !input[0].voice_count && mix.ambience.empty()))) return {};
    if (mix.visual_gains) for (const auto& gain : mix.visual_gains->target)
      if (!valid_gain(gain.load(std::memory_order_relaxed))) return {};
#endif
    if (bed_transition_frames &&
        (!live_timeline_mix || *bed_transition_frames < minimum_requested_blend ||
         *bed_transition_frames > maximum_requested_blend)) return {};
    if ((joins == nullptr) != (join_count == 0) ||
        (joins && (join_count != count - 1 || !live_timeline_mix))) return {};
    for (std::size_t i = 0; i < join_count; ++i) {
      const auto fade = joins[i].bed_transition_frames;
      if (joins[i].cue > 2 || (fade &&
          (fade < minimum_requested_blend || fade > maximum_requested_blend))) return {};
    }
    auto plan = std::make_shared<Plan>();
    plan->mix = mix;
    auto stream = std::unique_ptr<TimelineStream>(new TimelineStream(plan));
    std::uint64_t length = 0;
    for (std::size_t i = 0; i < count; ++i) {
      const auto& src = input[i];
      if (src.frames == 0 || src.frames > frame_limit - length ||
          src.bed_repeat > 1 || (!src.bed && src.bed_repeat) ||
          src.voice_count > voice_limit || (src.voice_count && !src.voices) ||
          !valid_gain(src.bed_gain) ||
          (!src.bed && (src.bed_offset || src.bed_window_start || src.bed_original_frames)) ||
          src.bed_offset >= frame_limit || src.bed_original_frames > frame_limit ||
          (src.bed_window_start &&
           (!src.bed_original_frames || src.bed_window_start >= src.bed_original_frames))) return {};
      length += src.frames;
      Block block{src.frames, src.bed ? src.bed : "", src.bed_gain,
                  src.bed_repeat != 0, {}, src.bed_offset, src.bed_window_start,
                  src.bed_original_frames};
      if (src.bed && block.bed.empty()) return {};
      for (std::size_t j = 0; j < src.voice_count; ++j) {
        const auto& voice = src.voices[j];
        if (!voice.path || !*voice.path || !valid_gain(voice.gain) ||
            voice.start_frame >= block.frames) return {};
        block.voices.push_back({voice.path, voice.start_frame, voice.gain});
      }
      plan->blocks.push_back(std::move(block));
    }
    std::uint64_t previous_end = 0;
    const auto limit = stop == 0 ? length : std::min(length, stop);
    plan->limit = limit;
    plan->live_mix = live_timeline_mix;
    if (final_fade && (final_fade < rate || final_fade > final_fade_max ||
                       final_fade > length || !live_timeline_mix)) return {};
    // An early timer stop preserves the original timer envelope. This
    // preference only applies to an uninterrupted natural end.
    plan->final_fade = stop == 0 ? final_fade : 0;
    plan->soft_ending = soften_natural_end && limit == length && !plan->final_fade;
    plan->joins.resize(count);
    for (std::size_t i = 0; i < sweep_count; ++i) {
      const auto& effect = sweeps[i];
      result = MA_INVALID_ARGS;
      if (!effect.path || !*effect.path || effect.start_frame < previous_end ||
          effect.start_frame > limit || sweep_frames > limit - effect.start_frame)
        return {};
      previous_end = effect.start_frame + sweep_frames;
      plan->sweeps.push_back({effect.path, effect.start_frame});
      auto decoder = stream->prepare_sweep(i, result);
      if (!decoder) return {};
    }
    result = MA_INVALID_ARGS;
    if ((waking && windows) || window_count > block_limit + 1 ||
        (!windows && window_count > 1)) return {};
    ocf_timeline_c1_window legacy{};
    if (waking) {
      if (waking->start_frame >= waking->last_word_frame ||
          waking->last_word_frame > limit ||
          waking_tail > limit - waking->last_word_frame) return {};
      legacy = {waking->start_frame, waking->last_word_frame + waking_tail};
      windows = &legacy;
      window_count = 1;
    }
    std::uint64_t prior_waking_end = 0;
    for (std::size_t i = 0; windows && i < window_count; ++i) {
      const auto& window = windows[i];
      if (window.start_frame < prior_waking_end ||
          window.start_frame >= window.end_frame || window.end_frame > limit)
        return {};
      for (const auto& sweep : plan->sweeps) {
        if (sweep.start < window.end_frame && window.start_frame < sweep.start + sweep_frames)
          return {};
      }
      plan->waking.push_back(window);
      prior_waking_end = window.end_frame;
    }
    if (plan->final_fade) {
      const auto start = limit - plan->final_fade;
      // Explicit waking signals and Focus sweeps must remain audible.
      for (const auto& window : plan->waking) if (window.end_frame > start) return {};
      for (const auto& sweep : plan->sweeps) if (sweep.start + sweep_frames > start) return {};
    }
    // Prepare each short user cue once per distinct source, outside audio
    // device callbacks. At most 32 MiB of decoded stereo cue PCM per plan.
    plan->intervals.resize(count);
    std::unordered_map<std::string,std::shared_ptr<const std::vector<Stereo>>> loaded;
    std::size_t cue_bytes=0;
    result=MA_INVALID_ARGS;
    if (mix.intervals.size()>count) return {};
    for (const auto& spec : mix.intervals) {
      if (spec.block_index>=count || spec.period<min_period || spec.period>max_period ||
          spec.kind<1 || spec.kind>3 || !valid_gain(spec.gain) ||
          (spec.kind==3)!=!spec.path.empty() ||
          plan->blocks[spec.block_index].bed.empty() ||
          plan->intervals[spec.block_index].kind) return {};
      auto& cue=plan->intervals[spec.block_index];
      cue.period=spec.period; cue.kind=spec.kind; cue.gain=spec.gain;
      std::uint64_t base=0;
      for(std::size_t k=0;k<spec.block_index;++k) base+=plan->blocks[k].frames;
      auto end=std::min(base+plan->blocks[spec.block_index].frames,limit);
      if(plan->final_fade) end=std::min(end,limit-plan->final_fade);
      if(mix.interval_end) end=std::min(end,*mix.interval_end);
      cue.through=end>base ? end-base : 0;
      if(spec.kind==3) {
        const auto found=loaded.find(spec.path);
        if(found!=loaded.end()) cue.samples=found->second;
        else {
          PcmDecoder decoder;
          const auto cfg=ma_decoder_config_init(ma_format_f32,2,rate);
          result=decoder.open(spec.path.c_str(),cfg);
          if(result!=MA_SUCCESS) return {};
          ma_uint64 span=0;
          result=decoder.length(&span);
          if(result!=MA_SUCCESS || !span || span>max_interval_span ||
              span*sizeof(Stereo)>32*1024*1024-cue_bytes) {result=MA_INVALID_FILE;return {};}
          auto samples=std::make_shared<std::vector<Stereo>>(span);
          ma_uint64 got=0;
          result=decoder.read(samples->data(),span,&got);
          if((result!=MA_SUCCESS && result!=MA_AT_END) || got!=span) {result=MA_INVALID_FILE;return {};}
          float peak=1.f;
          for(const auto& p:*samples) {
            if(!std::isfinite(p.left)||!std::isfinite(p.right)) {result=MA_INVALID_FILE;return {};}
            peak=std::max({peak,std::abs(p.left),std::abs(p.right)});
          }
          if(peak>1.f) for(auto& p:*samples) {p.left/=peak;p.right/=peak;}
          cue_bytes+=span*sizeof(Stereo);
          cue.samples=samples;
          loaded.emplace(spec.path,samples);
        }
        cue.span=cue.samples->size();
      } else cue.span=cue_span(spec.kind==2?TransitionCue::gong:TransitionCue::chime);
      result=MA_INVALID_ARGS;
      if(cue.period+cue.span<=cue.through && cue.gain>0)
        plan->interval_reserve=std::max(plan->interval_reserve,interval_peak*cue.gain);
    }
    // Validate each source initially. Each seek still reopens and checks
    // the target and next block, without rereading all the earlier audio.
    for (auto& block : plan->blocks) {
      auto checked = stream->prepare(block, result);
      if (!checked) return {};
      if (checked->bed) block.bed_length = checked->bed->length;
    }
    {
      auto where = std::uint64_t{0};
      for (std::size_t i = 0; i + 1 < count; ++i) {
        const auto& from = plan->blocks[i];
        const auto& to = plan->blocks[i+1];
        where += from.frames;
        if (from.bed.empty() || to.bed.empty()) continue;
        const bool continuous = from.bed_length == continuous_length && from.bed == to.bed &&
            !from.bed_offset && !to.bed_offset;
        if (!continuous && !live_timeline_mix &&
            (!blend_sweep_beds || std::none_of(plan->sweeps.begin(), plan->sweeps.end(),
                [where](const Sweep& effect) {
                  return effect.start + sweep_before == where;
                }))) continue;
        const auto out_len = from.bed_length;
        const auto in_len = to.bed_length;
        auto& blend = plan->joins[i];
        const auto previous_advance = i ? plan->joins[i-1].advance : 0;
        const auto out_end = from.bed_offset + previous_advance + from.frames;
        const auto loops = can_extend_loop(from, out_len);
        // Don't fill a gap where a non-looping bed finished before its block.
        if (live_timeline_mix && !loops && out_end > out_len) continue;
        blend.enabled = true;
        const auto out_phase = loops ? out_end % out_len : 0;
        const auto out_room = loops ?
            (live_timeline_mix && out_phase < join ? 0 : out_len - out_phase) :
            out_end < out_len ? out_len - out_end : 0;
        const auto in_room = in_len - to.bed_offset;
        // The preference is a ceiling; don't extend or move either block,
        // overlap another join, or read past the included audio window.
        const auto preferred = joins ? (joins[i].bed_transition_frames
            ? joins[i].bed_transition_frames : blend_max)
            : bed_transition_frames.value_or(blend_max);
        const auto time = std::min({preferred, from.frames / 4, to.frames / 4});
        if (continuous) {
          // Adjacent sections of the same live bed share one oscillator and
          // noise state. Keep the accumulated position for a seek into this
          // run. Only gain changes need the usual transition envelope.
          blend.continuous = true;
          blend.advance = out_end;
          blend.overlap = time;
          continue;
        }
        const auto overlap = std::min({time, out_room, in_room});
        if (!live_timeline_mix) {
          const auto legacy_room = loops ? 3ull * rate / 4 : out_room;
          const auto classic = std::min<std::uint64_t>({3ull * rate / 4,
              legacy_room, can_extend_loop(to, in_len) ? 3ull * rate / 4 : in_room, to.frames});
          if (classic >= blend_min) {
            blend.overlap = classic;
            blend.loop_out = loops;
          }
        } else if (overlap >= std::min<std::uint64_t>(time, rate / 2) && overlap != 0) {
          // Prefer true outgoing continuation where enough remains in the
          // current cycle. The incoming bed then starts at its exact offset.
          blend.overlap = overlap;
          blend.loop_out = loops;
        } else {
          // At a hard end or wrap, bring the new bed in before the boundary
          // rather than fading both sides to zero at the same instant.
          const auto early = std::min(time, in_room / 2);
          if (early < join) continue;
          blend.early = early;
          if (to.bed_offset >= early) {
            blend.pre_start = to.bed_offset - early;
          } else {
            blend.pre_start = to.bed_offset;
            blend.advance = early;
          }
        }
      }
    }
    std::uint64_t boundary = 0;
    for (std::size_t i = 0; i + 1 < count; ++i) {
      boundary += plan->blocks[i].frames;
      const auto onset = boundary - plan->joins[i].early;
      if (onset > 0 && onset < limit) {
        plan->transition_starts.push_back(onset);
        const auto cue = joins ? static_cast<TransitionCue>(joins[i].cue) : mix.cue;
        plan->transition_cues.push_back(cue);
        plan->has_transition_sounds |= cue != TransitionCue::none;
      }
    }
    if (plan->final_fade && plan->has_transition_sounds) {
      const auto start = limit - plan->final_fade;
      for (std::size_t i = 0; i < plan->transition_starts.size(); ++i) {
        const auto cue = plan->transition_cues[i];
        if (cue != TransitionCue::none &&
            plan->transition_starts[i] + cue_span(cue) > start) return {};
      }
    }
    if (live_timeline_mix)
      plan->live_scale = stream->session_gain_budget(plan->cue_scale);
    return start_at(std::move(stream), 0, result, offline);
  }

  static std::unique_ptr<TimelineStream> reopen(PlanPtr plan,
                                                std::uint64_t frame,
                                                ma_result& result) {
    if (!plan || frame >= plan->limit) {
      result = MA_OUT_OF_RANGE;
      return {};
    }
    return start_at(std::unique_ptr<TimelineStream>(
        new TimelineStream(std::move(plan))), frame, result);
  }

  ~TimelineStream() {
    stopping_.store(true, std::memory_order_release);
    if (worker_.joinable()) worker_.join();
  }

  std::uint32_t read(Stereo* output, std::uint32_t count) noexcept {
#if defined(OCF_GUIDED_VISUAL_AUDIO)
    const auto received = visual_queue_ ? read_visual(output, count) : queue_.pop(output, count);
#else
    const auto received = queue_.pop(output, count);
#endif
    std::fill(output + received, output + count, Stereo{});
    if (received != count && !finished())
      underruns_.fetch_add(1, std::memory_order_relaxed);
    return received;
  }

  // Only for an explicitly opened offline stream, on its caller's worker
  // thread. Device playback can never execute this producer path.
  std::uint32_t read_offline(Stereo* output, std::uint32_t count) {
    if (!offline_ || !output || count == 0) return 0;
    if (!queue_.readable() && !finished()) produce_once();
    return queue_.pop(output, count);
  }

#if defined(OCF_GUIDED_VISUAL_AUDIO)
  bool is_visual_mix() const noexcept { return visual_queue_ != nullptr; }
  bool set_visual_gain(unsigned lane, float gain) noexcept {
    if (!plan_->mix.visual_gains || lane >= 3 || !valid_gain(gain)) return false;
    plan_->mix.visual_gains->target[lane].store(gain, std::memory_order_relaxed);
    return true;
  }
#endif
  bool drained() const noexcept { return finished() && readable() == 0; }
  ma_result error() const noexcept { return error_.load(std::memory_order_acquire); }
  std::uint32_t underruns() const noexcept {
    return underruns_.load(std::memory_order_relaxed);
  }

 private:
  struct Sweep {
    std::string path;
    std::uint64_t start;
  };
  struct Voice {
    std::string path;
    std::uint64_t start;
    float gain;
  };
  struct Block {
    std::uint64_t frames;
    std::string bed;
    float gain;
    bool repeat;
    std::vector<Voice> voices;
    std::uint64_t bed_offset, window_start, original_frames;
    std::uint64_t bed_length = 0; // A continuous bed can also appear as a finite voice.
  };

  struct BedJoin {
    bool enabled = false;
    bool loop_out = false;
    bool continuous = false;
    std::uint64_t overlap = 0, early = 0, pre_start = 0, advance = 0;
  };

  static bool can_extend_loop(const Block& block, std::uint64_t length) noexcept {
    return block.repeat && (!block.original_frames ||
        (block.window_start == 0 && block.original_frames == length));
  }

 public:
  struct Plan {
   private:
    friend class TimelineStream;
    std::vector<Block> blocks;
    std::vector<Sweep> sweeps;
    std::vector<BedJoin> joins;
    std::vector<ocf_timeline_c1_window> waking;
    std::uint64_t limit = 0;
    std::uint64_t final_fade = 0;
    bool soft_ending = false;
    bool live_mix = false;
    float live_scale = 1.f;
    float cue_scale = 1.f; // Only bounds unusually dense overlapping transition cues.
    OptionalMix mix{std::nullopt, TransitionCue::none, {}};
    std::vector<std::uint64_t> transition_starts;
    std::vector<TransitionCue> transition_cues;
    bool has_transition_sounds = false;
    std::vector<IntervalCue> intervals;
    float interval_reserve=0;
  };

 private:
  explicit TimelineStream(PlanPtr plan) : plan_(std::move(plan)) {
#if defined(OCF_GUIDED_VISUAL_AUDIO)
    if (plan_->mix.visual_gains) {
      visual_queue_ = std::make_unique<PcmQueue<32768, VisualFrame>>();
      for (unsigned i = 0; i < 3; ++i)
        visual_gain_[i] = plan_->mix.visual_gains->target[i].load(std::memory_order_relaxed);
    }
#endif
  }
  std::uint32_t readable() const noexcept {
#if defined(OCF_GUIDED_VISUAL_AUDIO)
    if (visual_queue_) return visual_queue_->readable();
#endif
    return queue_.readable();
  }
  std::uint32_t write_space() const noexcept {
#if defined(OCF_GUIDED_VISUAL_AUDIO)
    if (visual_queue_) return visual_queue_->write_space();
#endif
    return queue_.write_space();
  }

  static std::unique_ptr<TimelineStream> start_at(
      std::unique_ptr<TimelineStream> p, std::uint64_t frame, ma_result& result, bool offline = false) {
    p->offline_ = offline;
    p->global_frame_ = frame;
    p->opened_at_ = frame;
    if (p->plan_->mix.noise) {
      const auto color = *p->plan_->mix.noise;
      const auto warm = color == NoiseKind::white ? 0 : std::min<std::uint64_t>(frame, 16384);
      p->noise_left_.skip_white(frame - warm);
      p->noise_right_.skip_white(frame - warm);
      for (std::uint64_t i = 0; i < warm; ++i) {
        p->noise_left_.sample(color);
        p->noise_right_.sample(color);
      }
    }
    if (!p->plan_->mix.ambience.empty()) {
      p->ambience_ = std::make_unique<Decoder>();
      result = p->ambience_->open(p->plan_->mix.ambience, p->lengths_);
      if (result != MA_SUCCESS) return {};
      ma_uint32 input_rate = 0, channels = 0;
      result = p->ambience_->source.input_format(&channels, &input_rate);
      if (result != MA_SUCCESS) return {};
      // Bundled field recordings may be genuinely mono; Decoder already
      // maps the source into the stereo output without synthetic spatialization.
      if (
#if defined(OCF_GUIDED_VISUAL_AUDIO)
          !p->visual_queue_ &&
#endif
          (input_rate != rate || (channels != 1 && channels != 2))) {
        result = MA_FORMAT_NOT_SUPPORTED;
        return {};
      }
      result = p->ambience_->position(frame % p->ambience_->length);
      if (result != MA_SUCCESS) return {};
    }
    p->frame_ = frame;
    while (p->frame_ >= p->plan_->blocks[p->index_].frames) {
      p->frame_ -= p->plan_->blocks[p->index_++].frames;
    }
    p->active_ = p->prepare(p->plan_->blocks[p->index_], result, p->frame_,
        p->index_ ? p->plan_->joins[p->index_-1].advance : 0);
    if (!p->active_ || !p->prepare_next(result) ||
        !p->prepare_blend(result)) return {};
    const auto& sweeps = p->plan_->sweeps;
    while (p->sweep_index_ < sweeps.size() &&
           sweeps[p->sweep_index_].start + sweep_frames <= frame) {
      ++p->sweep_index_;
    }
    if (p->sweep_index_ < sweeps.size()) {
      p->sweep_ = p->prepare_sweep(p->sweep_index_, result);
      if (!p->sweep_) return {};
      const auto start = sweeps[p->sweep_index_].start;
      result = p->sweep_->position(frame > start ? frame - start : 0);
      if (result != MA_SUCCESS) return {};
    }
    while (p->readable() < 12 * batch && !p->finished())
      p->produce_once();
    result = p->error();
    if (result != MA_SUCCESS || !p->readable()) {
      if (result == MA_SUCCESS) result = MA_INVALID_FILE;
      return {};
    }
    if (offline) return p;
    try {
      p->worker_ = std::thread([stream = p.get()] { stream->run(); });
    } catch (...) {
      result = MA_OUT_OF_MEMORY;
      return {};
    }
    return p;
  }

  struct Decoder {
    PcmDecoder source;
    std::uint64_t length = 0, at = 0, window_start = 0, original_frames = 0;

    ma_result open(const std::string& path,
                   std::unordered_map<std::string, std::uint64_t>& lengths,
                   std::uint64_t hold = 0) {
      const auto config = ma_decoder_config_init(ma_format_f32, 2, rate);
      auto code = source.open(path.c_str(), config, hold);
      if (code != MA_SUCCESS) return code;
      const auto cached = lengths.find(path);
      if (!source.generated() && cached != lengths.end()) {
        length = cached->second;
        return MA_SUCCESS;
      }
      ma_uint64 probed = 0;
      code = source.length(&probed);
      if (code != MA_SUCCESS) return code;
      if (source.generated() && !probed) {
        // The session clock, including any offset and join continuation,
        // bounds the read. Never wrap or fade at the one-shot hold.
        length = continuous_length;
        return MA_SUCCESS;
      }
      if (probed == 0 || probed > frame_limit) return MA_INVALID_FILE;
      length = probed;
      lengths.emplace(path, length);
      return MA_SUCCESS;
    }

    ma_result position(std::uint64_t offset) {
      if (offset == length) { at = length; return MA_SUCCESS; }
      if (offset == 0) return MA_SUCCESS;
      const auto code = source.seek(offset);
      if (code == MA_SUCCESS) at = offset;
      return code;
    }

    ma_result mix(Stereo* dest, std::uint32_t count, float gain, bool loop,
                  std::array<float, batch * 2>& scratch, bool authored = false,
                  bool continuous_ambience = false) noexcept {
      for (std::uint32_t i = 0; i < count;) {
        if (at == length) {
          if (!loop) return MA_SUCCESS;
          const auto seek = source.seek(0);
          if (seek != MA_SUCCESS) return seek;
          at = 0;
        }
        const auto requested = static_cast<std::uint32_t>(
            std::min<std::uint64_t>(count - i, length - at));
        ma_uint64 got = 0;
        const auto status = source.read(scratch.data(), requested, &got);
        if (status != MA_SUCCESS && status != MA_AT_END) return status;
        // The reported duration of a resampled file can differ by one frame;
        // preserve that gap rather than shifting the next cue/block.
        if (got != requested && (requested - got > 1 || at + requested != length))
          return MA_INVALID_FILE;
        for (std::uint32_t j = 0; j < got; ++j) {
          const auto fraction = (authored || continuous_ambience) ? 1.f : original_frames
              ? edge(window_start + at + j, original_frames) : edge(at + j, length);
          const float cap = continuous_ambience ? ambience_sample_cap : authored ? .10f : 1.f;
          dest[i + j].left += std::clamp(safe(scratch[2*j]), -cap, cap) * gain * fraction;
          dest[i + j].right += std::clamp(safe(scratch[2*j+1]), -cap, cap) * gain * fraction;
        }
        at += requested;
        i += requested;
      }
      return MA_SUCCESS;
    }
  };

  struct Prepared {
    std::unique_ptr<Decoder> bed;
    std::vector<std::unique_ptr<Decoder>> voices;
    float headroom = Mixer::lane_headroom;
  };

  static float safe(float x) noexcept {
    return std::isfinite(x) ? std::clamp(x, -1.f, 1.f) : 0.f;
  }

  static float edge(std::uint64_t at, std::uint64_t length) noexcept {
    const auto span = std::max<std::uint64_t>(1, std::min<std::uint64_t>(join, length / 2));
    return static_cast<float>(std::min({at, length - 1 - at, span})) /
        static_cast<float>(span);
  }

  static bool valid_gain(float g) noexcept {
    return std::isfinite(g) && g >= 0.f && g <= 1.f;
  }

  std::unique_ptr<Prepared> prepare(const Block& block, ma_result& result,
                                    std::uint64_t frame = 0, std::uint64_t advance = 0,
                                    bool reuse_bed = false) {
    auto p = std::make_unique<Prepared>();
    if (!block.bed.empty() && !reuse_bed) {
      p->bed = std::make_unique<Decoder>();
      result = p->bed->open(block.bed, lengths_);
      if (result != MA_SUCCESS) return {};
      if (block.bed_offset >= p->bed->length ||
          (block.original_frames &&
           (block.window_start >= block.original_frames ||
            p->bed->length > block.original_frames - block.window_start ||
            (block.repeat &&
             block.frames > p->bed->length - block.bed_offset) ||
            (!block.repeat &&
             block.frames > p->bed->length - block.bed_offset &&
             p->bed->length < block.original_frames - block.window_start)))) {
        result = MA_OUT_OF_RANGE;
        return {};
      }
      if (block.original_frames) {
        ma_uint32 rate_in = 0;
        const auto status = p->bed->source.input_format(nullptr, &rate_in);
        if (status != MA_SUCCESS || rate_in != rate) {
          result = MA_FORMAT_NOT_SUPPORTED;
          return {};
        }
      }
      p->bed->window_start = block.window_start;
      p->bed->original_frames = block.original_frames;
      const auto position = block.bed_offset + advance + frame;
      result = p->bed->position(block.repeat ? position % p->bed->length :
                                             std::min(position, p->bed->length));
      if (result != MA_SUCCESS) return {};
    }
    for (const auto& voice : block.voices) {
      auto d = std::make_unique<Decoder>();
      result = d->open(voice.path, lengths_, PcmDecoder::single_pass);
      if (result != MA_SUCCESS) return {};
      if (d->length > block.frames - voice.start) {
        result = MA_OUT_OF_RANGE;
        return {};
      }
      if (frame > voice.start) {
        result = d->position(std::min(frame - voice.start, d->length));
        if (result != MA_SUCCESS) return {};
      }
      p->voices.push_back(std::move(d));
    }
    p->headroom = headroom(block);
    result = MA_SUCCESS;
    return p;
  }

  std::unique_ptr<Decoder> prepare_sweep(std::size_t i, ma_result& result) {
    auto d = std::make_unique<Decoder>();
    result = d->open(plan_->sweeps[i].path, lengths_);
    if (result != MA_SUCCESS) return {};
    ma_uint32 input_rate = 0, channels = 0;
    result = d->source.input_format(&channels, &input_rate);
    if (result != MA_SUCCESS) return {};
    if (d->length != sweep_frames || input_rate != rate || channels != 2) {
      result = MA_FORMAT_NOT_SUPPORTED;
      return {};
    }
    return d;
  }

  ma_result mix_sweep(std::uint32_t count) {
    while (sweep_) {
      const auto start = plan_->sweeps[sweep_index_].start;
      if (start >= global_frame_ + count) break;
      const auto end = start + sweep_frames;
      const auto first = std::max(start, global_frame_);
      const auto last = std::min(end, global_frame_ + count);
      const auto code = sweep_->mix(buffer_.data() + first - global_frame_,
          static_cast<std::uint32_t>(last - first), 1.f, false, raw_, true);
      if (code != MA_SUCCESS) return code;
      if (last < end) break;
      if (++sweep_index_ == plan_->sweeps.size()) {
        sweep_.reset();
      } else {
        ma_result next_code{};
        sweep_ = prepare_sweep(sweep_index_, next_code);
        if (!sweep_) return next_code;
      }
    }
    return MA_SUCCESS;
  }

  void mix_waking(std::uint32_t count) noexcept {
    const auto& windows = plan_->waking;
    // The plan is immutable across seeks. Look up by absolute session frame
    // instead of carrying a mutable cue cursor between buffers.
    const auto first_window = std::upper_bound(windows.begin(), windows.end(), global_frame_,
        [](std::uint64_t frame, const ocf_timeline_c1_window& window) {
          return frame < window.end_frame;
        });
    for (auto it = first_window; it != windows.end() && it->start_frame < global_frame_ + count; ++it)
      mix_waking_window(it->start_frame, it->end_frame, count);
  }

  void mix_waking_window(std::uint64_t start, std::uint64_t end, std::uint32_t count) noexcept {
    const auto first = std::max(start, global_frame_);
    const auto last = std::min(end, global_frame_ + count);
    // Pinned upstream OCF-C1-WAKING-CLOSER-001, v1.0.0.
    // Integral frequencies recur on the same phase each second.
    constexpr double pi = 3.14159265358979323846;
    constexpr double omega = 2 * pi / rate;
    const double amplitude = std::pow(10., -34. / 20.) * std::sqrt(2. / 3.);
    // Short custom windows still have a smooth beginning and end. The
    // established 4/8 second ramps are unchanged for longer/legacy windows.
    const auto duration = end - start;
    const auto rise_frames = std::max<std::uint64_t>(1, std::min<std::uint64_t>(4ull * rate, duration / 3));
    const auto fall_frames = std::max<std::uint64_t>(1, std::min<std::uint64_t>(8ull * rate, duration / 2));
    for (auto frame = first; frame < last; ++frame) {
      const auto phase = frame - start;
      const double rise = static_cast<double>(phase) / rise_frames;
      const double fall = static_cast<double>(end - 1 - frame) / fall_frames;
      const double wave = std::sin(pi * .5 * std::min({1., rise, fall}));
      const double gain = amplitude * wave * wave;
      const double t = omega * static_cast<double>(phase % rate);
      auto& sample = buffer_[frame - global_frame_];
      sample.left += static_cast<float>(gain *
          (std::sin(483 * t) + std::sin(608 * t) + std::sin(632 * t)));
      sample.right += static_cast<float>(gain *
          (std::sin(467 * t) + std::sin(592 * t) + std::sin(568 * t)));
    }
  }

  bool prepare_next(ma_result& result) {
    next_.reset();
    if (index_ + 1 == plan_->blocks.size()) return true;
    const auto& join = plan_->joins[index_];
    next_ = prepare(plan_->blocks[index_ + 1], result, 0, join.advance, join.continuous);
    return bool(next_);
  }

  // Decode the outgoing continuation off the device thread. Do not shift
  // the next bed's offset, replay a voice, or invent a loop at a hard end.
  bool prepare_blend(ma_result& result, std::unique_ptr<Decoder> continuation = {}) {
    outgoing_.reset();
    incoming_.reset();
    const auto& leave = plan_->joins[index_];
    if (leave.early) {
      const auto begin = plan_->blocks[index_].frames - leave.early;
      const auto& next = plan_->blocks[index_+1];
      incoming_ = std::make_unique<Decoder>();
      result = incoming_->open(next.bed, lengths_);
      if (result != MA_SUCCESS) return false;
      incoming_->window_start = next.window_start;
      incoming_->original_frames = next.original_frames;
      result = incoming_->position(leave.pre_start + (frame_ > begin ? frame_ - begin : 0));
      if (result != MA_SUCCESS) return false;
    }
    if (!index_) return true;
    const auto& join = plan_->joins[index_ - 1];
    if (join.continuous || frame_ >= join.overlap) return true;
    if (continuation && continuation->source.generated()) {
      // Carry the exact live oscillator/noise state through a join. A seek
      // into the overlap still prepares the outgoing source independently.
      outgoing_ = std::move(continuation);
      return true;
    }
    const auto& previous = plan_->blocks[index_ - 1];
    auto ready = std::make_unique<Decoder>();
    result = ready->open(previous.bed, lengths_);
    if (result != MA_SUCCESS) return false;
    ready->window_start = previous.window_start;
    ready->original_frames = previous.original_frames;
    const auto advance = index_ > 1 ? plan_->joins[index_-2].advance : 0;
    const auto offset = previous.bed_offset + advance + previous.frames + frame_;
    result = ready->position(join.loop_out ? offset % ready->length : offset);
    if (result != MA_SUCCESS) return false;
    outgoing_ = std::move(ready);
    return true;
  }

  static float smooth(std::uint64_t at, std::uint64_t length) noexcept {
    const auto x = static_cast<float>(std::min(at, length)) / length;
    return x*x*(3.f - 2.f*x);
  }

  static constexpr std::uint64_t cue_span(TransitionCue cue) noexcept {
    return cue == TransitionCue::gong ? 7ull * rate / 10 :
           cue == TransitionCue::chime ? 38ull * rate / 100 : 0;
  }

  // Compute one bound for the complete session from validated source
  // lengths and planned joins. No automatic gain changes at block, voice
  // or signal boundaries, and the same plan is retained across a seek.
  float session_gain_budget(float& cue_scale) const {
    std::vector<std::pair<std::uint64_t, double>> events;
    auto add = [&](std::uint64_t start, std::uint64_t end, float gain) {
      end = std::min(end, plan_->limit);
      if (gain == 0 || start >= end) return;
      events.emplace_back(start, static_cast<double>(gain));
      events.emplace_back(end, -static_cast<double>(gain));
    };
    auto bed_available = [&](std::size_t i) -> std::uint64_t {
      const auto& block = plan_->blocks[i];
      if (block.bed.empty()) return 0;
      const auto advance = i ? plan_->joins[i - 1].advance : 0;
      const auto length = block.bed_length;
      const auto room = block.bed_offset + advance >= length
          ? 0 : length - block.bed_offset - advance;
      return block.repeat ? block.frames : std::min(block.frames, room);
    };
    std::uint64_t base = 0;
    for (std::size_t i = 0; i < plan_->blocks.size() && base < plan_->limit; ++i) {
      const auto& block = plan_->blocks[i];
      const auto available = bed_available(i);
      add(base, base + available, block.gain);
      for (const auto& voice : block.voices)
        add(base + voice.start, base + voice.start + lengths_.at(voice.path), voice.gain);
      base += block.frames;
      if (i + 1 < plan_->blocks.size()) {
        const auto& join = plan_->joins[i];
        const auto& next = plan_->blocks[i + 1];
        // shaped_bed and the matching continuation use complementary
        // smooth envelopes. Where the base bed is available throughout
        // the join, the combined bound is max(old, new), not their sum.
        // If the base bed might end earlier, retain the full extra bound.
        if (join.overlap) {
          const auto excess = bed_available(i + 1) >= join.overlap ?
              std::max(0.f, block.gain - next.gain) : block.gain;
          add(base, base + join.overlap, excess);
        }
        if (join.early) {
          const auto excess = available == block.frames ?
              std::max(0.f, next.gain - block.gain) : next.gain;
          add(base - join.early, base, excess);
        }
      }
    }
    std::sort(events.begin(), events.end());
    double active = 0., maximum = 0.;
    for (std::size_t i = 0; i < events.size();) {
      const auto frame = events[i].first;
      do {
        active += events[i++].second;
      } while (i < events.size() && events[i].first == frame);
      maximum = std::max(maximum, active);
    }
    // Authored sweeps are sample-capped at .10, and cannot overlap C1
    // (three sinusoids, each at -34 dB times sqrt(2/3), < .05 total).
    // Noise and a transition cue may overlap them. Reserve their entire
    // known peak bound without attenuating these authored additions.
    double reserve = !plan_->sweeps.empty() ? .10 :
                     !plan_->waking.empty() ? .05 : 0.;
    reserve += plan_->interval_reserve;
    if (plan_->mix.noise) reserve += .055;
    if (!plan_->mix.ambience.empty()) reserve += ambience_gain * ambience_sample_cap;
    if (plan_->has_transition_sounds) {
      // Exact overlap count for varying cue spans. At equal starts/ends an
      // ending cue is not active in the next sample interval.
      std::vector<std::pair<std::uint64_t, int>> cue_events;
      const auto& starts = plan_->transition_starts;
      for (std::size_t i = 0; i < starts.size(); ++i) {
        const auto span = cue_span(plan_->transition_cues[i]);
        if (!span) continue;
        cue_events.emplace_back(starts[i], 1);
        cue_events.emplace_back(starts[i] + span, -1);
      }
      std::sort(cue_events.begin(), cue_events.end());
      int active_cues = 0, concurrent = 0;
      for (const auto& event : cue_events) {
        active_cues += event.second;
        concurrent = std::max(concurrent, active_cues);
      }
      const auto cue_bound = concurrent * .055 * 1.25;
      // Ordinary isolated cues keep their authored level. Extremely short
      // blocks can stack many cues; bound that group once for the session,
      // not from sample peaks, rather than squashing other audio dynamically.
      if (cue_bound > .25) cue_scale = static_cast<float>(.25 / cue_bound);
      reserve += cue_bound * cue_scale;
    }
    return maximum > 0 ?
        static_cast<float>(std::min(1., (1. - reserve) / maximum)) : 1.f;
  }

  float headroom(const Block& b) const noexcept {
    if (plan_->live_mix) return plan_->live_scale;
    auto gain = b.bed.empty() ? 0.f : b.gain;
    for (const auto& voice : b.voices) gain += voice.gain;
    return std::min(Mixer::lane_headroom, .9f / std::max(1.f, gain));
  }

  float shaped_bed(const Block& b, const BedJoin& enter,
                   const BedJoin& leave, std::uint64_t at) const noexcept {
    const auto ordinary = std::max<std::uint64_t>(1,
        std::min<std::uint64_t>(join, b.frames / 2));
    const auto fallback = std::max<std::uint64_t>(1,
        std::min<std::uint64_t>(taper_max, b.frames / 2));
    const auto remaining = b.frames - 1 - at;
    const auto from = !enter.enabled
        ? static_cast<float>(std::min(at, ordinary))/ordinary
        : enter.continuous || enter.early ? 1.f : smooth(at, enter.overlap ? enter.overlap : fallback);
    const auto to = !leave.enabled
        ? static_cast<float>(std::min(remaining, ordinary))/ordinary
        : leave.continuous || leave.overlap ? 1.f : smooth(remaining, leave.early ? leave.early : fallback);
    return std::min(from, to);
  }

  bool finished() const noexcept { return done_.load(std::memory_order_acquire); }
  void finish(ma_result code) noexcept {
    error_.store(code, std::memory_order_release);
    done_.store(true, std::memory_order_release);
  }

  void mix_interval(std::uint32_t count) noexcept {
    const auto& cue=plan_->intervals[index_];
    if(!cue.kind || !cue.gain || cue.through<cue.period+cue.span) return;
    auto onset=frame_/cue.period*cue.period;
    if(!onset) onset=cue.period;
    const auto base=global_frame_-frame_;
    const auto until=frame_+count;
    for(;onset<until && onset+cue.span<=cue.through;onset+=cue.period) {
      if(base+onset<opened_at_ || onset+cue.span<=frame_) continue;
      const auto start=base+onset, end=start+cue.span;
      // Purpose reminder is independent of official waking/sweep signals.
      bool overlap=false;
      for(const auto& w:plan_->waking)
        overlap |= start<w.end_frame && w.start_frame<end;
      for(const auto& sweep:plan_->sweeps)
        overlap |= start<sweep.start+sweep_frames && sweep.start<end;
      for(std::size_t i=0;i<plan_->transition_starts.size();++i) {
        const auto span=cue_span(plan_->transition_cues[i]);
        const auto at=plan_->transition_starts[i];
        overlap |= span && start<at+span && at<end;
      }
      if(overlap) continue;
      for(auto f=std::max(frame_,onset);f<std::min(until,onset+cue.span);++f) {
        const auto value=cue.sample(f-onset);
        buffer_[f-frame_].left+=value.left;
        buffer_[f-frame_].right+=value.right;
      }
    }
  }

  ma_result mix_optional(std::uint32_t count) noexcept {
    const auto& mix = plan_->mix;
    if (!mix.noise && !ambience_ && !plan_->has_transition_sounds) return MA_SUCCESS;
    if (ambience_) {
      // One session-wide decoder, not restarted at blocks. Existing circular
      // ambience assets need no loop-edge taper; only the timeline edges fade.
      std::fill_n(bed_mix_.data(), count, Stereo{});
      const auto code = ambience_->mix(bed_mix_.data(), count, ambience_gain,
                                      true, raw_, false, true);
      if (code != MA_SUCCESS) return code;
      for (std::uint32_t j = 0; j < count; ++j) {
        const auto frame = global_frame_ + j;
        const auto edge = std::min({1.f, frame / (rate * .15f),
            (plan_->limit - std::min(frame, plan_->limit)) / (rate * .15f)});
        buffer_[j].left += edge * bed_mix_[j].left;
        buffer_[j].right += edge * bed_mix_[j].right;
      }
    }
    if (mix.noise) {
      for (std::uint32_t j = 0; j < count; ++j) {
        const auto frame = global_frame_ + j;
        const auto edge = std::min({1.f, frame / (rate * .15f),
            (plan_->limit - std::min(frame, plan_->limit)) / (rate * .15f)});
        const auto sample = sample_stereo_noise(noise_left_, noise_right_, *mix.noise, frame);
        buffer_[j].left += .055f * edge * sample.left;
        buffer_[j].right += .055f * edge * sample.right;
      }
    }
    if (plan_->has_transition_sounds) {
      constexpr auto longest = cue_span(TransitionCue::gong);
      const auto earliest = global_frame_ > longest ? global_frame_ - longest : 0;
      const auto& starts = plan_->transition_starts;
      auto cue = std::lower_bound(starts.begin(), starts.end(), std::max(opened_at_, earliest));
      const auto end = global_frame_ + count;
      for (; cue != starts.end() && *cue < end; ++cue) {
        const auto kind = plan_->transition_cues[cue - starts.begin()];
        const auto span = cue_span(kind);
        if (!span) continue;
        const bool gong = kind == TransitionCue::gong;
        for (auto f = std::max(global_frame_, *cue);
             f < std::min({end, *cue + span, plan_->limit}); ++f) {
          const auto x = f - *cue;
          const auto t = static_cast<float>(x) / rate;
          constexpr float tau = 6.28318530718f;
          const auto fundamental = gong ? 237.f : 523.25f;
          const auto env = std::min(1.f, t / .016f) *
              (1.f - static_cast<float>(x) / span) * std::exp(-7.f * t);
          const auto wave = std::sin(tau * fundamental * t) +
              .25f * std::sin(tau * fundamental * (gong ? 2.71f : 2.f) * t);
          const auto sample = wave * env * .055f * plan_->cue_scale;
          buffer_[f-global_frame_].left += sample;
          buffer_[f-global_frame_].right += sample;
        }
      }
    }
    if (!plan_->live_mix) {
      // Preserve the older diagnostic mix behavior. The production path
      // applies its static budget and one final unity guard after all effects.
      constexpr float legacy_peak = .84f;
      for (std::uint32_t j = 0; j < count; ++j) {
        auto& sample = buffer_[j];
        const auto peak = std::max(std::abs(sample.left), std::abs(sample.right));
        if (peak > legacy_peak) {
          const auto gain = legacy_peak / peak;
          sample.left *= gain;
          sample.right *= gain;
        }
      }
    }
    return MA_SUCCESS;
  }

#if defined(OCF_GUIDED_VISUAL_AUDIO)
  // Decode the three independent lanes ahead on the worker, not the device
  // callback. Mixer gains are applied to queued samples at consumption time,
  // so even already buffered audio responds without restart or seek.
  void produce_visual_once() {
    const auto& b = plan_->blocks.front();
    const auto count = static_cast<std::uint32_t>(std::min<std::uint64_t>(
        {batch, visual_queue_->write_space(), b.frames - frame_}));
    if (!count) return;
    std::array<Stereo, batch> bed{}, voice{}, ambient{};
    if (active_->bed) {
      const auto status = active_->bed->mix(bed.data(), count, 1.f, true, raw_);
      if (status != MA_SUCCESS) return finish(status);
    }
    if (!active_->voices.empty()) {
      const auto status = active_->voices[0]->mix(voice.data(), count, 1.f, false, raw_);
      if (status != MA_SUCCESS) return finish(status);
    }
    if (ambience_) {
      // General managed user media is not subject to the bundled-asset .24 cap.
      // The decoder's ordinary short edge ramp avoids clicks at each loop.
      const auto status = ambience_->mix(ambient.data(), count, 1.f, true, raw_);
      if (status != MA_SUCCESS) return finish(status);
    }
    std::array<VisualFrame, batch> frames{};
    const auto sources = static_cast<unsigned>(!!active_->bed) +
        static_cast<unsigned>(!active_->voices.empty()) + static_cast<unsigned>(!!ambience_);
    const auto budget = 1.f / std::max(1u, sources); // fixed, never pumps with slider moves
    for (std::uint32_t j = 0; j < count; ++j) {
      const auto gain = budget * edge(frame_ + j, b.frames);
      auto scale = [gain](Stereo v) { return Stereo{v.left * gain, v.right * gain}; };
      frames[j] = {scale(bed[j]), scale(voice[j]), scale(ambient[j])};
    }
    visual_queue_->push(frames.data(), count);
    global_frame_ += count;
    frame_ += count;
    if (frame_ == b.frames) finish(MA_SUCCESS);
  }
  std::uint32_t read_visual(Stereo* output, std::uint32_t count) noexcept {
    std::uint32_t received = 0;
    std::array<VisualFrame, batch> frames{};
    while (received < count) {
      const auto n = visual_queue_->pop(frames.data(), std::min(batch, count - received));
      if (!n) break;
      float target[3];
      for (unsigned lane = 0; lane < 3; ++lane)
        target[lane] = plan_->mix.visual_gains->target[lane].load(std::memory_order_relaxed);
      for (std::uint32_t j = 0; j < n; ++j) {
        // Bounded ~5ms full-scale slew prevents audible zipper/click artifacts.
        for (unsigned lane = 0; lane < 3; ++lane)
          visual_gain_[lane] += std::clamp(target[lane] - visual_gain_[lane], -1.f / 240, 1.f / 240);
        const auto& f = frames[j];
        output[received + j] = {
          f.bed.left * visual_gain_[0] + f.voice.left * visual_gain_[1] + f.ambience.left * visual_gain_[2],
          f.bed.right * visual_gain_[0] + f.voice.right * visual_gain_[1] + f.ambience.right * visual_gain_[2]};
      }
      received += n;
    }
    return received;
  }
#endif
  void produce_once() {
#if defined(OCF_GUIDED_VISUAL_AUDIO)
    if (visual_queue_) return produce_visual_once();
#endif
    const auto& b = plan_->blocks[index_];
    const auto count = static_cast<std::uint32_t>(
        std::min<std::uint64_t>({batch, queue_.write_space(), b.frames - frame_}));
    if (!count) return;
    std::fill_n(buffer_.data(), count, Stereo{});
    const BedJoin none{};
    const auto& enter = index_ ? plan_->joins[index_-1] : none;
    const auto& leave = plan_->joins[index_];
    const bool soften = active_->bed && plan_->soft_ending &&
        index_ + 1 == plan_->blocks.size();
    const auto bed_end = !soften || b.repeat ? b.frames :
        std::min(b.frames, active_->bed->length -
            std::min(active_->bed->length, b.bed_offset + enter.advance));
    const auto fade_span = std::min(natural_fade,
        std::max<std::uint64_t>(1, bed_end / 2));
    const bool shape = active_->bed && (enter.enabled || leave.enabled || soften);
    if (shape) std::fill_n(bed_mix_.data(), count, Stereo{});
    if (active_->bed) {
      const auto code = active_->bed->mix(shape ? bed_mix_.data() : buffer_.data(),
          count, enter.continuous ? 1.f : b.gain, b.repeat, raw_);
      if (code != MA_SUCCESS) return finish(code);
    }
    for (std::size_t i = 0; i < b.voices.size(); ++i) {
      const auto& v = b.voices[i];
      if (v.start >= frame_ + count) continue;
      const auto pad = static_cast<std::uint32_t>(v.start > frame_ ? v.start - frame_ : 0);
      const auto code = active_->voices[i]->mix(
          buffer_.data() + pad, count - pad, v.gain, false, raw_);
      if (code != MA_SUCCESS) return finish(code);
    }
    for (std::uint32_t j = 0; j < count; ++j) {
      const auto gain = active_->headroom * edge(frame_ + j, b.frames);
      buffer_[j].left *= gain;
      buffer_[j].right *= gain;
    }
    if (shape) {
      const auto target = active_->headroom * (enter.continuous ? b.gain : 1.f);
      const auto initial = enter.continuous
          ? headroom(plan_->blocks[index_ - 1]) * plan_->blocks[index_ - 1].gain : target;
      for (std::uint32_t j = 0; j < count; ++j) {
        const auto at = frame_ + j;
        // Retain absolute position under seek. Narration and authored cues
        // bypass this bed envelope, as do existing explicit timer fades.
        const auto ending_gain = !soften ? 1.f :
            at < bed_end ? smooth(bed_end - 1 - at, fade_span) : 0.f;
        const auto level = enter.continuous && at < enter.overlap
            ? initial + (target - initial) * smooth(at, enter.overlap) : target;
        const auto gain = level * std::min(shaped_bed(b, enter, leave, at), ending_gain);
        buffer_[j].left += bed_mix_[j].left * gain;
        buffer_[j].right += bed_mix_[j].right * gain;
      }
    }
    if (outgoing_) {
      const auto& previous = plan_->blocks[index_-1];
      const auto frames = static_cast<std::uint32_t>(
          std::min<std::uint64_t>(count, enter.overlap - frame_));
      std::fill_n(bed_mix_.data(), frames, Stereo{});
      const auto code = outgoing_->mix(bed_mix_.data(), frames, previous.gain,
                                      enter.loop_out, raw_);
      if (code != MA_SUCCESS) return finish(code);
      const auto previous_headroom = headroom(previous);
      for (std::uint32_t j = 0; j < frames; ++j) {
        const auto gain = previous_headroom * (1.f - smooth(frame_ + j, enter.overlap));
        buffer_[j].left += bed_mix_[j].left * gain;
        buffer_[j].right += bed_mix_[j].right * gain;
      }
      if (frame_ + frames >= enter.overlap) outgoing_.reset();
    }
    if (incoming_ && frame_ + count > b.frames - leave.early) {
      const auto begin = b.frames - leave.early;
      const auto pad = static_cast<std::uint32_t>(begin > frame_ ? begin - frame_ : 0);
      const auto& next = plan_->blocks[index_+1];
      std::fill_n(bed_mix_.data(), count - pad, Stereo{});
      const auto code = incoming_->mix(bed_mix_.data(), count - pad, next.gain, false, raw_);
      if (code != MA_SUCCESS) return finish(code);
      const auto next_gain = headroom(next);
      for (std::uint32_t j = pad; j < count; ++j) {
        const auto gain = next_gain * (1.f - smooth(b.frames - 1 - frame_ - j, leave.early));
        buffer_[j].left += bed_mix_[j-pad].left * gain;
        buffer_[j].right += bed_mix_[j-pad].right * gain;
      }
    }
    const auto sweep_result = mix_sweep(count);
    if (sweep_result != MA_SUCCESS) return finish(sweep_result);
    mix_waking(count);
    const auto optional_result = mix_optional(count);
    if (optional_result != MA_SUCCESS) return finish(optional_result);
    mix_interval(count);
    if (plan_->live_mix) {
      // The static budget handles normal playback. Guard only numerical
      // overshoot or a malformed extreme sum; never normalize quiet samples.
      for (std::uint32_t j = 0; j < count; ++j) {
        auto& sample = buffer_[j];
        const auto peak = std::max(std::abs(sample.left), std::abs(sample.right));
        if (peak > live_mix_peak) {
          const auto gain = live_mix_peak / peak;
          sample.left *= gain;
          sample.right *= gain;
        }
      }
    }
    // Apply a shared stereo envelope after the final mix/overshoot guard.
    // This is indexed by absolute source frames, so chunk size, pauses and
    // seeks do not restart it, and offline/live use the same audio.
    if (plan_->final_fade) {
      const auto start = plan_->limit - plan_->final_fade;
      for (std::uint32_t j = 0; j < count; ++j) {
        const auto at = global_frame_ + j;
        if (at < start) continue;
        const auto gain = at < plan_->limit
            ? smooth(plan_->limit - 1 - at, plan_->final_fade - 1)
            : 0.f;
        buffer_[j].left *= gain;
        buffer_[j].right *= gain;
      }
    }
    queue_.push(buffer_.data(), count);
    global_frame_ += count;
    frame_ += count;
    if (frame_ != b.frames) return;
    if (++index_ == plan_->blocks.size()) return finish(MA_SUCCESS);
    frame_ = 0;
    auto continuation = std::move(active_->bed);
    if (leave.continuous) next_->bed = std::move(continuation);
    else if (incoming_ && incoming_->source.generated()) next_->bed = std::move(incoming_);
    active_ = std::move(next_);
    ma_result code = MA_SUCCESS;
    if (!prepare_next(code) || !prepare_blend(code, std::move(continuation))) finish(code);
  }

  void run() noexcept {
    try {
      while (!stopping_.load(std::memory_order_acquire) && !finished()) {
        if (write_space() >= batch) produce_once();
        else std::this_thread::sleep_for(std::chrono::milliseconds(2));
      }
    } catch (...) { finish(MA_OUT_OF_MEMORY); }
  }

  const PlanPtr plan_;
  std::unordered_map<std::string, std::uint64_t> lengths_;
  std::unique_ptr<Prepared> active_, next_;
  std::unique_ptr<Decoder> sweep_, outgoing_, incoming_, ambience_;
  std::size_t sweep_index_ = 0;
  std::uint64_t global_frame_ = 0, opened_at_ = 0;
  Noise noise_left_{0xd8372309}, noise_right_{0x74a2bf19};
  std::size_t index_ = 0;
  std::uint64_t frame_ = 0;
  PcmQueue<32768> queue_;
#if defined(OCF_GUIDED_VISUAL_AUDIO)
  std::unique_ptr<PcmQueue<32768, VisualFrame>> visual_queue_;
  std::array<float, 3> visual_gain_{};
#endif
  std::array<Stereo, batch> buffer_{}, bed_mix_{};
  std::array<float, batch * 2> raw_{};
  bool offline_ = false;
  std::thread worker_;
  std::atomic<bool> stopping_{false}, done_{false};
  std::atomic<ma_result> error_{MA_SUCCESS};
  std::atomic<std::uint32_t> underruns_{0};
};
}  // namespace ocf
