// SPDX-License-Identifier: Apache-2.0
// Real standalone CGL proof, no product capability.
#include <OpenGL/OpenGL.h>
#include <OpenGL/gl3.h>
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
  CGLPixelFormatObj format = nullptr;
  CGLContextObj context = nullptr;
  GLuint fbo = 0, target = 0;
  projectm_handle engine = nullptr;
  bool rejected = false;
  ~Context() {
    if (engine) projectm_destroy(engine);
    if (fbo) glDeleteFramebuffers(1, &fbo);
    if (target) glDeleteTextures(1, &target);
    CGLSetCurrentContext(nullptr);
    if (context) CGLReleaseContext(context);
    if (format) CGLReleasePixelFormat(format);
  }
  bool open() {
    const CGLPixelFormatAttribute attributes[] = {
      kCGLPFAOpenGLProfile, static_cast<CGLPixelFormatAttribute>(kCGLOGLPVersion_GL4_Core),
      kCGLPFAAllowOfflineRenderers, static_cast<CGLPixelFormatAttribute>(0)
    };
    GLint count = 0;
    if (CGLChoosePixelFormat(attributes, &format, &count) != kCGLNoError || !format || count < 1 ||
        CGLCreateContext(format, nullptr, &context) != kCGLNoError || !context ||
        CGLSetCurrentContext(context) != kCGLNoError) return false;
    std::cout << "Actual macOS GL " << glGetString(GL_VERSION)
              << " renderer " << glGetString(GL_RENDERER) << std::endl;
    glGenTextures(1, &target);
    glBindTexture(GL_TEXTURE_2D, target);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, width, height, 0,
                 GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glGenFramebuffers(1, &fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, target, 0);
    if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) return false;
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
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glDrawBuffer(GL_COLOR_ATTACHMENT0);
    glViewport(0, 0, width, height);
    glClearColor(0, 0, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    projectm_pcm_add_float(engine, pcm.data(), 512, PROJECTM_STEREO);
    projectm_opengl_render_frame(engine);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, fbo);
    glReadBuffer(GL_COLOR_ATTACHMENT0);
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
