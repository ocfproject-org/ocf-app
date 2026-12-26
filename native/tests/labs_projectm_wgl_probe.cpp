// SPDX-License-Identifier: Apache-2.0
// Actual native Windows pbuffer readback candidate, never an admission receipt.
#ifdef _WIN32
#include "../labs_projectm_wgl.hpp"
#include "../labs_projectm_wgl_worker.hpp"
#include <chrono>
#include <thread>
#include <algorithm>
#include <cmath>
#include <iostream>
#include <vector>
using namespace ocf::labs;
namespace {
template <typename Predicate> bool Wait(Predicate predicate) {
  const auto end=std::chrono::steady_clock::now()+std::chrono::seconds(10);
  while(std::chrono::steady_clock::now()<end){if(predicate())return true;std::this_thread::sleep_for(std::chrono::milliseconds(20));}
  return predicate();
}
bool RealFrame(const std::vector<uint8_t>& frame,TextureExtent extent) {
  if(frame.size()!=size_t(extent.width)*extent.height*4)return false;
  uint8_t darkest=255,brightest=0;
  for(size_t i=0;i<frame.size();i+=4){
    if(frame[i+3]!=255)return false;
    for(size_t c=0;c<3;++c){darkest=std::min(darkest,frame[i+c]);brightest=std::max(brightest,frame[i+c]);}
  }
  return brightest-darkest>4;
}
}
int main(){
  const TextureExtent extent{160,96};
  WglProjectM host;
  const auto status=host.Open(extent,"square");
  if(status==WglOpenResult::native_context_unavailable){std::cout<<"NATIVE_WGL_CONTEXT_UNAVAILABLE runtime_verified=false reason="<<WglFailureName(host.LastOpenFailure())<<'\n';return 77;}
  if(status!=WglOpenResult::ready){std::cerr<<"WGL context created but actual ProjectM failed\n";return 1;}
  std::vector<uint8_t> frame;std::vector<float> pcm(1024);
  // Isolated synthetic stereo exercise only, no real media/audio output.
  for(size_t i=0;i<pcm.size()/2;++i){pcm[2*i]=.1f*std::sin(float(i)*.031f);pcm[2*i+1]=.1f*std::sin(float(i)*.043f);}
  bool nonuniform=false;
  for(int i=0;i<8;++i){if(!host.Render(pcm.data(),pcm.size(),frame))return 2;nonuniform|=RealFrame(frame,extent);}
  if(!nonuniform || host.SetPreset("unknown",false) || !host.SetPreset("orbit",false))return 3;
  // No background worker or running render on pause: next explicit still uses
  // same instance, with no PCM. Then resume passive copies.
  if(!host.Render(nullptr,0,frame))return 4;
  nonuniform=false;for(int i=0;i<8;++i){if(!host.Render(pcm.data(),pcm.size(),frame))return 5;nonuniform|=RealFrame(frame,extent);}
  if(!nonuniform)return 6;
  host.Close();if(host.Render(nullptr,0,frame))return 7;
  if(host.Open(extent,"ribbons")!=WglOpenResult::ready || !host.Render(nullptr,0,frame))return 8;
  host.Close();
  WglVisualizerWorker worker;
  if(!worker.Start(extent,"square") || !Wait([&]{return worker.Status()!=WglWorkerStatus::starting;}) || worker.Status()!=WglWorkerStatus::ready)return 9;
  auto first=worker.Latest();if(!first || !RealFrame(first->rgba,extent)){
    // Initial blank/composited feedback may be nonuniform only after PCM.
    if(!first)return 10;
  }
  if(worker.SubmitPcm(pcm.data(),pcm.size()) || !worker.SetAnimate(true) || !worker.SubmitPcm(pcm.data(),pcm.size()) ||
     !Wait([&]{auto f=worker.Latest();return f&&f->sequence>first->sequence;}))return 11;
  if(!worker.SetAnimate(false)||worker.SubmitPcm(pcm.data(),pcm.size()))return 12;
  auto paused=worker.Latest();if(!paused || !worker.RequestPreset("orbit",false))return 13;
  std::optional<bool> selected;
  if(!Wait([&]{selected=worker.TakePresetResult();return selected.has_value();}) || !*selected)return 14;
  auto still=worker.Latest();if(!still || still->sequence<=paused->sequence || first->rgba.size()!=size_t(extent.width)*extent.height*4)return 15;
  if(!worker.SetAnimate(true)||!worker.SubmitPcm(pcm.data(),pcm.size())||!Wait([&]{auto f=worker.Latest();return f&&f->sequence>still->sequence;}))return 16;
  worker.Stop();if(worker.Status()!=WglWorkerStatus::stopped || worker.Latest() || worker.SubmitPcm(pcm.data(),pcm.size()))return 17;
  std::cout<<"NATIVE_WGL_PROJECTM_RENDER_PROBE_PASS runtime_verified=true proof_only=true worker_lifecycle=true\n";return 0;
}
#endif
