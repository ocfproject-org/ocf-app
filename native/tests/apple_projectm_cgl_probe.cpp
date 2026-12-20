// SPDX-License-Identifier: Apache-2.0
// Native macOS SDK/driver probe, not linked into the regular app.
#include <OpenGL/OpenGL.h>
#include <OpenGL/gl3.h>
#include <projectM-4/projectM.h>

#include "../apple_visual_frame.h"
#include "../labs_projectm_presets.h"

#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <exception>
#include <set>
#include <stdexcept>
#include <string>
#include <thread>

namespace {

void require(bool value, const char* action) {
  if (!value) throw std::runtime_error(action);
}

// This scope is constructed and destroyed on the dedicated graphics thread.
class ScopedCGL final {
 public:
  ScopedCGL() = default;
  ScopedCGL(const ScopedCGL&) = delete;
  ScopedCGL& operator=(const ScopedCGL&) = delete;

  void open() {
    const CGLPixelFormatAttribute attrs[] = {
        kCGLPFAOpenGLProfile,
        static_cast<CGLPixelFormatAttribute>(kCGLOGLPVersion_GL4_Core),
        static_cast<CGLPixelFormatAttribute>(0),
    };
    CGLPixelFormatObj format = nullptr;
    GLint count = 0;
    const auto choice = CGLChoosePixelFormat(attrs, &format, &count);
    if (choice != kCGLNoError || format == nullptr || count < 1) {
      if (format) CGLReleasePixelFormat(format);
      throw std::runtime_error("cannot choose macOS OpenGL 4.1 core format");
    }
    const auto create = CGLCreateContext(format, nullptr, &context_);
    CGLReleasePixelFormat(format);
    require(create == kCGLNoError && context_, "cannot create CGL context");
    require(CGLSetCurrentContext(context_) == kCGLNoError, "cannot make CGL current");
    current_ = true;
  }

  ~ScopedCGL() {
    if (current_) CGLSetCurrentContext(nullptr);
    if (context_) CGLReleaseContext(context_);
  }

