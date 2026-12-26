// SPDX-License-Identifier: Apache-2.0
#pragma once
#ifdef _WIN32
#include <flutter_texture_registrar.h>
#include "../labs_projectm_wgl_worker.hpp"
#include "flutter_pixel_lease.hpp"

namespace ocf::labs::candidate {
// Exact Flutter API signatures; eventual runner passes the real registrar
// and functions. No App-facing method channel or capability is installed here.
struct FlutterTextureApi {
  decltype(&FlutterDesktopTextureRegistrarRegisterExternalTexture) register_texture=nullptr;
  decltype(&FlutterDesktopTextureRegistrarUnregisterExternalTexture) unregister_texture=nullptr;
  decltype(&FlutterDesktopTextureRegistrarMarkExternalTextureFrameAvailable) mark_frame=nullptr;
  bool Valid() const noexcept{return register_texture&&unregister_texture&&mark_frame;}
};
struct TextureStatus {
  WglWorkerStatus status=WglWorkerStatus::stopped;
  std::optional<int64_t> texture_id;
};
// Candidate typed channel-facing bridge. All control methods are called on
// its platform owner thread. The actual Flutter render thread only copies a
// native immutable frame. Eventual runner must keep its registrar alive until
// asynchronous unregister completion. No placeholder texture on GL absence.
class WindowsTextureBridge final {
 public:
  WindowsTextureBridge(FlutterDesktopTextureRegistrarRef registrar,FlutterTextureApi api) noexcept;
  ~WindowsTextureBridge();
  WindowsTextureBridge(const WindowsTextureBridge&)=delete;
  WindowsTextureBridge& operator=(const WindowsTextureBridge&)=delete;
  bool Start(int64_t width,int64_t height,std::string_view preset);
  TextureStatus Poll();
  bool SetAnimate(int64_t id,bool animate);
  bool Pcm(int64_t id,const float* input,size_t count);
  bool SetPreset(int64_t id,std::string_view preset,bool animate);
  bool SetVerifiedOriginal(int64_t id,const OriginalPresetPaths& preset,bool animate);
  std::optional<bool> TakePresetResult(int64_t id);
  bool Close(int64_t id) noexcept;
  void Stop() noexcept;
 private:
  struct State;
  struct Registration;
  static const FlutterDesktopPixelBuffer* CopyPixels(size_t,size_t,void* context) noexcept;
  static void Unregistered(void* context) noexcept;
  bool Owner() const noexcept{return owner_==std::this_thread::get_id();}
  bool Matches(int64_t id) const noexcept{return Owner()&&texture_id_&&*texture_id_==id&&state_;}
  FlutterDesktopTextureRegistrarRef registrar_;
  FlutterTextureApi api_;
  const std::thread::id owner_;
  std::shared_ptr<State> state_,pending_unregister_;
  Registration* registration_=nullptr;
  std::optional<int64_t> texture_id_;
  uint64_t last_sequence_=0;
  WglWorkerStatus terminal_=WglWorkerStatus::stopped;
};
}  // namespace ocf::labs::candidate
#endif
