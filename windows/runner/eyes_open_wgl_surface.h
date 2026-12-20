// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <windows.h>
#include <GL/glew.h>
#include <GL/wglew.h>
#include <projectM-4/projectM.h>

#include "../../native/labs_projectm_presets.h"

#include <cstdint>
#include <string>

namespace ocf {

class WindowsEyesOpenWglSurface final {
 public:
  WindowsEyesOpenWglSurface() = default;
  WindowsEyesOpenWglSurface(const WindowsEyesOpenWglSurface&) = delete;
  WindowsEyesOpenWglSurface& operator=(const WindowsEyesOpenWglSurface&) = delete;

  // A non-null reason is strictly a measured capability miss, not an
  // unexpected API failure. The renderer itself still fails closed either way.
  const char* Unavailable() const { return unavailable_; }

  ~WindowsEyesOpenWglSurface() {
    if (engine_) projectm_destroy(engine_);
    if (wglGetCurrentContext()) wglMakeCurrent(nullptr, nullptr);
    if (context_) wglDeleteContext(context_);
    if (legacy_) wglDeleteContext(legacy_);
    if (pbuffer_dc_) wglReleasePbufferDCARB(pbuffer_, pbuffer_dc_);
    if (pbuffer_) wglDestroyPbufferARB(pbuffer_);
    if (dc_) ReleaseDC(window_, dc_);
    if (window_) DestroyWindow(window_);
  }

  struct BootstrapPixelFormat {
    decltype(&::ChoosePixelFormat) choose = ::ChoosePixelFormat;
    decltype(&::DescribePixelFormat) describe = ::DescribePixelFormat;
    decltype(&::SetPixelFormat) set = ::SetPixelFormat;
  };

  bool Open(int width, int height, const std::string& preset) {
    return Open(width, height, preset, BootstrapPixelFormat{});
  }

