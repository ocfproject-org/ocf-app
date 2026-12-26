// SPDX-License-Identifier: Apache-2.0
#ifdef _WIN32
#include "windows_texture_bridge.hpp"
#include <exception>
#include <new>

namespace ocf::labs::candidate {
struct WindowsTextureBridge::State{
  WglVisualizerWorker worker;
  PixelLeasePool leases;
  std::atomic<bool> closed{false},unregistered{false};
};
struct WindowsTextureBridge::Registration{std::shared_ptr<State> state;};
WindowsTextureBridge::WindowsTextureBridge(FlutterDesktopTextureRegistrarRef registrar,FlutterTextureApi api) noexcept
    :registrar_(registrar),api_(api),owner_(std::this_thread::get_id()){}
WindowsTextureBridge::~WindowsTextureBridge(){if(!Owner())std::terminate();Stop();}
bool WindowsTextureBridge::Start(int64_t width,int64_t height,std::string_view preset){
  if(!Owner()||state_||!registrar_||!api_.Valid())return false;
  // Do not reopen against the registrar until async removal of the previous
  // texture completed; never assume that native texture IDs cannot be reused.
  if(pending_unregister_){
    if(!pending_unregister_->unregistered.load(std::memory_order_acquire))return false;
    pending_unregister_.reset();
  }
  auto extent=TextureExtent::Fit(width,height);if(!extent)return false;
  try{
    auto state=std::make_shared<State>();
    if(!state->worker.Start(*extent,preset))return false;
    state_=std::move(state);terminal_=WglWorkerStatus::starting;last_sequence_=0;return true;
  }catch(...){return false;}
}
const FlutterDesktopPixelBuffer* WindowsTextureBridge::CopyPixels(size_t,size_t,void* context) noexcept {
  auto* reg=static_cast<Registration*>(context);
  if(!reg || reg->state->closed.load(std::memory_order_acquire))return nullptr;
  return reg->state->leases.Acquire(reg->state->worker.Latest());
}
void WindowsTextureBridge::Unregistered(void* context) noexcept {
  auto* registration=static_cast<Registration*>(context);
  registration->state->unregistered.store(true,std::memory_order_release);
  delete registration;
}
TextureStatus WindowsTextureBridge::Poll(){
  if(!Owner())return {WglWorkerStatus::failed,std::nullopt};
  if(!state_)return {terminal_,std::nullopt};
  const auto status=state_->worker.Status();
  if(status==WglWorkerStatus::starting)return {status,std::nullopt};
  if(status!=WglWorkerStatus::ready){Stop();terminal_=status;return {terminal_,std::nullopt};}
  auto frame=state_->worker.Latest();
  if(!frame)return {WglWorkerStatus::starting,std::nullopt};
  if(!texture_id_){
    auto* registration=new(std::nothrow) Registration{state_};
    if(!registration){Stop();terminal_=WglWorkerStatus::failed;return {terminal_,std::nullopt};}
    FlutterDesktopTextureInfo info{};info.type=kFlutterDesktopPixelBufferTexture;
    info.pixel_buffer_config.callback=CopyPixels;info.pixel_buffer_config.user_data=registration;
    const auto id=api_.register_texture(registrar_,&info);
    if(id<0){delete registration;Stop();terminal_=WglWorkerStatus::failed;return {terminal_,std::nullopt};}
    registration_=registration;texture_id_=id;
  }
  if(frame->sequence!=last_sequence_){
    if(!api_.mark_frame(registrar_,*texture_id_)){Stop();terminal_=WglWorkerStatus::failed;return {terminal_,std::nullopt};}
    last_sequence_=frame->sequence;
  }
  return {status,texture_id_};
}
bool WindowsTextureBridge::SetAnimate(int64_t id,bool animate){return Matches(id)&&state_->worker.SetAnimate(animate);}
bool WindowsTextureBridge::Pcm(int64_t id,const float* input,size_t count){return Matches(id)&&state_->worker.SubmitPcm(input,count);}
bool WindowsTextureBridge::SetPreset(int64_t id,std::string_view preset,bool animate){return Matches(id)&&state_->worker.RequestPreset(preset,animate);}
bool WindowsTextureBridge::SetVerifiedOriginal(int64_t id,const OriginalPresetPaths& preset,bool animate){return Matches(id)&&state_->worker.RequestOriginal(preset,animate);}
std::optional<bool> WindowsTextureBridge::TakePresetResult(int64_t id){return Matches(id)?state_->worker.TakePresetResult():std::nullopt;}
bool WindowsTextureBridge::Close(int64_t id) noexcept {if(!Matches(id))return false;Stop();return true;}
void WindowsTextureBridge::Stop() noexcept {
  if(!Owner())std::terminate();
  if(state_){state_->closed.store(true,std::memory_order_release);state_->worker.Stop();}
  // Registration owns its State until the engine signals teardown is complete.
  // A concurrent pixel lease independently retains its immutable frame.
  if(texture_id_&&registration_){
    auto* release=registration_;const auto id=*texture_id_;
    pending_unregister_=release->state;
    registration_=nullptr;texture_id_.reset();
    api_.unregister_texture(registrar_,id,Unregistered,release);
  }
  state_.reset();terminal_=WglWorkerStatus::stopped;last_sequence_=0;
}
}  // namespace ocf::labs::candidate
#endif
