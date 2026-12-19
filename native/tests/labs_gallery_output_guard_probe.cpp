// SPDX-License-Identifier: Apache-2.0
// Controlled Original-gallery output experiment. Both surfaces are headless.
#include <EGL/egl.h>
#include <GLES3/gl3.h>
#include <projectM-4/projectM.h>

#include "../labs_gallery_output_guard.h"
#include "../labs_milkdrop_original_compat.h"

#include <algorithm>
#include <array>
#include <cassert>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <filesystem>
#include <iostream>
#include <memory>
#include <string>
#include <vector>

namespace {
constexpr int stages = 120;
static_assert(ocf::labs::fitsGalleryBuffer(640, 360));
static_assert(ocf::labs::fitsGalleryBuffer(360, 640));
static_assert(!ocf::labs::fitsGalleryBuffer(1080, 1080));
static_assert(!ocf::labs::fitsGalleryBuffer(641, 240));
static_assert(!ocf::labs::fitsGalleryBuffer(0, 640));

struct Egl {
  EGLDisplay display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
  EGLSurface raw = EGL_NO_SURFACE, filtered = EGL_NO_SURFACE;
  EGLContext context = EGL_NO_CONTEXT;

  bool start(int rw, int rh, int w, int h) {
    if (display == EGL_NO_DISPLAY || !eglInitialize(display, nullptr, nullptr) ||
        !eglBindAPI(EGL_OPENGL_ES_API)) return false;
    const EGLint attr[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE,
                           EGL_OPENGL_ES3_BIT, EGL_RED_SIZE, 8, EGL_GREEN_SIZE,
                           8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_NONE};
    EGLConfig cfg;
    EGLint count = 0;
    if (!eglChooseConfig(display, attr, &cfg, 1, &count) || count != 1) return false;
    const EGLint ctx[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
    const EGLint rawAttr[] = {EGL_WIDTH, rw, EGL_HEIGHT, rh, EGL_NONE};
    const EGLint finalAttr[] = {EGL_WIDTH, w, EGL_HEIGHT, h, EGL_NONE};
    context = eglCreateContext(display, cfg, EGL_NO_CONTEXT, ctx);
    raw = eglCreatePbufferSurface(display, cfg, rawAttr);
    filtered = eglCreatePbufferSurface(display, cfg, finalAttr);
    return context != EGL_NO_CONTEXT && raw != EGL_NO_SURFACE &&
           filtered != EGL_NO_SURFACE && select(raw);
  }

  bool select(EGLSurface surface) {
    return eglMakeCurrent(display, surface, surface, context) == EGL_TRUE;
  }

  ~Egl() {
    if (display == EGL_NO_DISPLAY) return;
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    if (raw != EGL_NO_SURFACE) eglDestroySurface(display, raw);
    if (filtered != EGL_NO_SURFACE) eglDestroySurface(display, filtered);
    if (context != EGL_NO_CONTEXT) eglDestroyContext(display, context);
    eglTerminate(display);
  }
};

struct Checks {
  unsigned minByte = 255, maxByte = 0, largestFrameStep = 0;
  double minLuma = 1.0, maxLuma = 0.0, maxRedRatio = 0.0;
  std::array<double, 256> lut{};
  std::vector<uint8_t> last;

  Checks() {
    for (unsigned i = 0; i < lut.size(); ++i) {
      const auto v = i / 255.;
      lut[i] = v <= .04045 ? v / 12.92 : std::pow((v + .055) / 1.055, 2.4);
    }
  }

  void observe(const std::vector<uint8_t>& view) {
    for (size_t i = 0; i < view.size(); i += 4) {
      const auto r = lut[view[i]], g = lut[view[i+1]], b = lut[view[i+2]];
      const auto luminance = .2126729*r + .7151522*g + .0721750*b;
      minLuma = std::min(minLuma, luminance);
      maxLuma = std::max(maxLuma, luminance);
      if (r+g+b) maxRedRatio = std::max(maxRedRatio, r/(r+g+b));
      for (unsigned channel = 0; channel < 3; ++channel) {
        minByte = std::min<unsigned>(minByte, view[i+channel]);
        maxByte = std::max<unsigned>(maxByte, view[i+channel]);
        if (!last.empty()) {
          largestFrameStep = std::max<unsigned>(largestFrameStep,
              std::abs(int(view[i+channel]) - int(last[i+channel])));
        }
      }
    }
    last = view;
  }

