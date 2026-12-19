// SPDX-License-Identifier: Apache-2.0
#ifndef OCF_LABS_GALLERY_OUTPUT_GUARD_H
#define OCF_LABS_GALLERY_OUTPUT_GUARD_H

#include <GLES3/gl3.h>

#include <array>

namespace ocf::labs {

inline constexpr int kGalleryBufferLongEdgePixels = 640;

inline constexpr bool fitsGalleryBuffer(int width, int height) {
  return width > 0 && height > 0 && width <= kGalleryBufferLongEdgePixels &&
         height <= kGalleryBufferLongEdgePixels;
}

// Prototype, not a safety certification. It must be the only presenter of
// Gallery pixels. Caller keeps raw projectM output on a non-window surface.
class GalleryOutputGuard final {
 public:
  GalleryOutputGuard() = default;
  GalleryOutputGuard(const GalleryOutputGuard&) = delete;
  GalleryOutputGuard& operator=(const GalleryOutputGuard&) = delete;

  ~GalleryOutputGuard() {
    if (update_) glDeleteProgram(update_);
    if (present_) glDeleteProgram(present_);
    if (vao_) glDeleteVertexArrays(1, &vao_);
    glDeleteTextures(2, history_.data());
    glDeleteFramebuffers(2, buffers_.data());
  }

  // An aspect-fit history grid bounded by 64 × 64 controls the finest
  // structure introduced by the preset. Actual spatial safety still has to
  // be checked at intended viewing distances, contrast, and display modes.
  bool open(int width, int height) {
    if (width < 1 || height < 1 || update_ || present_) return false;
    width_ = width >= height ? 64 : (64 * width + height - 1) / height;
    height_ = height >= width ? 64 : (64 * height + width - 1) / width;
    update_ = program(kUpdate);
    present_ = program(kPresent);
    if (!update_ || !present_) return false;
    glGenVertexArrays(1, &vao_);
    glGenTextures(2, history_.data());
    glGenFramebuffers(2, buffers_.data());
    for (int i = 0; i < 2; ++i) {
      glBindTexture(GL_TEXTURE_2D, history_[i]);
      glTexStorage2D(GL_TEXTURE_2D, 1, GL_R8, width_, height_);
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
      glBindFramebuffer(GL_FRAMEBUFFER, buffers_[i]);
      glFramebufferTexture2D(
          GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, history_[i], 0);
      if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) {
        glBindFramebuffer(GL_FRAMEBUFFER, 0);
        return false;
      }
      configureViewport(width_, height_);
      glClearColor(0, 0, 0, 1);
      glClear(GL_COLOR_BUFFER_BIT);
    }
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    ready_ = glGetError() == GL_NO_ERROR;
    return ready_;
  }

  // This changes the offscreen state only; raw input can never draw into the
  // presentation target here. Do not reset history between gallery presets.
  bool update(GLuint rawTexture) {
    if (!ready_ || !rawTexture) return false;
    const auto next = 1 - current_;
    glBindFramebuffer(GL_FRAMEBUFFER, buffers_[next]);
    configureViewport(width_, height_);
    glUseProgram(update_);
    attach(update_, "rawImage", GL_TEXTURE0, rawTexture);
    attach(update_, "oldImage", GL_TEXTURE1, history_[current_]);
    glUniform2f(glGetUniformLocation(update_, "grid"),
                static_cast<float>(width_), static_cast<float>(height_));
    glBindVertexArray(vao_);
    glDrawArrays(GL_TRIANGLES, 0, 3);
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    glActiveTexture(GL_TEXTURE0);
    if (glGetError() != GL_NO_ERROR) return false;
    current_ = next;
    return true;
  }

  bool present(int width, int height) {
    if (!ready_ || width <= 0 || height <= 0) return false;
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    configureViewport(width, height);
    glUseProgram(present_);
    attach(present_, "filteredImage", GL_TEXTURE0, history_[current_]);
    glBindVertexArray(vao_);
    glDrawArrays(GL_TRIANGLES, 0, 3);
    return glGetError() == GL_NO_ERROR;
  }

