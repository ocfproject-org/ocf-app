// SPDX-License-Identifier: Apache-2.0
// No product features: disposable Windows native WGL feasibility.
#include <windows.h>
#include <GL/glew.h>
#include <GL/wglew.h>
#include <projectM-4/projectM.h>
#include "../../labs_projectm_presets.h"

#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <iostream>
#include <set>
#include <thread>

namespace {
constexpr int width = 160, height = 128;
struct Context {
  HINSTANCE instance = GetModuleHandleW(nullptr);
  HWND window = nullptr;
  HDC dc = nullptr;
  HGLRC gl = nullptr;
  HGLRC temporary = nullptr;
  projectm_handle engine = nullptr;
  bool rejected = false;
  ATOM window_class = 0;
  ~Context() {
    if (engine) projectm_destroy(engine);
    wglMakeCurrent(nullptr, nullptr);
    if (gl) wglDeleteContext(gl);
    if (temporary) wglDeleteContext(temporary);
    if (dc && window) ReleaseDC(window, dc);
    if (window) DestroyWindow(window);
    if (window_class) UnregisterClassW(L"OCFProjectMProbe", instance);
  }
  bool open() {
    WNDCLASSW klass{};
    klass.style = CS_OWNDC;
    klass.lpfnWndProc = DefWindowProcW;
    klass.hInstance = instance;
    klass.lpszClassName = L"OCFProjectMProbe";
    window_class = RegisterClassW(&klass);
    if (!window_class) return false;
    // Private drawable only. No system-wide settings or physical display change.
    window = CreateWindowExW(0, klass.lpszClassName, L"", WS_POPUP, 0, 0,
                             width, height, nullptr, nullptr, instance, nullptr);
    if (!window || !(dc = GetDC(window))) return false;
    PIXELFORMATDESCRIPTOR format{};
    format.nSize = sizeof(format);
    format.nVersion = 1;
    format.dwFlags = PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER;
    format.iPixelType = PFD_TYPE_RGBA;
    format.cColorBits = 32;
    format.cAlphaBits = 8;
    format.iLayerType = PFD_MAIN_PLANE;
    int index = ChoosePixelFormat(dc, &format);
    if (!index || !SetPixelFormat(dc, index, &format)) return false;
    temporary = wglCreateContext(dc);
    if (!temporary || !wglMakeCurrent(dc, temporary)) return false;
    const auto* version = glGetString(GL_VERSION);
    const auto* renderer = glGetString(GL_RENDERER);
    std::cout << "WGL bootstrap version " << (version ? reinterpret_cast<const char*>(version) : "none")
              << " renderer " << (renderer ? reinterpret_cast<const char*>(renderer) : "none") << std::endl;
    auto proc = wglGetProcAddress("wglCreateContextAttribsARB");
    if (!proc || proc == reinterpret_cast<PROC>(1) || proc == reinterpret_cast<PROC>(2) ||
        proc == reinterpret_cast<PROC>(3) || proc == reinterpret_cast<PROC>(-1)) {
      std::cerr << "WGL_ARB_create_context unavailable; no legacy/fake fallback" << std::endl;
      return false;
    }
    auto create = reinterpret_cast<PFNWGLCREATECONTEXTATTRIBSARBPROC>(proc);
    const int attributes[] = {
      WGL_CONTEXT_MAJOR_VERSION_ARB, 3, WGL_CONTEXT_MINOR_VERSION_ARB, 3,
      WGL_CONTEXT_PROFILE_MASK_ARB, WGL_CONTEXT_CORE_PROFILE_BIT_ARB, 0};
    gl = create(dc, nullptr, attributes);
    if (!gl || !wglMakeCurrent(dc, gl)) return false;
    wglDeleteContext(temporary);
    temporary = nullptr;
    glewExperimental = GL_TRUE;
    const auto init = glewInit();
    if (init != GLEW_OK || !GLEW_VERSION_3_3) return false;
    // GLEW's bootstrap probes may query a removed extension string in a core context.
    GLenum glew_error = glGetError();
    if (glew_error != GL_NO_ERROR && glew_error != GL_INVALID_ENUM) return false;
    if (glGetError() != GL_NO_ERROR) return false;
    std::cout << "Actual core GL version " << glGetString(GL_VERSION)
              << " renderer " << glGetString(GL_RENDERER) << std::endl;
    engine = projectm_create();
    if (!engine) return false;
    projectm_set_window_size(engine, width, height);
    projectm_set_fps(engine, 30);
    projectm_set_preset_locked(engine, true);
    projectm_set_hard_cut_enabled(engine, false);
    projectm_set_preset_switch_failed_event_callback(engine,
      [](const char*, const char* reason, void* state) {
        std::cerr << "Rejected MilkDrop preset " << (reason ? reason : "") << std::endl;
        static_cast<Context*>(state)->rejected = true;
      }, this);
    projectm_load_preset_data(engine, ocf::labs::kSquare, false);
    return !rejected;
  }
  bool frame(unsigned index, uint64_t& hash) {
    std::array<float, 1024> pcm{};
    for (unsigned i = 0; i != 512; ++i) {
      double t = (index * 512.0 + i) / 48000.0;
      pcm[i * 2] = static_cast<float>(.1 * std::sin(6.28318530718 * 201 * t));
      pcm[i * 2 + 1] = static_cast<float>(.1 * std::sin(6.28318530718 * 205 * t));
    }
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    glDrawBuffer(GL_BACK);
    glViewport(0, 0, width, height);
    glClearColor(0, 0, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    projectm_pcm_add_float(engine, pcm.data(), 512, PROJECTM_STEREO);
    projectm_opengl_render_frame(engine);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, 0);
    glReadBuffer(GL_BACK);
    std::array<uint8_t, width * height * 4> pixels{};
    glReadPixels(0, 0, width, height, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());
    hash = 1469598103934665603ull;
    unsigned lit = 0, varying = 0;
    for (unsigned i = 0; i != pixels.size(); i += 4) {
      if (pixels[i] || pixels[i+1] || pixels[i+2]) ++lit;
      if (pixels[i] != pixels[0] || pixels[i+1] != pixels[1] ||
          pixels[i+2] != pixels[2]) ++varying;
      for (unsigned c = 0; c != 3; ++c) hash = (hash ^ pixels[i+c]) * 1099511628211ull;
    }
    std::cout << "OCF native frame " << index << " hash " << hash
              << " lit " << lit << " varying " << varying << std::endl;
    return !rejected && glGetError() == GL_NO_ERROR &&
           lit > width * height / 4 && varying > width * height / 100;
  }
};
}
int main() {
  Context context;
  if (!context.open()) return 1;
  std::set<uint64_t> distinct;
  for (unsigned i = 0; i != 12; ++i) {
    uint64_t hash = 0;
    if (!context.frame(i, hash)) return 2;
    distinct.insert(hash);
    std::this_thread::sleep_for(std::chrono::milliseconds(45));
  }
  if (distinct.size() <= 3) return 3;
  std::cout << "PASS: actual ProjectM rendered changing nonuniform pixels" << std::endl;
  return 0;
}
