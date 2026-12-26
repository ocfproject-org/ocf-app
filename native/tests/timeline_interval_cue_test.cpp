// SPDX-License-Identifier: Apache-2.0
// Synthetic bed and nonmusical stereo reminder; no physical output device.
#include "../engine.cpp"
#include <cassert>
#include <iostream>
#include <string>

static constexpr uint64_t fixture_rate=48000, period=60*fixture_rate, span=fixture_rate/10;
static void wav(const std::string& path, uint64_t frames, ocf::Stereo value) {
  ma_encoder enc{};
  const auto cfg=ma_encoder_config_init(ma_encoding_format_wav,ma_format_f32,2,fixture_rate);
  assert(ocf::open_encoder(path.c_str(),&cfg,&enc)==MA_SUCCESS);
  std::vector<ocf::Stereo> data(frames,value);
  ma_uint64 wrote=0;
  assert(ma_encoder_write_pcm_frames(&enc,data.data(),data.size(),&wrote)==MA_SUCCESS);
  assert(wrote==frames);
  ma_encoder_uninit(&enc);
}
static bool silent(ocf::Stereo s){return s.left==0.f && s.right==0.f;}
int main(int argc,char** argv) {
  assert(argc==2);
  const std::string bed=std::string(argv[1])+"/interval-bed.wav",
      cue=std::string(argv[1])+"/interval-cue.wav";
  wav(bed,fixture_rate,{0,0});wav(cue,span,{.5f,-.25f});
  const uint64_t block_len=61*fixture_rate;
  ocf_timeline_block blocks[]={{bed.c_str(),block_len,nullptr,0,1,1,0,0,0},
                            {bed.c_str(),block_len,nullptr,0,1,1,0,0,0}};
  ocf::TimelineStream::OptionalMix mix{std::nullopt,ocf::TimelineStream::TransitionCue::none,{}};
  const ocf_interval_cue input[]={{0,period,3,.5f,cue.c_str()},{1,period,2,.4f,nullptr}};
  assert(ocf::decode_interval_specs(mix,input,2,2));
  uint64_t heard[2]={0,0}; bool stereo_checked=false;
  auto sink=[&](const ocf::Stereo* samples,uint32_t count,uint64_t first,uint64_t total){
    assert(total==block_len*2);
    for(uint32_t i=0;i<count;++i){
      const auto frame=first+i;
      const auto b=frame/block_len, local=frame%block_len;
      const auto allowed=local>=period && local<period+(b?7*fixture_rate/10:span);
      if(!allowed)assert(silent(samples[i]));
      if(!silent(samples[i]))++heard[b];
      if(b==0&&local==period+fixture_rate/20){
        assert(std::abs(samples[i].left-.0375f)<1e-6f);
        assert(std::abs(samples[i].right+.01875f)<1e-6f);
        stereo_checked=true;
      }
      if(b==1) assert(samples[i].left==samples[i].right);
    }
    return MA_SUCCESS;
  };
  assert(ocf::render_timeline_pcm(blocks,2,nullptr,0,0,0,nullptr,1.f,sink,[]{return false;},
      nullptr,0,std::nullopt,mix)==MA_SUCCESS);
  assert(stereo_checked&&heard[0]>span/2&&heard[1]>fixture_rate/2);
  // Existing disabled recipe stays exactly silent.
  auto quiet=[&](const ocf::Stereo* s,uint32_t n,uint64_t,uint64_t){
    for(uint32_t i=0;i<n;++i)assert(silent(s[i]));return MA_SUCCESS;};
  ocf::TimelineStream::OptionalMix off{std::nullopt,ocf::TimelineStream::TransitionCue::none,{}};
  assert(ocf::render_timeline_pcm(blocks,2,nullptr,0,0,0,nullptr,1.f,quiet,[]{return false;},nullptr,0,std::nullopt,off)==MA_SUCCESS);
  // Early stop has no clipped/burst reminder; final fade suppresses any
  // interval cue that would overlap it.
  assert(ocf::render_timeline_pcm(blocks,2,nullptr,0,period+span/2,100,nullptr,1.f,quiet,[]{return false;},nullptr,0,std::nullopt,mix)==MA_SUCCESS);
  // A complete reminder that fits the timer but would enter its fade is suppressed.
  assert(ocf::render_timeline_pcm(blocks,1,nullptr,0,period+span+10,span,nullptr,1.f,quiet,[]{return false;},
    nullptr,0,std::nullopt,ocf::TimelineStream::OptionalMix{std::nullopt,ocf::TimelineStream::TransitionCue::none,{},{{0,period,3,.5f,cue}}})==MA_SUCCESS);
  assert(ocf::render_timeline_pcm(blocks,1,nullptr,0,0,0,nullptr,1.f,quiet,[]{return false;},nullptr,0,std::nullopt,
    ocf::TimelineStream::OptionalMix{std::nullopt,ocf::TimelineStream::TransitionCue::none,{},{{0,period,3,.5f,cue}}},
    fixture_rate)==MA_SUCCESS);
  // A hard bed ending brings the next transition cue forward. An otherwise
  // eligible stereo reminder overlapping that authored mono cue must be suppressed.
  const auto hard=std::string(argv[1])+"/interval-hard-end.wav";
  const auto hard_len=period+fixture_rate/4;
  wav(hard,hard_len,{0,0});
  const ocf_timeline_block hard_blocks[]={{hard.c_str(),hard_len,nullptr,0,0,1,0,0,0},
    {bed.c_str(),block_len,nullptr,0,1,1,0,0,0}};
  auto transition_mix=ocf::TimelineStream::OptionalMix{std::nullopt,ocf::TimelineStream::TransitionCue::gong,{},{{0,period,3,.5f,cue}}};
  ma_result status;
  auto transition=ocf::open_timeline_mix(hard_blocks,2,status,nullptr,0,0,nullptr,false,nullptr,0,std::nullopt,transition_mix);
  assert(transition&&transition->transition_starts().size()==1);
  assert(transition->transition_starts()[0]<period+span&&transition->transition_starts()[0]+7*fixture_rate/10>period);
  bool heard_mono=false;
  auto mono=[&](const ocf::Stereo* samples,uint32_t n,uint64_t start,uint64_t){
    for(uint32_t i=0;i<n;++i)if(start+i>=period && start+i<period+span){
      assert(samples[i].left==samples[i].right);heard_mono|=!silent(samples[i]);}
    return MA_SUCCESS;};
  assert(ocf::render_timeline_pcm(hard_blocks,2,nullptr,0,0,0,nullptr,1.f,mono,[]{return false;},nullptr,0,std::nullopt,transition_mix)==MA_SUCCESS);
  assert(heard_mono);
  auto live=ocf::open_timeline_mix(blocks,2,status,nullptr,0,0,nullptr,false,nullptr,0,std::nullopt,mix);
  assert(live&&status==MA_SUCCESS);
  // Seeking into the middle of a prior reminder never replays its remaining tail.
  auto skipped=ocf::TimelineStream::reopen(live->plan(),period+span/2,status);
  assert(skipped&&status==MA_SUCCESS);
  std::array<ocf::Stereo,512> samples{};
  assert(skipped->read(samples.data(),samples.size())==samples.size());
  for(auto sample:samples)assert(silent(sample));
  // A seek immediately before an upcoming cue retains that exact audio-clock onset.
  auto upcoming=ocf::TimelineStream::reopen(live->plan(),period-200,status);
  assert(upcoming&&upcoming->read(samples.data(),samples.size())==samples.size());
  for(size_t i=0;i<200;++i)assert(silent(samples[i]));
  assert(!silent(samples[300]));
  // Quick Play uses the transport's actual sample cursor, including pause
  // and finite cutoff, without relying on a wall-clock scheduling callback.
  ocf::Mixer quick;
  ocf::PeriodicInterval q;
  q.kind=1;q.period=period;q.span=38*fixture_rate/100;q.gain=.4f;
  quick.interval(q);quick.master(1,0);
  quick.transport().start(period*2);
  quick.transport().reposition(period-5);
  const std::array<const ocf::Stereo*,3> none{};
  quick.transport().pause();quick.render(samples.data(),samples.size(),none);
  assert(quick.transport().frame()==period-5);
  for(auto sample:samples)assert(silent(sample));
  quick.transport().resume();quick.render(samples.data(),samples.size(),none);
  for(size_t i=0;i<5;++i)assert(silent(samples[i]));
  assert(!silent(samples[300]));
  quick.transport().start(period+10);
  quick.transport().reposition(period-5);
  quick.render(samples.data(),samples.size(),none);
  for(auto sample:samples)assert(silent(sample));
  quick.transport().start(period+q.span+10,q.span);
  quick.transport().reposition(period-5);
  quick.render(samples.data(),samples.size(),none);
  for(auto sample:samples)assert(silent(sample));
  // Reject duplicate block interval specs, invalid period and missing bed.
  auto bad=mix;bad.intervals.push_back(bad.intervals.front());
  assert(!ocf::open_timeline_mix(blocks,2,status,nullptr,0,0,nullptr,true,nullptr,0,std::nullopt,bad));
  bad=mix;bad.intervals[0].period=1;
  assert(!ocf::open_timeline_mix(blocks,2,status,nullptr,0,0,nullptr,true,nullptr,0,std::nullopt,bad));
  std::cout<<"interval reminder sample timing, stereo, pause/seek, block/timer/fade gating passed\n";
}