 private:
  static void configureViewport(int width, int height) {
    glDisable(GL_BLEND);
    glDisable(GL_SCISSOR_TEST);
    glDisable(GL_DEPTH_TEST);
    glDisable(GL_STENCIL_TEST);
    glDisable(GL_CULL_FACE);
    glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);
    glViewport(0, 0, width, height);
  }

  static void attach(GLuint programId, const char* name, GLenum unit, GLuint texture) {
    glActiveTexture(unit);
    glBindTexture(GL_TEXTURE_2D, texture);
    glUniform1i(glGetUniformLocation(programId, name), GLint(unit - GL_TEXTURE0));
  }

  static GLuint shader(GLenum kind, const char* source) {
    GLuint result = glCreateShader(kind);
    if (!result) return 0;
    glShaderSource(result, 1, &source, nullptr);
    glCompileShader(result);
    GLint compiled = GL_FALSE;
    glGetShaderiv(result, GL_COMPILE_STATUS, &compiled);
    if (compiled) return result;
    glDeleteShader(result);
    return 0;
  }

  static GLuint program(const char* frag) {
    const auto vs = shader(GL_VERTEX_SHADER, kVertex);
    const auto fs = shader(GL_FRAGMENT_SHADER, frag);
    GLuint result = 0;
    if (vs && fs) {
      result = glCreateProgram();
      if (result) {
        glAttachShader(result, vs);
        glAttachShader(result, fs);
        glLinkProgram(result);
        GLint linked = GL_FALSE;
        glGetProgramiv(result, GL_LINK_STATUS, &linked);
        if (!linked) {
          glDeleteProgram(result);
          result = 0;
        }
      }
    }
    if (vs) glDeleteShader(vs);
    if (fs) glDeleteShader(fs);
    return result;
  }

  inline static constexpr char kVertex[] = R"gl(#version 300 es
out vec2 uv;
void main() {
  vec2 p = vec2(float((gl_VertexID << 1) & 2), float(gl_VertexID & 2));
  uv = p;
  gl_Position = vec4(p*2.0-1.0, 0.0, 1.0);
})gl";

  inline static constexpr char kUpdate[] = R"gl(#version 300 es
precision highp float;
in vec2 uv;
out vec4 color;
uniform sampler2D rawImage;
uniform sampler2D oldImage;
uniform vec2 grid;
float level(vec2 at) {
  return dot(texture(rawImage, clamp(at, vec2(0.0), vec2(1.0))).rgb,
             vec3(.2126,.7152,.0722));
}
void main() {
  vec2 stepSize = 0.85/grid;
  float target = .25 * level(uv)
    + .125 * (level(uv + vec2(stepSize.x, 0)) + level(uv - vec2(stepSize.x, 0))
    + level(uv + vec2(0, stepSize.y)) + level(uv - vec2(0, stepSize.y)))
    + .0625 * (level(uv + stepSize) + level(uv - stepSize)
    + level(uv + vec2(stepSize.x, -stepSize.y))
    + level(uv + vec2(-stepSize.x, stepSize.y)));
  float oldValue = texture(oldImage, uv).r;
  float nextValue = oldValue + clamp(.15*(target-oldValue), -.035, .035);
  color = vec4(clamp(nextValue, 0.0, 1.0), 0.0, 0.0, 1.0);
})gl";

  inline static constexpr char kPresent[] = R"gl(#version 300 es
precision highp float;
in vec2 uv;
out vec4 color;
uniform sampler2D filteredImage;
void main() {
  float shade = mix(.16, .27, texture(filteredImage, uv).r);
  color = vec4(shade*vec3(.98, 1.0, 1.02), 1.0);
})gl";

  GLuint update_{}, present_{}, vao_{};
  std::array<GLuint, 2> history_{}, buffers_{};
  int current_{}, width_{}, height_{};
  bool ready_{};
};

}  // namespace ocf::labs

#endif
