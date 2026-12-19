// SPDX-License-Identifier: Apache-2.0
// Private headless load/render probe, not a flashing-safety certification.
#include <EGL/egl.h>
#include <GLES3/gl3.h>
#include <projectM-4/projectM.h>

#include "../labs_milkdrop_original_compat.h"

#include <algorithm>
#include <array>
#include <cmath>
#include <filesystem>
#include <iostream>
#include <string>
#include <vector>

int main(int argc, char** argv) {
  if (argc != 3 && argc != 4) return 2;
  const bool compat = argc == 4 && std::string(argv[3]) == "--compat";
  if (argc == 4 && !compat) return 2;
  namespace fs = std::filesystem;
  constexpr int width = 96;
  constexpr int height = 54;
  const auto display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
  const EGLint attrs[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE,
                          EGL_OPENGL_ES3_BIT, EGL_RED_SIZE, 8, EGL_GREEN_SIZE,
                          8, EGL_BLUE_SIZE, 8, EGL_NONE};
  EGLConfig config;
  EGLint selected = 0;
  if (display == EGL_NO_DISPLAY || !eglInitialize(display, nullptr, nullptr) ||
      !eglBindAPI(EGL_OPENGL_ES_API) ||
      !eglChooseConfig(display, attrs, &config, 1, &selected) || selected != 1) {
    return 3;
  }
  const EGLint context_attrs[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
  const EGLint surface_attrs[] = {EGL_WIDTH, width, EGL_HEIGHT, height, EGL_NONE};
  const auto context = eglCreateContext(display, config, EGL_NO_CONTEXT, context_attrs);
  const auto surface = eglCreatePbufferSurface(display, config, surface_attrs);
  if (context == EGL_NO_CONTEXT || surface == EGL_NO_SURFACE ||
      !eglMakeCurrent(display, surface, surface, context)) return 4;
  const auto engine = projectm_create();
  if (!engine) return 5;
  projectm_set_preset_locked(engine, true);
  projectm_set_hard_cut_enabled(engine, false);
  projectm_set_window_size(engine, width, height);
  const char* textures[] = {argv[2]};
  projectm_set_texture_search_paths(engine, textures, 1);
  std::string error;
  projectm_set_preset_switch_failed_event_callback(
      engine, [](const char*, const char* message, void* state) {
        *static_cast<std::string*>(state) = message ? message : "load failed";
      }, &error);
  std::vector<fs::path> names;
  for (const auto& file : fs::directory_iterator(argv[1])) {
    if (file.is_regular_file() && file.path().extension() == ".milk") {
      names.push_back(file.path());
    }
  }
  std::sort(names.begin(), names.end());
  unsigned failed = 0, passed = 0, recovered = 0;
  for (const auto& name : names) {
    error.clear();
    for (int i = 0; i < 8 && glGetError() != GL_NO_ERROR; ++i) {}
    // Reseed the framebuffer with the renderer's own idle scene, so a failed
    // load cannot accidentally be credited to the preceding catalog entry.
    projectm_load_preset_file(
        engine, "idle://Geiss & Sperl - Feedback (projectM idle HDR mix).milk", false);
    if (!error.empty()) {
      std::cerr << "Could not initialize reference scene: " << error << "\n";
      return 6;
    }
    projectm_opengl_render_frame(engine);
    std::cout << "START\t" << name.filename().string() << std::endl;
    projectm_load_preset_file(engine, name.string().c_str(), false);
    if (compat && !error.empty()) {
      const auto source = ocf::labs::milkdrop_original::readPreset(name.string());
      const auto fixed = source
          ? ocf::labs::milkdrop_original::restoreEquationContinuations(*source)
          : std::nullopt;
      if (fixed) {
        error.clear();
        projectm_load_preset_data(engine, fixed->c_str(), false);
        if (error.empty()) ++recovered;
      }
    }
    for (int frame = 0; frame < 8 && error.empty(); ++frame) {
      std::array<float, 1024> pcm{};
      for (int i = 0; i < 512; ++i) {
        const float phase = (frame * 512 + i) * 0.037f;
        pcm[i * 2] = 0.3f * std::sin(phase);
        pcm[i * 2 + 1] = 0.25f * std::sin(1.3f * phase);
      }
      projectm_pcm_add_float(engine, pcm.data(), 512, PROJECTM_STEREO);
      projectm_opengl_render_frame(engine);
      std::array<unsigned char, width * height * 4> pixels{};
      glReadPixels(0, 0, width, height, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());
      if (glGetError() != GL_NO_ERROR) error = "OpenGL error";
    }
    if (error.empty()) {
      ++passed;
      std::cout << "PASS\t" << name.filename().string() << '\n';
    } else {
      ++failed;
      std::replace(error.begin(), error.end(), '\n', ' ');
      std::cout << "FAIL\t" << name.filename().string() << '\t' << error << '\n';
    }
  }
  projectm_destroy(engine);
  eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
  eglDestroySurface(display, surface);
  eglDestroyContext(display, context);
  eglTerminate(display);
  std::cout << "SUMMARY " << passed << " rendered, " << failed << " failed, " << recovered << " loaded through compatibility\n";
  return (passed && !failed) ? 0 : 1;
}