 private:
  CGLContextObj context_{nullptr};
  bool current_{false};
};

struct FrameOutput {
  GLuint framebuffer{};
  GLuint rgba{};
  ~FrameOutput() {
    if (framebuffer) glDeleteFramebuffers(1, &framebuffer);
    if (rgba) glDeleteTextures(1, &rgba);
  }
};

struct ProjectM {
  projectm_handle handle{};
  ~ProjectM() { if (handle) projectm_destroy(handle); }
};

void run() {
  ScopedCGL context;
  context.open();
  const auto* version = glGetString(GL_VERSION);
  const auto* shading = glGetString(GL_SHADING_LANGUAGE_VERSION);
  const auto* renderer = glGetString(GL_RENDERER);
  require(version && shading && renderer, "CGL has no OpenGL context strings");
  std::printf("CGL OpenGL %s, GLSL %s, %s\n", reinterpret_cast<const char*>(version),
              reinterpret_cast<const char*>(shading), reinterpret_cast<const char*>(renderer));
  GLint glMajor = 0, glMinor = 0, profile = 0;
  glGetIntegerv(GL_MAJOR_VERSION, &glMajor);
  glGetIntegerv(GL_MINOR_VERSION, &glMinor);
  glGetIntegerv(GL_CONTEXT_PROFILE_MASK, &profile);
  int glslMajor = 0, glslMinor = 0;
  require(glGetError() == GL_NO_ERROR &&
              (profile & GL_CONTEXT_CORE_PROFILE_BIT) != 0 &&
              (glMajor > 4 || (glMajor == 4 && glMinor >= 1)) &&
              std::sscanf(reinterpret_cast<const char*>(shading), "%d.%d",
                          &glslMajor, &glslMinor) == 2 &&
              (glslMajor > 4 || (glslMajor == 4 && glslMinor >= 10)),
          "CGL requires OpenGL 4.1 Core and GLSL 4.10 or newer");

  constexpr GLsizei width = 160, height = 96;
  FrameOutput output;
  glGenFramebuffers(1, &output.framebuffer);
  glGenTextures(1, &output.rgba);
  require(output.framebuffer && output.rgba, "CGL render target allocation");
  glBindTexture(GL_TEXTURE_2D, output.rgba);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, width, height, 0, GL_RGBA,
               GL_UNSIGNED_BYTE, nullptr);
  glBindFramebuffer(GL_FRAMEBUFFER, output.framebuffer);
  glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D,
                         output.rgba, 0);
  require(glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE,
          "CGL final framebuffer incomplete");
  require(glGetError() == GL_NO_ERROR, "CGL setup GL error");

  std::string presetError;
  ProjectM engine{projectm_create()};
  require(engine.handle, "projectM create");
  int major = 0, minor = 0, patch = 0;
  projectm_get_version_components(&major, &minor, &patch);
  require(major == 4 && minor == 1 && patch == 8, "unexpected runtime projectM version");
  std::printf("projectM runtime %d.%d.%d\n", major, minor, patch);
  projectm_set_preset_switch_failed_event_callback(
      engine.handle, [](const char*, const char* message, void* state) {
        *static_cast<std::string*>(state) = message ? message : "preset failed";
      }, &presetError);
  const auto* preset = ocf::labs::presetData("square");
  require(preset, "Drifting Squares unavailable");
  projectm_set_window_size(engine.handle, width, height);
  projectm_set_preset_locked(engine.handle, true);
  projectm_set_hard_cut_enabled(engine.handle, false);
  projectm_load_preset_data(engine.handle, preset, false);
  require(presetError.empty(), presetError.c_str());

  std::set<std::uint64_t> hashes;
  unsigned colored = 0;
  std::array<std::uint8_t, width * height * 4> pixels{};
  constexpr std::size_t stride = width * 4 + 64;
  std::array<std::uint8_t, stride * height> bgra{};
  for (int frame = 0; frame < 48; ++frame) {
    std::array<float, 1024> pcm{};
    for (int i = 0; i < 512; ++i) {
      const auto t = (frame * 512 + i) * 0.037f;
      pcm[i * 2] = 0.33f * std::sin(t);
      pcm[i * 2 + 1] = 0.28f * std::sin(t * 1.3f);
    }
    projectm_pcm_add_float(engine.handle, pcm.data(), 512, PROJECTM_STEREO);
    projectm_opengl_render_frame_fbo(engine.handle, output.framebuffer);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, output.framebuffer);
    glReadBuffer(GL_COLOR_ATTACHMENT0);
    glReadPixels(0, 0, width, height, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());
    require(glGetError() == GL_NO_ERROR, "CGL final composite readback");
    require(ocf_apple_copy_visual_frame(pixels.data(), pixels.size(), width, height,
                                       bgra.data(), stride, bgra.size()) == 1,
            "CGL frame conversion failed");
    const auto top = (height - 1) * width * 4;
    require(bgra[0] == pixels[top + 2] && bgra[1] == pixels[top + 1] &&
                bgra[2] == pixels[top] && bgra[3] == 255,
            "Flutter BGRA conversion changed orientation or color");
    unsigned changed = 0;
    std::uint64_t hash = 14695981039346656037ull;
    for (int y = 0; y < height; ++y) {
      const auto* row = bgra.data() + y * stride;
      for (int x = 0; x < width * 4; x += 4) {
        changed += row[x] != row[x + 1] || row[x + 1] != row[x + 2];
        require(row[x + 3] == 255, "Flutter BGRA conversion changed alpha");
        for (int channel = 0; channel < 3; ++channel)
          hash = (hash ^ row[x + channel]) * 1099511628211ull;
      }
    }
    colored += changed >= 80;
    hashes.insert(hash);
  }
  require(colored >= 40 && hashes.size() >= 30, "CGL final composite lacked color or animation");
  std::printf("CGL PROJECTM FBO: %u/48 colored frames, %zu distinct hashes, no GL errors\n",
              colored, hashes.size());
}

}  // namespace

int main() {
  std::exception_ptr failure;
  std::thread worker([&] {
    try {
      run();
    } catch (...) {
      failure = std::current_exception();
    }
  });
  worker.join();
  if (!failure) return 0;
  try {
    std::rethrow_exception(failure);
  } catch (const std::exception& e) {
    std::fprintf(stderr, "CGL PROJECTM SMOKE FAILED: %s\n", e.what());
  } catch (...) {
    std::fprintf(stderr, "CGL PROJECTM SMOKE FAILED: unknown error\n");
  }
  return 1;
}
