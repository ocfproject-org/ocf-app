// SPDX-License-Identifier: Apache-2.0
// Standalone Windows ANGLE/D3D11 WARP actual pixel proof, no product capability.
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <EGL/eglext_angle.h>
#include <GLES3/gl3.h>
#include <projectM-4/projectM.h>
#include "../../labs_projectm_presets.h"
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <iostream>
#include <set>
#include <string>
#include <thread>

namespace {
constexpr int width = 160, height = 128;
struct Context {
  EGLDisplay display = EGL_NO_DISPLAY;
  EGLSurface surface = EGL_NO_SURFACE;
  EGLContext context = EGL_NO_CONTEXT;
  projectm_handle engine = nullptr;
  bool rejected = false;
  ~Context() {
    if (engine) projectm_destroy(engine);
    if (display == EGL_NO_DISPLAY) return;
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    if (surface != EGL_NO_SURFACE) eglDestroySurface(display, surface);
    if (context != EGL_NO_CONTEXT) eglDestroyContext(display, context);
    eglTerminate(display);
  }
  bool open() {
    auto get_platform = reinterpret_cast<PFNEGLGETPLATFORMDISPLAYEXTPROC>(
        eglGetProcAddress("eglGetPlatformDisplayEXT"));
    if (!get_platform) return false;
    const EGLint display_attributes[] = {
      EGL_PLATFORM_ANGLE_TYPE_ANGLE, EGL_PLATFORM_ANGLE_TYPE_D3D11_ANGLE,
      EGL_PLATFORM_ANGLE_DEVICE_TYPE_ANGLE, EGL_PLATFORM_ANGLE_DEVICE_TYPE_D3D_WARP_ANGLE,
      EGL_NONE};
    display = get_platform(EGL_PLATFORM_ANGLE_ANGLE, EGL_DEFAULT_DISPLAY, display_attributes);
    const EGLint attributes[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT,
      EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT_KHR, EGL_RED_SIZE, 8,
      EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_NONE};
    EGLConfig config;
    EGLint count = 0;
    if (display == EGL_NO_DISPLAY || !eglInitialize(display, nullptr, nullptr) ||
        !eglBindAPI(EGL_OPENGL_ES_API) || !eglChooseConfig(display, attributes, &config, 1, &count) ||
        count < 1) return false;
    const EGLint context_attributes[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
    const EGLint surface_attributes[] = {EGL_WIDTH, width, EGL_HEIGHT, height, EGL_NONE};
    context = eglCreateContext(display, config, EGL_NO_CONTEXT, context_attributes);
    surface = eglCreatePbufferSurface(display, config, surface_attributes);
    if (context == EGL_NO_CONTEXT || surface == EGL_NO_SURFACE ||
        !eglMakeCurrent(display, surface, surface, context)) return false;
    const auto* renderer = glGetString(GL_RENDERER);
    if (!renderer) return false;
    const std::string name(reinterpret_cast<const char*>(renderer));
    std::cout << "Actual GLES " << glGetString(GL_VERSION)
              << " renderer " << name << std::endl;
    // ANGLE's requested WARP adapter appears as the Microsoft Basic Render Driver.
    if (name.find("Direct3D11") == std::string::npos ||
        (name.find("Microsoft Basic Render") == std::string::npos &&
         name.find("WARP") == std::string::npos)) {
      std::cerr << "Actual D3D11 WARP renderer not identified" << std::endl;
      return false;
    }
    engine = projectm_create();
    if (!engine) return false;
    projectm_set_window_size(engine, width, height);
    projectm_set_fps(engine, 30);
    projectm_set_preset_locked(engine, true);
    projectm_set_hard_cut_enabled(engine, false);
    projectm_set_preset_switch_failed_event_callback(engine,
      [](const char*, const char* reason, void* opaque) {
        std::cerr << "Rejected MilkDrop preset " << (reason ? reason : "") << std::endl;
        static_cast<Context*>(opaque)->rejected = true;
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
    glViewport(0, 0, width, height);
    glClearColor(0, 0, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    projectm_pcm_add_float(engine, pcm.data(), 512, PROJECTM_STEREO);
    projectm_opengl_render_frame(engine);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, 0);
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
  if (!context.open()) {
    std::cerr << "EGL initialization/proof failure; error " << eglGetError() << std::endl;
    return 1;
  }
  std::set<uint64_t> distinct;
  for (unsigned i = 0; i != 12; ++i) {
    uint64_t hash = 0;
    if (!context.frame(i, hash)) return 2;
    distinct.insert(hash);
    std::this_thread::sleep_for(std::chrono::milliseconds(45));
  }
  if (distinct.size() <= 3) return 3;
  std::cout << "PASS: actual ProjectM ANGLE WARP rendered changing nonuniform pixels" << std::endl;
  return 0;
}
