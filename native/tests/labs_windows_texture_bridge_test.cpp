// SPDX-License-Identifier: Apache-2.0
// Mock registrar only tests ownership/callback protocol. The renderer worker
// is actual WGL/projectM and is never substituted if context is unavailable.
#ifdef _WIN32
#include "../visualizer_candidate/windows_texture_bridge.hpp"
#include <chrono>
#include <iostream>
#include <thread>
using namespace ocf::labs;
using namespace ocf::labs::candidate;
namespace {
int registrations=0,marks=0,unregisters=0;
FlutterDesktopPixelBufferTextureConfig saved{};
void(*unregistered)(void*)=nullptr;void* release_context=nullptr;
int64_t Register(FlutterDesktopTextureRegistrarRef,const FlutterDesktopTextureInfo* info){
  if(!info||info->type!=kFlutterDesktopPixelBufferTexture)return -1;
  ++registrations;saved=info->pixel_buffer_config;return 42;
}
bool Mark(FlutterDesktopTextureRegistrarRef,int64_t id){if(id!=42)return false;++marks;return true;}
void Unregister(FlutterDesktopTextureRegistrarRef,int64_t id,void(*callback)(void*),void* context){
  if(id==42){++unregisters;unregistered=callback;release_context=context;}
}
template<typename T>bool Wait(T test){const auto end=std::chrono::steady_clock::now()+std::chrono::seconds(10);while(std::chrono::steady_clock::now()<end){if(test())return true;std::this_thread::sleep_for(std::chrono::milliseconds(15));}return test();}
}
int main(){
  int opaque=0;auto registrar=reinterpret_cast<FlutterDesktopTextureRegistrarRef>(&opaque);
  WindowsTextureBridge bridge(registrar,{Register,Unregister,Mark});
  if(bridge.Start(160,96,"unknown") || registrations || !bridge.Start(160,96,"square"))return 1;
  TextureStatus status;
  if(!Wait([&]{status=bridge.Poll();return status.status!=WglWorkerStatus::starting;}))return 2;
  if(status.status==WglWorkerStatus::native_context_unavailable){
    if(status.texture_id||registrations||marks||unregisters||bridge.SetAnimate(42,true)||bridge.Pcm(42,nullptr,0))return 3;
    bridge.Stop();std::cout<<"FLUTTER_NATIVE_BRIDGE_FAIL_CLOSED no context no texture registered\n";return 0;
  }
  if(status.status!=WglWorkerStatus::ready||status.texture_id!=42||registrations!=1||marks<1)return 4;
  const auto* lease=saved.callback(160,96,saved.user_data);
  if(!lease||lease->width!=160||lease->height!=96||!lease->buffer)return 5;
  const auto first_byte=lease->buffer[0];
  if(bridge.SetAnimate(41,true)||bridge.SetPreset(42,"bad",false)||!bridge.SetPreset(42,"orbit",false))return 6;
  std::optional<bool> selection;
  if(!Wait([&]{status=bridge.Poll();selection=bridge.TakePresetResult(42);return selection.has_value();})||!*selection||status.texture_id!=42||registrations!=1)return 7;
  if(!bridge.Close(42)||unregisters!=1||!unregistered||saved.callback(160,96,saved.user_data)||bridge.Start(160,96,"square"))return 8;
  // Flutter async unregister completes while a preceding copy still retains
  // its immutable actual native frame. No weak reference to renderer storage.
  unregistered(release_context);if(lease->buffer[0]!=first_byte)return 9;
  lease->release_callback(lease->release_context);
  if(bridge.Close(42)||bridge.Poll().texture_id||!bridge.Start(160,96,"square"))return 10;
  bridge.Stop();
  std::cout<<"FLUTTER_BRIDGE_ACTUAL_NATIVE_FRAME_AND_MOCK_REGISTRAR_PASS not actual installed Flutter\n";return 0;
}
#endif
