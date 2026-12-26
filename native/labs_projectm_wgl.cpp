// SPDX-License-Identifier: Apache-2.0
#ifdef _WIN32
#include "labs_projectm_wgl.hpp"

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <GL/glew.h>
#include <GL/wglew.h>
#include <mutex>
#include <exception>

namespace ocf::labs {
namespace {
constexpr wchar_t kBootstrapClass[]=L"OCF.ProjectM.WglBootstrap.1";
std::once_flag class_once;
bool class_ready=false;
void RegisterBootstrap() {
  WNDCLASSW cls{};
  cls.style=CS_OWNDC;cls.lpfnWndProc=DefWindowProcW;
  cls.hInstance=GetModuleHandleW(nullptr);cls.lpszClassName=kBootstrapClass;
  class_ready=RegisterClassW(&cls)!=0;
}
void ClearErrors() noexcept {
  // GLEW can set GL_INVALID_ENUM when loading extensions on a core context.
  // Bound the drain so a lost context cannot spin forever.
  for(int i=0;i<16 && glGetError()!=GL_NO_ERROR;++i){}
}
}
struct WglProjectM::Impl {
  const std::thread::id owner=std::this_thread::get_id();
  PortableProjectM pm;
  HWND window=nullptr; HDC bootstrap_dc=nullptr; HGLRC bootstrap_context=nullptr;
  HPBUFFERARB pbuffer=nullptr; HDC dc=nullptr; HGLRC context=nullptr;
  // Preserve bootstrapped extension pointers for resource destruction even
  // if the second context failed to initialize GLEW.
  PFNWGLRELEASEPBUFFERDCARBPROC release_pbuffer_dc=nullptr;
  PFNWGLDESTROYPBUFFERARBPROC destroy_pbuffer=nullptr;
  TextureExtent extent{};
  std::vector<uint8_t> raw;
  bool OwnsContext() const noexcept {return owner==std::this_thread::get_id() && context && wglGetCurrentContext()==context;}
  ~Impl(){Close();}
  void Close() noexcept {
    if(owner!=std::this_thread::get_id())std::terminate();
    if(pm.IsOpen()){
      // The worker exclusively owns this context. Restore it if an internal
      // caller detached it; never silently destroy GL resources elsewhere.
      if(!OwnsContext() && !wglMakeCurrent(dc,context))std::terminate();
      pm.Close();
    }
    if((context && wglGetCurrentContext()==context) || (bootstrap_context && wglGetCurrentContext()==bootstrap_context))wglMakeCurrent(nullptr,nullptr);
    if(context){wglDeleteContext(context);context=nullptr;}
    if(dc && pbuffer && release_pbuffer_dc){release_pbuffer_dc(pbuffer,dc);dc=nullptr;}
    if(pbuffer && destroy_pbuffer){destroy_pbuffer(pbuffer);pbuffer=nullptr;}
    if(bootstrap_context){wglDeleteContext(bootstrap_context);bootstrap_context=nullptr;}
    if(window && bootstrap_dc){ReleaseDC(window,bootstrap_dc);bootstrap_dc=nullptr;}
    if(window){DestroyWindow(window);window=nullptr;}
    raw.clear();extent={};
  }
  WglOpenFailure OpenContext(TextureExtent size) {
    if(wglGetCurrentContext()!=nullptr)return WglOpenFailure::existing_context;  // isolate Flutter's GL/D3D context
    std::call_once(class_once,RegisterBootstrap);
    if(!class_ready)return WglOpenFailure::bootstrap_window;
    // Unshown scratch window only to bootstrap WGL extensions. Rendering is
    // exclusively into a pbuffer, never into the desktop or a visible HWND.
    window=CreateWindowExW(0,kBootstrapClass,L"",WS_POPUP|WS_CLIPSIBLINGS|WS_CLIPCHILDREN,0,0,1,1,nullptr,nullptr,GetModuleHandleW(nullptr),nullptr);
    if(!window)return WglOpenFailure::bootstrap_window;
    bootstrap_dc=GetDC(window); if(!bootstrap_dc)return WglOpenFailure::bootstrap_window;
    PIXELFORMATDESCRIPTOR pfd{};pfd.nSize=sizeof(pfd);pfd.nVersion=1;
    pfd.dwFlags=PFD_DRAW_TO_WINDOW|PFD_SUPPORT_OPENGL|PFD_DOUBLEBUFFER;
    pfd.iPixelType=PFD_TYPE_RGBA;pfd.cColorBits=32;pfd.cAlphaBits=8;pfd.iLayerType=PFD_MAIN_PLANE;
    const int base=ChoosePixelFormat(bootstrap_dc,&pfd);
    if(!base || !SetPixelFormat(bootstrap_dc,base,&pfd))return WglOpenFailure::bootstrap_pixel_format;
    bootstrap_context=wglCreateContext(bootstrap_dc);
    if(!bootstrap_context || !wglMakeCurrent(bootstrap_dc,bootstrap_context))return WglOpenFailure::bootstrap_context;
    glewExperimental=GL_TRUE;
    if(glewInit()!=GLEW_OK || wglewInit()!=GLEW_OK)return WglOpenFailure::glew_loader;
    ClearErrors();
    if(!WGLEW_ARB_pixel_format || !WGLEW_ARB_pbuffer || !WGLEW_ARB_create_context || !WGLEW_ARB_create_context_profile ||
       !wglChoosePixelFormatARB || !wglCreatePbufferARB || !wglGetPbufferDCARB || !wglReleasePbufferDCARB || !wglDestroyPbufferARB || !wglCreateContextAttribsARB)return WglOpenFailure::wgl_extensions;
    release_pbuffer_dc=wglReleasePbufferDCARB;destroy_pbuffer=wglDestroyPbufferARB;
    const int attributes[]={WGL_DRAW_TO_PBUFFER_ARB,TRUE,WGL_SUPPORT_OPENGL_ARB,TRUE,WGL_PIXEL_TYPE_ARB,WGL_TYPE_RGBA_ARB,
        WGL_COLOR_BITS_ARB,32,WGL_ALPHA_BITS_ARB,8,WGL_DOUBLE_BUFFER_ARB,FALSE,0};
    int format=0;UINT count=0;
    if(!wglChoosePixelFormatARB(bootstrap_dc,attributes,nullptr,1,&format,&count) || !count)return WglOpenFailure::pbuffer_pixel_format;
    const int pbuffer_attributes[]={0};
    pbuffer=wglCreatePbufferARB(bootstrap_dc,format,static_cast<int>(size.width),static_cast<int>(size.height),pbuffer_attributes);
    if(!pbuffer)return WglOpenFailure::pbuffer_create;
    dc=wglGetPbufferDCARB(pbuffer);if(!dc)return WglOpenFailure::pbuffer_dc;
    const int context_attributes[]={WGL_CONTEXT_MAJOR_VERSION_ARB,3,WGL_CONTEXT_MINOR_VERSION_ARB,3,
        WGL_CONTEXT_PROFILE_MASK_ARB,WGL_CONTEXT_CORE_PROFILE_BIT_ARB,0};
    context=wglCreateContextAttribsARB(dc,nullptr,context_attributes);
    if(!context || !wglMakeCurrent(dc,context))return WglOpenFailure::core_context;
    glewExperimental=GL_TRUE;
    if(glewInit()!=GLEW_OK || !GLEW_VERSION_3_3)return WglOpenFailure::core_version;
    ClearErrors();
    GLint major=0,minor=0;glGetIntegerv(GL_MAJOR_VERSION,&major);glGetIntegerv(GL_MINOR_VERSION,&minor);
    if(major<3 || (major==3 && minor<3) || glGetError()!=GL_NO_ERROR)return WglOpenFailure::core_version;
    // The pinned API renders into default framebuffer, not arbitrary FBOs.
    // A single-buffer pbuffer has GL_FRONT as its read buffer.
    glBindFramebuffer(GL_FRAMEBUFFER,0);glReadBuffer(GL_FRONT);
    glPixelStorei(GL_PACK_ALIGNMENT,1);
    if(glGetError()!=GL_NO_ERROR)return WglOpenFailure::default_framebuffer;
    extent=size;raw.resize(size_t(size.width)*size.height*4);return WglOpenFailure::none;
  }
};
const char* WglFailureName(WglOpenFailure reason) noexcept {
  switch(reason){
    case WglOpenFailure::none:return "none";
    case WglOpenFailure::invalid_request:return "invalid-request";
    case WglOpenFailure::existing_context:return "existing-context";
    case WglOpenFailure::bootstrap_window:return "bootstrap-window";
    case WglOpenFailure::bootstrap_pixel_format:return "bootstrap-pixel-format";
    case WglOpenFailure::bootstrap_context:return "bootstrap-context";
    case WglOpenFailure::glew_loader:return "glew-loader";
    case WglOpenFailure::wgl_extensions:return "wgl-extensions";
    case WglOpenFailure::pbuffer_pixel_format:return "pbuffer-pixel-format";
    case WglOpenFailure::pbuffer_create:return "pbuffer-create";
    case WglOpenFailure::pbuffer_dc:return "pbuffer-dc";
    case WglOpenFailure::core_context:return "core-context";
    case WglOpenFailure::core_version:return "core-version";
    case WglOpenFailure::default_framebuffer:return "default-framebuffer";
    case WglOpenFailure::projectm_init:return "projectm-init";
    case WglOpenFailure::unexpected_failure:return "unexpected-failure";
  }
  return "unknown";
}
WglProjectM::WglProjectM()=default;
WglProjectM::~WglProjectM()=default;
WglOpenResult WglProjectM::Open(TextureExtent extent,std::string_view initial) {
  failure_=WglOpenFailure::none;
  if(impl_ || !extent.Valid() || (initial!="square" && initial!="orbit" && initial!="ribbons")){failure_=WglOpenFailure::invalid_request;return WglOpenResult::invalid_request;}
  try {
    auto candidate=std::make_unique<Impl>();
    failure_=candidate->OpenContext(extent);
    if(failure_!=WglOpenFailure::none)return WglOpenResult::native_context_unavailable;
    if(!candidate->pm.Open(extent,initial)){failure_=WglOpenFailure::projectm_init;return WglOpenResult::projectm_unavailable;}
    impl_=std::move(candidate);return WglOpenResult::ready;
  }catch(...){failure_=WglOpenFailure::unexpected_failure;return WglOpenResult::projectm_unavailable;}
}
bool WglProjectM::SetPreset(std::string_view id,bool animate) {return impl_ && impl_->OwnsContext() && impl_->pm.SetPreset(id,animate);}
bool WglProjectM::SetOriginal(const OriginalPresetPaths& preset,bool animate) {return impl_ && impl_->OwnsContext() && impl_->pm.SetOriginal(preset,animate);}
bool WglProjectM::Render(const float* samples,size_t count,std::vector<uint8_t>& rgba) {
  if(!impl_ || !impl_->OwnsContext() || !ValidStereoInput(samples,count))return false;
  if(!impl_->pm.Render(samples,count))return false;
  glBindFramebuffer(GL_READ_FRAMEBUFFER,0);glReadBuffer(GL_FRONT);
  glReadPixels(0,0,static_cast<GLsizei>(impl_->extent.width),static_cast<GLsizei>(impl_->extent.height),GL_RGBA,GL_UNSIGNED_BYTE,impl_->raw.data());
  if(glGetError()!=GL_NO_ERROR)return false;
  return CopyReadback(impl_->extent,impl_->raw,rgba);
}
void WglProjectM::Close() noexcept {impl_.reset();}
}  // namespace ocf::labs
#endif
