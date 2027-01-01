// SPDX-License-Identifier: Apache-2.0
#include "../timeline_render.hpp"
#include <cassert>
#include <iostream>

using Stream = ocf::TimelineStream;
using ocf::Stereo;
using namespace std::chrono_literals;
static constexpr auto r = Stream::rate;

static std::vector<Stereo> read(Stream& source, std::size_t count) {
  std::vector<Stereo> out(count);
  std::size_t at = 0;
  int retries = 0;
  while (at < count) {
    auto got = source.read(out.data()+at, std::min<std::size_t>(512,count-at));
    assert(source.error()==MA_SUCCESS);
    at += got;
    if (!got) { assert(!source.drained() && ++retries < 3000); std::this_thread::sleep_for(1ms); }
    else retries=0;
  }
  return out;
}
static bool close(float a, float b) { return std::abs(a-b)<.0002f; }
static void expect(Stereo v, float left, float right) { assert(close(v.left,left)&&close(v.right,right)); }

template<class P> static bool wait(P p) {
  for(int i=0;i<600;++i) { if(p())return true; std::this_thread::sleep_for(10ms); }
  return false;
}

int main(int argc,char** argv) {
  assert(argc==4); // synthetic DC samples: bed(.25,0), voice(0,.375), ambience(.125,.125)
  constexpr std::uint64_t total = 4*r;
  const ocf_timeline_voice voice{argv[2],0,1.f};
  ma_result status{};
  // Every source combination; zero-source deliberately rejected, ambience-only
  // supported. Different loops, non-integral phase seek and one-shot ending.
  for(unsigned mask=0;mask<8;++mask) {
    ocf_timeline_block b{mask&1?argv[1]:nullptr,total,mask&2?&voice:nullptr,
      mask&2?1u:0u, mask&1?1u:0u,1.f,0,0,0};
    Stream::OptionalMix mix;
    if(mask&4)mix.ambience=argv[3];
    mix.visual_gains=std::make_shared<Stream::VisualGains>(1,1,1);
    auto source=ocf::open_timeline_mix(&b,1,status,nullptr,0,0,nullptr,false,nullptr,0,std::nullopt,mix);
    if(!mask) { assert(!source && status==MA_INVALID_ARGS); continue; }
    assert(source && source->length()==total && source->is_visual_mix());
    const auto n=static_cast<float>(!!(mask&1)+!!(mask&2)+!!(mask&4));
    const auto samples=read(*source, total);
    expect(samples[r/2], ((mask&1?.25f:0)+(mask&4?.125f:0))/n,
      ((mask&2?.375f:0)+(mask&4?.125f:0))/n);
    // Voice ended at 1.75 sec; bed and ambient continue over wraps.
    expect(samples[3*r+r/4], ((mask&1?.25f:0)+(mask&4?.125f:0))/n,(mask&4?.125f:0)/n);
    assert(source->drained());
    // The export producer is offline, but uses the same three-lane queue
    // and exact frame mixer. Compare every sample, not merely duration.
    auto offline=ocf::open_timeline_mix(&b,1,status,nullptr,0,0,nullptr,true,nullptr,0,std::nullopt,mix);
    assert(offline && offline->length()==total && offline->is_visual_mix());
    std::array<Stereo,512> offline_pcm{};
    for (std::size_t at=0;at<samples.size();) {
      auto got=offline->read_offline(offline_pcm.data(),std::min<std::size_t>(offline_pcm.size(),samples.size()-at));
      assert(got && offline->error()==MA_SUCCESS);
      for (std::size_t j=0;j<got;++j) expect(offline_pcm[j],samples[at+j].left,samples[at+j].right);
      at+=got;
    }
    assert(offline->drained());
    auto seek=Stream::reopen(source->plan(),3*r+r/4+7,status);assert(seek);
    const auto sought=read(*seek,1024);
    for(std::size_t i=0;i<sought.size();++i) expect(sought[i],samples[3*r+r/4+7+i].left,samples[3*r+r/4+7+i].right);
  }
  // Alter consumption-time gains after worker already queued audio; confirm
  // the next samples ramp immediately and no position/timing is restarted.
  ocf_timeline_block b{argv[1],total,&voice,1,1,1.f,0,0,0};
  Stream::OptionalMix mix;mix.ambience=argv[3];
  mix.visual_gains=std::make_shared<Stream::VisualGains>(1,1,1);
  auto s=ocf::open_timeline_mix(&b,1,status,nullptr,0,0,nullptr,false,nullptr,0,std::nullopt,mix);assert(s);
  read(*s,r/2); // not a source or timeline edge
  assert(s->set_visual_gain(0,0));auto after=read(*s,512);
  expect(after.back(),.125f/3,(.375f+.125f)/3);
  assert(after.front().left>after.back().left);
  assert(s->set_visual_gain(1,.5f));after=read(*s,512);expect(after.back(),.125f/3,(.375f*.5f+.125f)/3);
  assert(s->set_visual_gain(2,0));after=read(*s,512);expect(after.back(),0,.375f*.5f/3);
  assert(s->set_visual_gain(0,.2f));after=read(*s,512);expect(after.back(),.25f*.2f/3,.375f*.5f/3);
  assert(!s->set_visual_gain(3,1) && !s->set_visual_gain(1,-1));
  auto reopened=Stream::reopen(s->plan(),3*r+r/4,status);assert(reopened);
  expect(read(*reopened,512).back(),.25f*.2f/3,0);

  // Actual engine path, paced null sink. Audio tap is post-master, and the
  // same native public calls used by Flutter alter the emitted samples.
  auto* e=ocf_engine_new();assert(e);ocf_master(e,1);
  ocf_labs_visual_enable(e,1);
  ocf_timeline_block longer{argv[1],10*r,&voice,1,1,1.f,0,0,0};
  assert(ocf_play_guided_visual_mix_v1(e,&longer,argv[3],1.f)==MA_SUCCESS);
  assert(wait([&]{return ocf_timeline_elapsed(e)>.2;}));
  auto capture=[&] {
    std::array<float,8192> pcm{}; // drain older tap frames, sample after ramps
    while(ocf_labs_visual_read(e,pcm.data(),4096)){}
    std::this_thread::sleep_for(70ms);
    const auto n=ocf_labs_visual_read(e,pcm.data(),4096);assert(n>256);
    return Stereo{pcm[(n-1)*2],pcm[(n-1)*2+1]};
  };
  auto begin=ocf_timeline_elapsed(e);auto a=capture();
  expect(a,.375f/3,.5f/3);
  assert(ocf_guided_visual_mix_gain_v1(e,0,0)==MA_SUCCESS);a=capture();expect(a,.125f/3,.5f/3);
  assert(ocf_guided_visual_mix_gain_v1(e,1,0)==MA_SUCCESS);a=capture();expect(a,.125f/3,.125f/3);
  assert(ocf_guided_visual_mix_gain_v1(e,2,.5f)==MA_SUCCESS); a=capture();expect(a,.125f*.5f/3,.125f*.5f/3);
  ocf_master(e,.5f);a=capture();expect(a,.125f*.5f*.5f/3,.125f*.5f*.5f/3);
  assert(ocf_timeline_elapsed(e)>begin && ocf_state(e)==OCF_PLAYING);
  assert(ocf_pause(e)==MA_SUCCESS && ocf_state(e)==OCF_PAUSED);
  const auto paused=ocf_timeline_elapsed(e); std::this_thread::sleep_for(80ms);assert(ocf_timeline_elapsed(e)==paused);
  assert(ocf_guided_visual_mix_gain_v1(e,0,1)==MA_SUCCESS);
  assert(ocf_timeline_seek(e,3.25)==MA_SUCCESS);
  assert(wait([&]{return ocf_track_seek_state(e)==OCF_SEEK_IDLE;}));
  assert(ocf_timeline_elapsed(e)==3.25 && ocf_state(e)==OCF_PAUSED);
  assert(ocf_resume(e)==MA_SUCCESS);
  assert(wait([&]{return ocf_timeline_elapsed(e)>3.35;}));
  a=capture();expect(a,(.25f+.125f*.5f)*.5f/3,.125f*.5f*.5f/3);
  assert(ocf_stop(e)==MA_SUCCESS);assert(ocf_guided_visual_mix_gain_v1(e,0,1)!=MA_SUCCESS);
  ocf_engine_free(e);
  std::cout<<"All 8 source permutations, real emitted per-lane/master gains, one-shot voice, loop/seek, pause/resume/stop, fixed budget and live clock continuity PASS.\n";
}
