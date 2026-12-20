// SPDX-License-Identifier: Apache-2.0
#include "apple_cgl_projectm.h"
#include "apple_original_paths.hpp"
#include "labs_milkdrop_original_compat.h"
#include "labs_projectm_presets.h"

#include <OpenGL/OpenGL.h>
#include <OpenGL/gl3.h>
#include <projectM-4/projectM.h>

#include <cstdio>
#include <memory>

namespace {
class Current final {
 public:
  explicit Current(CGLContextObj context) noexcept
      : prior_(CGLGetCurrentContext()), ok_(context && CGLSetCurrentContext(context) == kCGLNoError) {}
  ~Current() { if (ok_) CGLSetCurrentContext(prior_); }
  explicit operator bool() const noexcept { return ok_; }
  Current(const Current&) = delete;
  Current& operator=(const Current&) = delete;
 private:
  CGLContextObj prior_;
  bool ok_;
};

class Renderer final {
 public:
  Renderer(unsigned width, unsigned height) noexcept : width_(width), height_(height) {}
  Renderer(const Renderer&) = delete;
  Renderer& operator=(const Renderer&) = delete;

  ~Renderer() {
    if (!context_) return;
    {
      Current active(context_);
      // The queue is the sole owner, so normally even teardown can make this
      // context current. Do not issue GL operations against another context.
      if (active) {
        if (engine_) projectm_destroy(engine_);
        if (framebuffer_) glDeleteFramebuffers(1, &framebuffer_);
        if (image_) glDeleteTextures(1, &image_);
      }
    }
    CGLReleaseContext(context_);
  }

  bool open(const char* preset) {
    const CGLPixelFormatAttribute attrs[]{
        kCGLPFAOpenGLProfile, static_cast<CGLPixelFormatAttribute>(kCGLOGLPVersion_GL4_Core),
        static_cast<CGLPixelFormatAttribute>(0),
    };
    CGLPixelFormatObj format = nullptr;
    GLint count = 0;
    const auto result = CGLChoosePixelFormat(attrs, &format, &count);
    if (result != kCGLNoError || !format || count < 1) {
      if (format) CGLReleasePixelFormat(format);
      return false;
    }
    const auto opened = CGLCreateContext(format, nullptr, &context_);
    CGLReleasePixelFormat(format);
    if (opened != kCGLNoError || !context_) return false;
    Current active(context_);
    if (!active || !supportsCore()) return false;

    glGenFramebuffers(1, &framebuffer_);
    glGenTextures(1, &image_);
    if (!framebuffer_ || !image_) return false;
    glBindTexture(GL_TEXTURE_2D, image_);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, width_, height_, 0,
                 GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
    glBindFramebuffer(GL_FRAMEBUFFER, framebuffer_);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, image_, 0);
    if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE ||
        glGetError() != GL_NO_ERROR) return false;

