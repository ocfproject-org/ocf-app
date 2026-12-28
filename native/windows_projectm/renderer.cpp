// SPDX-License-Identifier: Apache-2.0
#include "renderer.hpp"
#include "../labs_projectm_presets.h"
#include "../labs_milkdrop_original_compat.h"

#include <windows.h>
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <EGL/eglext_angle.h>
#include <GLES3/gl3.h>
#include <projectM-4/projectM.h>

#include <algorithm>
#include <cmath>
#include <cstring>

namespace ocf::windows_visualizer {
struct Renderer::Impl {
  HWND window = nullptr;
  HDC dc = nullptr;
  EGLDisplay display = EGL_NO_DISPLAY;
  EGLContext context = EGL_NO_CONTEXT;
  EGLSurface surface = EGL_NO_SURFACE;
  projectm_handle engine = nullptr;
  bool rejected = false;
  uint32_t width = 0, height = 0;
  uint64_t sequence = 0;
  std::string textures;
  std::vector<uint8_t> raw;
  ~Impl() {
    if (engine) projectm_destroy(engine);
    if (display != EGL_NO_DISPLAY) {
      eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
      if (surface != EGL_NO_SURFACE) eglDestroySurface(display, surface);
      if (context != EGL_NO_CONTEXT) eglDestroyContext(display, context);
      eglTerminate(display);
    }
    if (dc && window) ReleaseDC(window, dc);
    if (window) DestroyWindow(window);
  }
  void Textures(const std::string& path) {
    const char* paths[] = {path.c_str()};
    projectm_set_texture_search_paths(engine, paths, path.empty() ? 0 : 1);
    textures = path;
  }
};
Renderer::Renderer() = default;
Renderer::~Renderer() = default;
bool Renderer::VerifiedVersion() {
  int major = 0, minor = 0, patch = 0;
  projectm_get_version_components(&major, &minor, &patch);
  return major == 4 && minor == 1 && patch == 8;
}
bool Renderer::Open(uint32_t width, uint32_t height, const std::string& preset) {
  if (impl_ || width < 1 || height < 1 || width > 1080 || height > 1080 ||
      !ocf::labs::presetData(preset) || !VerifiedVersion()) return false;
  try {
    auto state = std::make_unique<Impl>();
    const auto get_platform = reinterpret_cast<PFNEGLGETPLATFORMDISPLAYEXTPROC>(
        eglGetProcAddress("eglGetPlatformDisplayEXT"));
    if (!get_platform) return false;
    // The candidate explicitly uses the proven WARP backend. A future
    // physical hardware path must be tested separately before admission.
    // The exact ANGLE display map keys by nativeDisplay. Use an owned
    // hidden HWND/HDC only as its private key, not a visible window surface.
    // Passing EGL_DEFAULT_DISPLAY could alias Flutter's already-owned ANGLE.
    state->window = CreateWindowExW(0, L"STATIC", L"", WS_POPUP, 0, 0, 1, 1,
        nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
    if (!state->window || !(state->dc = GetDC(state->window))) return false;
    const EGLint display_attributes[] = {
      EGL_PLATFORM_ANGLE_TYPE_ANGLE, EGL_PLATFORM_ANGLE_TYPE_D3D11_ANGLE,
      EGL_PLATFORM_ANGLE_DEVICE_TYPE_ANGLE, EGL_PLATFORM_ANGLE_DEVICE_TYPE_D3D_WARP_ANGLE,
      EGL_NONE};
    state->display = get_platform(EGL_PLATFORM_ANGLE_ANGLE, state->dc, display_attributes);
    EGLConfig config;
    EGLint count = 0;
    const EGLint attributes[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT,
      EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT_KHR, EGL_RED_SIZE, 8,
      EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_NONE};
    if (state->display == EGL_NO_DISPLAY || !eglInitialize(state->display, nullptr, nullptr) ||
        !eglBindAPI(EGL_OPENGL_ES_API) || !eglChooseConfig(state->display, attributes, &config, 1, &count) ||
        count < 1) return false;
    const EGLint ca[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
    const EGLint sa[] = {EGL_WIDTH, static_cast<EGLint>(width), EGL_HEIGHT, static_cast<EGLint>(height), EGL_NONE};
    state->context = eglCreateContext(state->display, config, EGL_NO_CONTEXT, ca);
    state->surface = eglCreatePbufferSurface(state->display, config, sa);
    if (state->context == EGL_NO_CONTEXT || state->surface == EGL_NO_SURFACE ||
        !eglMakeCurrent(state->display, state->surface, state->surface, state->context)) return false;
    const auto* actual = glGetString(GL_RENDERER);
    if (!actual) return false;
    std::string renderer(reinterpret_cast<const char*>(actual));
    if (renderer.find("Direct3D11") == renderer.npos ||
        (renderer.find("Microsoft Basic Render") == renderer.npos &&
         renderer.find("WARP") == renderer.npos)) return false;
    state->engine = projectm_create();
    if (!state->engine) return false;
    state->width = width; state->height = height;
    state->raw.resize(static_cast<size_t>(width) * height * 4);
    projectm_set_window_size(state->engine, width, height);
    projectm_set_fps(state->engine, 30);
    projectm_set_hard_cut_enabled(state->engine, false);
    projectm_set_soft_cut_duration(state->engine, ocf::labs::kPresetTransitionSeconds);
    projectm_set_preset_locked(state->engine, true);
    projectm_set_preset_switch_failed_event_callback(state->engine,
      [](const char*, const char*, void* opaque) { static_cast<Impl*>(opaque)->rejected = true; }, state.get());
    projectm_load_preset_data(state->engine, ocf::labs::presetData(preset), false);
    if (state->rejected || glGetError() != GL_NO_ERROR) return false;
    impl_ = std::move(state);
    return true;
  } catch (...) { return false; }
}
bool Renderer::Select(const std::string& preset) {
  if (!impl_ || !ocf::labs::presetData(preset)) return false;
  auto& state = *impl_;
  bool accepted = false;
  try {
    state.rejected = false;
    projectm_load_preset_data(state.engine, ocf::labs::presetData(preset), true);
    accepted = !state.rejected;
  } catch (...) {}
  state.rejected = false;
  return accepted;
}
bool Renderer::Select(const PresetChoice& choice, bool animate) {
  if (!impl_) return false;
  auto& state = *impl_;
  // Verified app-private wide path. The raw bytes enter the same exact
  // MilkDrop parser via the stream API, not a Windows ANSI filename.
  const auto raw = ReadVerifiedPreset(choice);
  if (!raw) return false;
  const DWORD attrs = GetFileAttributesW(choice.textures.c_str());
  if (attrs == INVALID_FILE_ATTRIBUTES || !(attrs & FILE_ATTRIBUTE_DIRECTORY) ||
      (attrs & FILE_ATTRIBUTE_REPARSE_POINT)) return false;
  const auto previous = state.textures;
  const auto next = Utf8(choice.textures);
  bool accepted = false;
  try {
    if (next != previous) state.Textures(next);
    state.rejected = false;
    projectm_load_preset_data(state.engine, raw->c_str(), animate);
    if (state.rejected) {
      using namespace ocf::labs::milkdrop_original;
      const auto patched = restoreEquationContinuations(*raw);
      if (patched) {
        state.rejected = false;
        projectm_load_preset_data(state.engine, patched->c_str(), animate);
      }
    }
    accepted = !state.rejected;
  } catch (...) {}
  state.rejected = false;
  if (!accepted && state.textures != previous) {
    try { state.Textures(previous); } catch (...) {}
  }
  return accepted;
}
std::shared_ptr<const Frame> Renderer::Render(const std::vector<float>& stereo) {
  if (!impl_ || stereo.size() > 1024 || stereo.size() % 2 ||
      std::any_of(stereo.begin(), stereo.end(), [](float n){return !std::isfinite(n);})) return {};
  auto& state = *impl_;
  try {
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    glViewport(0, 0, static_cast<GLsizei>(state.width), static_cast<GLsizei>(state.height));
    if (!stereo.empty()) projectm_pcm_add_float(state.engine, stereo.data(),
        static_cast<unsigned>(stereo.size() / 2), PROJECTM_STEREO);
    projectm_opengl_render_frame(state.engine);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, 0);
    glReadPixels(0, 0, static_cast<GLsizei>(state.width), static_cast<GLsizei>(state.height),
        GL_RGBA, GL_UNSIGNED_BYTE, state.raw.data());
    if (state.rejected || glGetError() != GL_NO_ERROR) return {};
    auto frame = std::make_shared<Frame>();
    frame->width = state.width; frame->height = state.height; frame->sequence = ++state.sequence;
    frame->rgba.resize(state.raw.size());
    const size_t row = static_cast<size_t>(state.width) * 4;
    for (uint32_t y = 0; y < state.height; ++y)
      std::copy_n(state.raw.data() + (state.height-y-1)*row, row, frame->rgba.data()+y*row);
    for (size_t i = 3; i < frame->rgba.size(); i += 4) frame->rgba[i] = 255;
    return frame;
  } catch (...) { return {}; }
}
}  // namespace ocf::windows_visualizer