  void assertGuard() const {
    assert(minByte >= 38 && maxByte <= 72);
    assert(maxLuma - minLuma <= .06);
    assert(maxRedRatio <= .4);
    assert(largestFrameStep <= 3);
  }
};

struct Texture {
  GLuint id{};
  Texture(int width, int height) {
    glGenTextures(1, &id);
    glBindTexture(GL_TEXTURE_2D, id);
    glTexStorage2D(GL_TEXTURE_2D, 1, GL_RGBA8, width, height);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
  }

  ~Texture() { glDeleteTextures(1, &id); }
};

using Renderer = std::unique_ptr<std::remove_pointer_t<projectm_handle>,
                                 decltype(&projectm_destroy)>;

Renderer makeRenderer(int width, int height, const char* textures,
                      std::string& error) {
  Renderer result{projectm_create(), projectm_destroy};
  assert(result);
  projectm_set_fps(result.get(), 30);
  projectm_set_preset_locked(result.get(), true);
  projectm_set_hard_cut_enabled(result.get(), false);
  projectm_set_window_size(result.get(), width, height);
  projectm_set_soft_cut_duration(result.get(), 1.6);
  projectm_set_texture_search_paths(result.get(), &textures, 1);
  projectm_set_preset_switch_failed_event_callback(
      result.get(), [](const char*, const char* message, void* state) {
        *static_cast<std::string*>(state) = message ? message : "load failed";
      }, &error);
  return result;
}

void load(Renderer& engine, const std::string& name, bool transition,
          std::string& error) {
  error.clear();
  projectm_load_preset_file(engine.get(), name.c_str(), transition);
  if (!error.empty()) {
    const auto source = ocf::labs::milkdrop_original::readPreset(name);
    const auto fixed = source
        ? ocf::labs::milkdrop_original::restoreEquationContinuations(*source)
        : std::nullopt;
    if (fixed) {
      error.clear();
      projectm_load_preset_data(engine.get(), fixed->c_str(), transition);
    }
  }
  assert(error.empty());
}

void fillSynthetic(std::vector<uint8_t>& pixels, int w, int h, unsigned frame) {
  for (int y = 0; y < h; ++y) {
    for (int x = 0; x < w; ++x) {
      const size_t i = (y*w+x)*4;
      unsigned r=0, g=0, b=0;
      if (frame < stages) {
        r = g = b = frame % 2 ? 255 : 0;
      } else if (frame < stages * 2) {
        if (frame % 2) r = 255;
        else b = 255;
      } else if (frame < stages * 3) {
        r = g = b = (x/2 + y/2 + frame) % 2 ? 255 : 0;
      } else {
        r = g = b = x < w/2 ? 40 : 215;
      }
      pixels[i] = r;
      pixels[i+1] = g;
      pixels[i+2] = b;
      pixels[i+3] = 255;
    }
  }
}
}  // namespace

int main(int argc, char** argv) {
  if (argc != 3 && argc != 6 && argc != 7) return 2;
  const int outW = std::stoi(argv[1]), outH = std::stoi(argv[2]);
  if (outW < 64 || outW > 1080 || outH < 64 || outH > 1080) return 2;
  const int rawW = outW >= outH ? 192 : (192*outW + outH - 1)/outH;
  const int rawH = outH >= outW ? 192 : (192*outH + outW - 1)/outW;
  const bool presetMode = argc >= 6;
  const bool bench = argc == 7 && std::string(argv[6]) == "--bench";
  std::cout << "probe_start " << outW << "x" << outH << std::endl;
  Egl egl;
  if (!egl.start(rawW, rawH, outW, outH)) {
    std::cerr << "EGL initialization failed: " << eglGetError() << std::endl;
    return 3;
  }
  std::cout << "GL renderer\t" << glGetString(GL_RENDERER) << std::endl;
  Texture raw(rawW, rawH);
  ocf::labs::GalleryOutputGuard guard;
  if (!guard.open(outW, outH)) return 4;
  assert(!guard.update(0));
  std::string error;
  Renderer engine{nullptr, projectm_destroy};
  if (presetMode) {
    engine = makeRenderer(rawW, rawH, argv[3], error);
    load(engine, argv[4], false, error);
  }

  Checks checks;
  std::vector<uint8_t> rawPixels(rawW*rawH*4), view(outW*outH*4);
  std::vector<double> milliseconds;
  double checkerContrast = 0.0;
  constexpr unsigned frames = stages * 4;
  for (unsigned frame = 0; frame < frames; ++frame) {
    const auto begin = std::chrono::steady_clock::now();
    if (!egl.select(egl.raw)) return 5;
    if (engine) {
      if (frame == stages || frame == stages * 3) {
        load(engine, argv[frame == stages ? 5 : 4], true, error);
      }
      std::array<float, 1024> pcm{};
      for (unsigned i = 0; i < 512; ++i) {
        const auto time = (frame * 512 + i) * .011f;
        const auto gain = frame / 4 % 2 ? 0.7f : 0.04f;
        pcm[i*2] = gain * (.72f*std::sin(time) + .28f*std::sin(43.f*time));
        pcm[i*2+1] = gain * (.65f*std::sin(1.2f*time) + .35f*std::sin(51.f*time));
      }
      projectm_pcm_add_float(engine.get(), pcm.data(), 512, PROJECTM_STEREO);
      projectm_opengl_render_frame(engine.get());
      glActiveTexture(GL_TEXTURE0);
      glBindTexture(GL_TEXTURE_2D, raw.id);
      glBindFramebuffer(GL_READ_FRAMEBUFFER, 0);
      glReadBuffer(GL_BACK);
      glCopyTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, 0, 0, rawW, rawH);
    } else {
      fillSynthetic(rawPixels, rawW, rawH, frame);
      glActiveTexture(GL_TEXTURE0);
      glBindTexture(GL_TEXTURE_2D, raw.id);
      glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, rawW, rawH, GL_RGBA,
                      GL_UNSIGNED_BYTE, rawPixels.data());
    }
    if (!guard.update(raw.id) || !egl.select(egl.filtered) ||
        !guard.present(outW, outH)) return 6;
    glFinish();
    const auto end = std::chrono::steady_clock::now();
    if (frame >= 30) {
      milliseconds.push_back(std::chrono::duration<double, std::milli>(end-begin).count());
    }
    if (!bench) {
      glReadPixels(0, 0, outW, outH, GL_RGBA, GL_UNSIGNED_BYTE, view.data());
      checks.observe(view);
      if (!presetMode && frame >= 3 * stages - 30 && frame < 3 * stages) {
        unsigned low = 255, high = 0;
        for (int y=outH/4; y < 3*outH/4; ++y) {
          for (int x=outW/4; x < 3*outW/4; ++x) {
            auto value = view[(y*outW+x)*4+1];
            low = std::min<unsigned>(low,value);
            high = std::max<unsigned>(high,value);
          }
        }
        checkerContrast = std::max<double>(checkerContrast, high-low);
      }
    }
  }
  if (!bench) {
    checks.assertGuard();
    assert(!guard.update(0) && guard.present(outW, outH));
    glReadPixels(0, 0, outW, outH, GL_RGBA, GL_UNSIGNED_BYTE, view.data());
    assert(view == checks.last);
    std::cout << "rgb_byte_range=" << checks.minByte << ".." << checks.maxByte
              << " luma_range=" << checks.minLuma << ".." << checks.maxLuma
              << " red_ratio_max=" << checks.maxRedRatio
              << " step_rgb_byte_max=" << checks.largestFrameStep << '\n';
    if (!presetMode) {
      const unsigned left = view[((outH/2)*outW + outW/4)*4+1];
      const unsigned right = view[((outH/2)*outW + 3*outW/4)*4+1];
      assert(right > left + 10);
      assert(checkerContrast <= 8);
      std::cout << "static_step_bytes=" << right-left
                << " checker_contrast_bytes=" << checkerContrast << '\n';
    }
  }
  std::sort(milliseconds.begin(), milliseconds.end());
  std::cout << "output=" << outW << 'x' << outH << " raw=" << rawW << 'x' << rawH
            << " frames=" << frames << " p50_ms=" << milliseconds[milliseconds.size()/2]
            << " p95_ms=" << milliseconds[milliseconds.size()*95/100]
            << " max_ms=" << milliseconds.back() << '\n';
}