  // A test-only caller can explicitly supply the app-local Mesa WGL shims.
  // Regular app and driver probes continue to use the Windows GDI functions.
  bool Open(int width, int height, const std::string& preset,
            const BootstrapPixelFormat& bootstrap) {
    HINSTANCE instance = GetModuleHandleW(nullptr);
    static const bool registered = [instance] {
      constexpr wchar_t kWindowClass[] = L"OcfEyesOpenFrameProducer";
      WNDCLASSW wc{};
      wc.style = CS_OWNDC;
      wc.lpfnWndProc = DefWindowProcW;
      wc.hInstance = instance;
      wc.lpszClassName = kWindowClass;
      return RegisterClassW(&wc) != 0;
    }();
    if (!registered) return false;
    window_ = CreateWindowExW(0, L"OcfEyesOpenFrameProducer", L"", WS_POPUP, 0, 0,
                              width, height, nullptr, nullptr, instance, nullptr);
    if (!window_) return false;
    dc_ = GetDC(window_);
    if (!dc_) return false;
    PIXELFORMATDESCRIPTOR format{};
    format.nSize = sizeof(format);
    format.nVersion = 1;
    format.dwFlags = PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER;
    format.iPixelType = PFD_TYPE_RGBA;
    format.cColorBits = 32;
    format.cAlphaBits = 8;
    const int pixel_format = bootstrap.choose(dc_, &format);
    if (!pixel_format) return false;
    PIXELFORMATDESCRIPTOR selected{};
    if (!bootstrap.describe(dc_, pixel_format, sizeof(selected), &selected)) return false;
    if ((selected.dwFlags & PFD_GENERIC_FORMAT) &&
        !(selected.dwFlags & PFD_GENERIC_ACCELERATED)) {
      unavailable_ = "Microsoft generic software OpenGL pixel format";
      return false;
    }
    if (!bootstrap.set(dc_, pixel_format, &selected)) return false;
    legacy_ = wglCreateContext(dc_);
    if (!legacy_ || !wglMakeCurrent(dc_, legacy_)) return false;
    glewExperimental = GL_TRUE;
    const GLenum loader = glewInit();
    if (loader == GLEW_ERROR_GL_VERSION_10_ONLY) {
      unavailable_ = "OpenGL 1.0-only graphics driver";
      return false;
    }
    if (loader != GLEW_OK || wglewInit() != GLEW_OK) return false;
    if (!WGLEW_ARB_create_context || !WGLEW_ARB_create_context_profile ||
        !WGLEW_ARB_pixel_format || !WGLEW_ARB_pbuffer) {
      unavailable_ = "required WGL core context or pbuffer extensions absent";
      return false;
    }
    const int format_attributes[] = {
        WGL_DRAW_TO_PBUFFER_ARB, GL_TRUE, WGL_SUPPORT_OPENGL_ARB, GL_TRUE,
        WGL_PIXEL_TYPE_ARB, WGL_TYPE_RGBA_ARB, WGL_COLOR_BITS_ARB, 32,
        WGL_ALPHA_BITS_ARB, 8, WGL_DOUBLE_BUFFER_ARB, GL_FALSE, 0};
    int offscreen_format = 0;
    UINT format_count = 0;
    if (!wglChoosePixelFormatARB(dc_, format_attributes, nullptr, 1,
                                 &offscreen_format, &format_count)) return false;
    if (format_count == 0) {
      unavailable_ = "requested offscreen RGBA pbuffer format is unavailable";
      return false;
    }
    const int attributes[] = {0};
    pbuffer_ = wglCreatePbufferARB(dc_, offscreen_format, width, height, attributes);
    if (!pbuffer_) return false;
    pbuffer_dc_ = wglGetPbufferDCARB(pbuffer_);
    if (!pbuffer_dc_) return false;
    const int config[] = {WGL_CONTEXT_MAJOR_VERSION_ARB, 3,
                          WGL_CONTEXT_MINOR_VERSION_ARB, 3,
                          WGL_CONTEXT_PROFILE_MASK_ARB,
                          WGL_CONTEXT_CORE_PROFILE_BIT_ARB, 0};
    context_ = wglCreateContextAttribsARB(pbuffer_dc_, nullptr, config);
    if (!context_) {
      if (GetLastError() == ERROR_INVALID_VERSION_ARB) {
        unavailable_ = "driver cannot provide an OpenGL 3.3 core context";
      }
      return false;
    }
    if (!wglMakeCurrent(pbuffer_dc_, context_) || glewInit() != GLEW_OK) return false;
    if (!GLEW_VERSION_3_3) {
      unavailable_ = "driver reports a version earlier than OpenGL 3.3";
      return false;
    }
    // GLEW can leave an error when enumerating core-profile extensions.
    for (int i = 0; i < 8; ++i) {
      if (glGetError() == GL_NO_ERROR) break;
      if (i == 7) return false;
    }
    engine_ = projectm_create();
    if (!engine_) return false;
    projectm_set_window_size(engine_, width, height);
    projectm_set_fps(engine_, 30);
    projectm_set_hard_cut_enabled(engine_, false);
    projectm_set_soft_cut_duration(engine_, ocf::labs::kPresetTransitionSeconds);
    projectm_set_preset_locked(engine_, true);
    projectm_set_preset_switch_failed_event_callback(
        engine_, [](const char*, const char*, void* value) {
          static_cast<WindowsEyesOpenWglSurface*>(value)->preset_failed_ = true;
        }, this);
    return Preset(preset, false);
  }

  bool Preset(const std::string& id, bool smooth) {
    const char* data = ocf::labs::presetData(id.c_str());
    if (!data || !engine_) return false;
    preset_failed_ = false;
    projectm_load_preset_data(engine_, data, smooth);
    return !preset_failed_;
  }

  bool Frame(int width, int height, const float* samples, unsigned count,
             uint8_t* rgba) {
    if (count) projectm_pcm_add_float(engine_, samples, count, PROJECTM_STEREO);
    projectm_opengl_render_frame(engine_);
    // projectM leaves its intermediate waveform FBO bound for reading.
    glBindFramebuffer(GL_READ_FRAMEBUFFER, 0);
    glReadBuffer(GL_FRONT);
    glReadPixels(0, 0, width, height, GL_RGBA, GL_UNSIGNED_BYTE, rgba);
    return glGetError() == GL_NO_ERROR;
  }

 private:
  HWND window_ = nullptr;
  HDC dc_ = nullptr;
  HPBUFFERARB pbuffer_ = nullptr;
  HDC pbuffer_dc_ = nullptr;
  HGLRC legacy_ = nullptr;
  HGLRC context_ = nullptr;
  projectm_handle engine_ = nullptr;
  bool preset_failed_ = false;
  const char* unavailable_ = nullptr;
};

}  // namespace ocf