    int major = 0, minor = 0, patch = 0;
    projectm_get_version_components(&major, &minor, &patch);
    if (major != 4 || minor != 1 || patch != 8) return false;
    engine_ = projectm_create();
    if (!engine_) return false;
    projectm_set_preset_switch_failed_event_callback(
        engine_, [](const char*, const char*, void* self) { static_cast<Renderer*>(self)->rejected_ = true; },
        this);
    projectm_set_window_size(engine_, width_, height_);
    projectm_set_preset_locked(engine_, true);
    projectm_set_hard_cut_enabled(engine_, false);
    projectm_set_fps(engine_, 30);
    projectm_set_soft_cut_duration(engine_, ocf::labs::kPresetTransitionSeconds);
    return selectLocal(preset, false);
  }

  bool select(const char* preset) {
    Current active(context_);
    return active && engine_ && selectLocal(preset, false);
  }

  bool original(const char* preset, const char* textureDirectory) {
    if (!preset || !textureDirectory || !ocf::apple::originalPaths(preset, textureDirectory)) return false;
    Current active(context_);
    if (!active || !engine_) return false;
    const std::string previous = textureDirectory_;
    const bool change = previous != textureDirectory;
    if (change) setTextureDirectory(textureDirectory);
    rejected_ = false;
    projectm_load_preset_file(engine_, preset, false);
    if (rejected_) {
      auto original = ocf::labs::milkdrop_original::readPreset(preset);
      auto fixed = original ? ocf::labs::milkdrop_original::restoreEquationContinuations(*original)
                            : std::nullopt;
      if (fixed) {
        rejected_ = false;
        projectm_load_preset_data(engine_, fixed->c_str(), false);
      }
    }
    const bool success = !rejected_ && glGetError() == GL_NO_ERROR;
    rejected_ = false;
    if (!success && change) setTextureDirectory(previous);
    return success;
  }

  bool frame(const float* stereo, unsigned frames, uint8_t* rgba, std::size_t capacity) {
    if (!rgba || capacity != static_cast<std::size_t>(width_) * height_ * 4 ||
        frames > 512 || (frames != 0 && !stereo)) return false;
    Current active(context_);
    if (!active || !engine_) return false;
    if (frames) projectm_pcm_add_float(engine_, stereo, frames, PROJECTM_STEREO);
    projectm_opengl_render_frame_fbo(engine_, framebuffer_);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, framebuffer_);
    glReadBuffer(GL_COLOR_ATTACHMENT0);
    glReadPixels(0, 0, width_, height_, GL_RGBA, GL_UNSIGNED_BYTE, rgba);
    return !rejected_ && glGetError() == GL_NO_ERROR;
  }

 private:
  bool selectLocal(const char* preset, bool transition) {
    if (!preset) return false;
    const auto* content = ocf::labs::presetData(preset);
    if (!content) return false;
    rejected_ = false;
    projectm_load_preset_data(engine_, content, transition);
    const bool success = !rejected_ && glGetError() == GL_NO_ERROR;
    // A rejected selection is not a persistent fault in the old preset.
    rejected_ = false;
    return success;
  }

  void setTextureDirectory(const std::string& directory) {
    if (directory.empty()) {
      projectm_set_texture_search_paths(engine_, nullptr, 0);
    } else {
      const char* paths[]{directory.c_str()};
      projectm_set_texture_search_paths(engine_, paths, 1);
    }
    textureDirectory_ = directory;
  }

  static bool supportsCore() {
    GLint major = 0, minor = 0, profile = 0;
    glGetIntegerv(GL_MAJOR_VERSION, &major);
    glGetIntegerv(GL_MINOR_VERSION, &minor);
    glGetIntegerv(GL_CONTEXT_PROFILE_MASK, &profile);
    const auto* shading = reinterpret_cast<const char*>(glGetString(GL_SHADING_LANGUAGE_VERSION));
    int shaderMajor = 0, shaderMinor = 0;
    return glGetError() == GL_NO_ERROR &&
        (profile & GL_CONTEXT_CORE_PROFILE_BIT) != 0 &&
        (major > 4 || (major == 4 && minor >= 1)) &&
        shading && std::sscanf(shading, "%d.%d", &shaderMajor, &shaderMinor) == 2 &&
        (shaderMajor > 4 || (shaderMajor == 4 && shaderMinor >= 10));
  }

  const unsigned width_, height_;
  CGLContextObj context_{nullptr};
  projectm_handle engine_{nullptr};
  GLuint framebuffer_{0}, image_{0};
  bool rejected_{false};
  std::string textureDirectory_;
};
}  // namespace

extern "C" void* ocf_macos_projectm_open(uint32_t width, uint32_t height, const char* preset) {
  if (width == 0 || height == 0 || width > 1080 || height > 1080) return nullptr;
  try {
    auto renderer = std::make_unique<Renderer>(width, height);
    return renderer->open(preset) ? renderer.release() : nullptr;
  } catch (...) {
    return nullptr;
  }
}

extern "C" int ocf_macos_projectm_select(void* renderer, const char* preset) {
  try { return renderer && static_cast<Renderer*>(renderer)->select(preset); }
  catch (...) { return 0; }
}

extern "C" int ocf_macos_projectm_original(void* renderer, const char* preset,
                                          const char* texture_directory) {
  try {
    return renderer && static_cast<Renderer*>(renderer)->original(preset, texture_directory);
  } catch (...) {
    return 0;
  }
}

extern "C" int ocf_macos_projectm_frame(void* renderer, const float* stereo, uint32_t frames,
                                      uint8_t* rgba, size_t capacity) {
  try { return renderer && static_cast<Renderer*>(renderer)->frame(stereo, frames, rgba, capacity); }
  catch (...) { return 0; }
}

extern "C" void ocf_macos_projectm_close(void* renderer) {
  delete static_cast<Renderer*>(renderer);
}
