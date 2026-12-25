// SPDX-License-Identifier: Apache-2.0
// Synthetic ordered per-boundary control, old ABI/global parity and native
// stream/offline rendering; no physical device or imported recordings.
#include "../timeline_render.hpp"
#include <cassert>
#include <iostream>
#include <fstream>
#include <string>

constexpr uint64_t rate = 48000, block_frames = 12 * rate, total_frames = block_frames*3;
using namespace std::chrono_literals;

int main(int argc,char** argv) {
  assert(argc==2);
  const std::string a=std::string(argv[1])+"/edge-a.wav", b=std::string(argv[1])+"/edge-b.wav";
  const auto write = [](const std::string& path,ocf::Stereo sample) {
    ma_encoder encoder{};
    const auto config=ma_encoder_config_init(ma_encoding_format_wav,ma_format_f32,2,rate);
    assert(ocf::open_encoder(path.c_str(),&config,&encoder)==MA_SUCCESS);
    std::vector<ocf::Stereo> frames(30*rate,sample);
    ma_uint64 written=0;
    assert(ma_encoder_write_pcm_frames(&encoder,frames.data(),frames.size(),&written)==MA_SUCCESS);
    assert(written==frames.size());
    ma_encoder_uninit(&encoder);
  };
  write(a,{.11f,-.19f}); write(b,{.27f,.13f});
  const ocf_timeline_block blocks[]={
    {a.c_str(),block_frames,nullptr,0,1,.65f},
    {b.c_str(),block_frames,nullptr,0,1,.55f},
    {a.c_str(),block_frames,nullptr,0,1,.65f},
  };
  const ocf_timeline_block holds[]={
    {nullptr,block_frames,nullptr,0,0,0},
    {nullptr,block_frames,nullptr,0,0,0},
    {nullptr,block_frames,nullptr,0,0,0},
  };
  const ocf_timeline_join uniform[]={{rate,1},{rate,1}},
    mixed[]={{2*rate,1},{rate/4,2}},
    fade_only[]={{2*rate,0},{rate/4,0}},
    chime_only[]={{0,1},{0,0}},
    sound_pair[]={{0,1},{0,2}};
  const auto neutral=ocf::TimelineStream::OptionalMix{std::nullopt,ocf::TimelineStream::TransitionCue::none,{}};
  const auto chime=ocf::TimelineStream::OptionalMix{std::nullopt,ocf::TimelineStream::TransitionCue::chime,{}};
  const auto collect=[&](const ocf_timeline_block* source,std::optional<uint64_t> global,
     ocf::TimelineStream::OptionalMix mix,const ocf_timeline_join* joins,std::size_t count,uint64_t final_fade=0) {
    std::vector<ocf::Stereo> output;
    const auto accept=[&](const ocf::Stereo* input,uint32_t n,uint64_t first,uint64_t total){
      assert(first==output.size() && total==total_frames);
      output.insert(output.end(),input,input+n);
      return MA_SUCCESS;
    };
    assert(ocf::render_timeline_pcm(source,3,nullptr,0,0,0,nullptr,1.f,
      accept,[]{return false;},nullptr,0,global,mix,final_fade,joins,count)==MA_SUCCESS);
    assert(output.size()==total_frames);
    return output;
  };
  const auto same=[](const std::vector<ocf::Stereo>& a,const std::vector<ocf::Stereo>& b){
    return a.size()==b.size() && std::equal(a.begin(),a.end(),b.begin(),
      [](auto x,auto y){return x.left==y.left&&x.right==y.right;});
  };
  // Exact all-uniform legacy parity: v8 explicit ordered settings must not
  // change either the old gain budget or authored per-cue sample shape.
  assert(same(collect(blocks,rate,chime,nullptr,0),collect(blocks,std::nullopt,neutral,uniform,2)));
  const auto ordinary=collect(blocks,std::nullopt,neutral,nullptr,0);
  const auto staggered=collect(blocks,std::nullopt,neutral,fade_only,2);
  const auto differs=[&](uint64_t start,uint64_t end) {
    for(auto i=start;i<end;i++) if(ordinary[i].left!=staggered[i].left ||
      ordinary[i].right!=staggered[i].right)return true;
    return false;
  };
  // Twelve-second blocks leave both requested fades and the Auto
  // preference below the quarter-block ceiling. A shorter three-second
  // fixture would clamp both Auto and the two-second request to 0.75s.
  assert(differs(block_frames-rate,block_frames+rate));
  assert(differs(2*block_frames-rate,2*block_frames+rate));
  assert(!differs(rate/2,rate));
  const auto chime_first=collect(holds,std::nullopt,neutral,chime_only,2);
  const auto both=collect(holds,std::nullopt,neutral,sound_pair,2);
  const auto nonzero=[](const std::vector<ocf::Stereo>& data,uint64_t start,uint64_t end){
    for(auto i=start;i<end;i++) if(data[i].left!=0.f||data[i].right!=0.f)return true;
    return false;
  };
  assert(nonzero(chime_first,block_frames,block_frames+rate/3));
  assert(!nonzero(chime_first,2*block_frames,2*block_frames+rate));
  assert(nonzero(both,2*block_frames+rate/2,2*block_frames+rate*6/10));
  assert(!nonzero(both,block_frames+rate/2,block_frames+rate));
  // Direct threaded producer vs offline mixer with mixed fades and cues.
  const auto expected=collect(blocks,std::nullopt,neutral,mixed,2);
  ma_result result=MA_SUCCESS;
  auto live=ocf::open_timeline_mix(blocks,3,result,nullptr,0,0,nullptr,false,
      nullptr,0,std::nullopt,neutral,0,mixed,2);
  assert(live && result==MA_SUCCESS && live->length()==total_frames);
  std::array<ocf::Stereo,919> buffer{};
  for(uint64_t offset=0;offset<total_frames;) {
    auto n=live->read(buffer.data(),std::min<std::size_t>(buffer.size(),total_frames-offset));
    assert(live->error()==MA_SUCCESS);
    if(!n){std::this_thread::sleep_for(1ms);continue;}
    for(uint32_t i=0;i<n;i++) {
      assert(buffer[i].left==expected[offset+i].left);
      assert(buffer[i].right==expected[offset+i].right);
    }
    offset+=n;
  }
  for(auto count:{std::size_t(0),std::size_t(1)}) {
    assert(!ocf::open_timeline_mix(blocks,3,result,nullptr,0,0,nullptr,false,
      nullptr,0,std::nullopt,neutral,0,mixed,count));
    assert(result==MA_INVALID_ARGS);
  }
  const ocf_timeline_join bad[]={{1,0},{0,3}};
  assert(!ocf::open_timeline_mix(blocks,3,result,nullptr,0,0,nullptr,false,
      nullptr,0,std::nullopt,neutral,0,bad,2));
  assert(result==MA_INVALID_ARGS);
  // Independent signed 24-bit reference for the public v8 FLAC encoder's
  // actual decoded output. This captures the already checked live frames.
  const auto write_reference = [&](const std::string& name,const std::vector<ocf::Stereo>& frames) {
    std::ofstream raw(std::string(argv[1])+"/"+name+".s24le",std::ios::binary);
    assert(raw);
    for (const auto& sample : frames) {
      for (const float v : {sample.left, sample.right}) {
        const double clamped = std::max(-1.0, std::min(1.0, static_cast<double>(v)));
        const auto quantized = clamped <= -1.0 ? -8388608 : std::llround(clamped * 8388607.0);
        const auto bits = static_cast<std::uint32_t>(quantized);
        for (int shift : {0, 8, 16}) raw.put(static_cast<char>((bits >> shift) & 0xff));
      }
    }
    raw.close(); assert(raw);
  };
  write_reference("placement-reference",expected);
  const std::array<std::pair<const char*,ocf::TimelineStream::OptionalMix>,4> backgrounds{{
    {"sweeping-pink",{ocf::NoiseKind::sweeping_pink,ocf::TimelineStream::TransitionCue::none,{}}},
    {"rain-field",{std::nullopt,ocf::TimelineStream::TransitionCue::none,"assets/ambience/rain-field-v1.flac"}},
    {"ocean-field",{std::nullopt,ocf::TimelineStream::TransitionCue::none,"assets/ambience/ocean-field-v1.flac"}},
    {"sea-field",{std::nullopt,ocf::TimelineStream::TransitionCue::none,"assets/ambience/sea-field-v1.flac"}},
  }};
  for (const auto& [name,settings] : backgrounds) {
    const auto faded=collect(blocks,std::nullopt,settings,mixed,2,rate);
    auto actual=ocf::open_timeline_mix(blocks,3,result,nullptr,0,0,nullptr,false,
      nullptr,0,std::nullopt,settings,rate,mixed,2);
    assert(actual && result==MA_SUCCESS && actual->length()==total_frames);
    for (uint64_t offset=0;offset<total_frames;) {
      auto n=actual->read(buffer.data(),std::min<std::size_t>(buffer.size(),total_frames-offset));
      assert(actual->error()==MA_SUCCESS);
      if(!n){std::this_thread::sleep_for(1ms);continue;}
      for(uint32_t i=0;i<n;i++) {
        assert(buffer[i].left==faded[offset+i].left);
        assert(buffer[i].right==faded[offset+i].right);
      }
      offset+=n;
    }
    assert(faded.back().left==0.f && faded.back().right==0.f);
    write_reference(std::string("placement-")+name,faded);
  }
  std::cout<<"Ordered adjacent join PCM: legacy parity, distinct fade, chime-only/gong/none, exact live/export frames and invalid overrides passed.\n";
}
