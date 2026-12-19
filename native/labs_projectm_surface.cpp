// SPDX-License-Identifier: Apache-2.0
#include <EGL/egl.h>
#include <GLES3/gl3.h>
#include <android/native_window_jni.h>
#include <jni.h>
#include <projectM-4/projectM.h>

#include "labs_projectm_presets.h"
#include "labs_milkdrop_original_compat.h"
#include "labs_gallery_output_guard.h"

#include <array>
#include <filesystem>
#include <memory>
#include <string>

namespace {

// Every instance belongs to a single Android render thread. Flutter and the
// audio engine do not call EGL through this object.
class ProjectMSurface final {
 public:
  explicit ProjectMSurface(ANativeWindow* window) : window_(window) {}
  ProjectMSurface(const ProjectMSurface&) = delete;
  ProjectMSurface& operator=(const ProjectMSurface&) = delete;

  ~ProjectMSurface() {
    if (gallery_) projectm_destroy(gallery_);
    if (engine_) projectm_destroy(engine_);
    guard_.reset();
    if (raw_texture_) glDeleteTextures(1, &raw_texture_);
    if (display_ != EGL_NO_DISPLAY) {
      if (current_) {
        eglMakeCurrent(display_, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
      }
      if (raw_surface_ != EGL_NO_SURFACE) eglDestroySurface(display_, raw_surface_);
      if (surface_ != EGL_NO_SURFACE) eglDestroySurface(display_, surface_);
      if (context_ != EGL_NO_CONTEXT) eglDestroyContext(display_, context_);
      // Flutter or another Android surface may share the default display.
    }
    if (window_) ANativeWindow_release(window_);
  }

  bool open(const char* preset) {
    if (!window_) return false;
    display_ = eglGetDisplay(EGL_DEFAULT_DISPLAY);
    if (display_ == EGL_NO_DISPLAY ||
        !eglInitialize(display_, nullptr, nullptr) ||
        !eglBindAPI(EGL_OPENGL_ES_API)) return false;
    EGLint attributes[] = {
        EGL_SURFACE_TYPE, EGL_WINDOW_BIT | EGL_PBUFFER_BIT,
        EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT, EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8,
        EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8, EGL_NONE};
    EGLint count = 0;
    can_gallery_ = eglChooseConfig(display_, attributes, &config_, 1, &count) && count == 1;
    if (!can_gallery_) {
      // A device without pbuffer support can still use the curated viewer.
      attributes[1] = EGL_WINDOW_BIT;
      if (!eglChooseConfig(display_, attributes, &config_, 1, &count) || count != 1) {
        return false;
      }
    }
    const EGLint version[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
    context_ = eglCreateContext(display_, config_, EGL_NO_CONTEXT, version);
    surface_ = eglCreateWindowSurface(display_, config_, window_, nullptr);
    if (context_ == EGL_NO_CONTEXT || surface_ == EGL_NO_SURFACE || !select(surface_)) {
      return false;
    }
    current_ = true;
    engine_ = makeEngine();
    if (!engine_) return false;
    eglSwapInterval(display_, 1);
    return setPreset(preset, false);
  }

  bool setPreset(const char* id, bool animate) {
    const char* data = ocf::labs::presetData(id);
    if (!engine_ || !data || !select(surface_)) return false;
    failed_preset_ = false;
    // Separate engines never share preset feedback or a crossfade.
    projectm_load_preset_data(engine_, data, animate && !gallery_selected_);
    // If creation/initialization fails, projectM leaves the previous preset in
    // place. Reject the change without treating the working surface as fatal.
    const bool loaded = !failed_preset_;
    failed_preset_ = false;
    if (loaded) gallery_selected_ = false;
    return loaded;
  }

  bool setPackPreset(const std::string& presetPath, const std::string& textureDirectory,
                     bool animate) {
    if (!engine_ || !can_gallery_) return false;
    namespace fs = std::filesystem;
    // The Kotlin caller resolves catalog names exclusively through a verified
    // app-private Pack. Reject mismatched folders even on that internal API.
    const fs::path preset(presetPath);
    const fs::path textures(textureDirectory);
    if (!preset.is_absolute() || !textures.is_absolute() ||
        preset.extension() != ".milk" ||
        preset.parent_path().filename() != "Milkdrop-Original" ||
        textures.filename() != "textures" ||
        preset.parent_path().parent_path() != textures.parent_path() ||
        textures.parent_path().filename().string().substr(0, 10) != ".milkdrop-") return false;
    std::error_code error;
    if (!fs::is_regular_file(preset, error) || !fs::is_directory(textures, error)) return false;

    EGLint outputWidth = 0, outputHeight = 0;
    if (!eglQuerySurface(display_, surface_, EGL_WIDTH, &outputWidth) ||
        !eglQuerySurface(display_, surface_, EGL_HEIGHT, &outputHeight) ||
        !ocf::labs::fitsGalleryBuffer(outputWidth, outputHeight) ||
        !startGallery(outputWidth, outputHeight) || !select(raw_surface_)) return false;
    const auto previousTextures = texture_directory_;
    const bool textureChange = previousTextures != textureDirectory;
    bool loaded = false;
    try {
      if (textureChange) setTextureDirectory(textureDirectory);
      failed_preset_ = false;
      const bool transition = animate && gallery_selected_;
      projectm_load_preset_file(gallery_, presetPath.c_str(), transition);
      if (failed_preset_) {
        // Original MilkDrop joins numbered equation fragments before compiling.
        // Keep the input immutable, and never change existing compatible files.
        const auto source = ocf::labs::milkdrop_original::readPreset(presetPath);
        const auto fixed = source
            ? ocf::labs::milkdrop_original::restoreEquationContinuations(*source)
            : std::nullopt;
        if (fixed) {
          failed_preset_ = false;
          projectm_load_preset_data(gallery_, fixed->c_str(), transition);
        }
      }
      loaded = !failed_preset_;
    } catch (...) {
      // Keep the current renderable scene on local I/O/resource failures.
    }
    failed_preset_ = false;
    if (!loaded && textureChange && texture_directory_ != previousTextures) {
      setTextureDirectory(previousTextures);
    }
    if (!select(surface_)) return false;
    if (loaded) gallery_selected_ = true;
    return loaded;
  }

  bool render(const float* pcm, unsigned int frames) {
    if (!engine_ || failed_preset_) return false;
    EGLint width = 0, height = 0;
    if (!eglQuerySurface(display_, surface_, EGL_WIDTH, &width) ||
        !eglQuerySurface(display_, surface_, EGL_HEIGHT, &height) ||
        width <= 0 || height <= 0) return false;
    if (gallery_selected_) return renderGallery(width, height, pcm, frames);
    if (!select(surface_)) return false;
    if (width != width_ || height != height_) {
      projectm_set_window_size(engine_, width, height);
      width_ = width;
      height_ = height;
    }
    if (frames) projectm_pcm_add_float(engine_, pcm, frames, PROJECTM_STEREO);
    projectm_opengl_render_frame(engine_);
    return !failed_preset_ && glGetError() == GL_NO_ERROR &&
           eglSwapBuffers(display_, surface_);
  }

 private:
  bool select(EGLSurface destination) {
    return destination != EGL_NO_SURFACE &&
           eglMakeCurrent(display_, destination, destination, context_) == EGL_TRUE;
  }

  projectm_handle makeEngine() {
    auto instance = projectm_create();
    if (!instance) return nullptr;
    projectm_set_fps(instance, 30);
    projectm_set_hard_cut_enabled(instance, false);
    projectm_set_soft_cut_duration(instance, ocf::labs::kPresetTransitionSeconds);
    projectm_set_preset_switch_failed_event_callback(
        instance,
        [](const char*, const char*, void* context) {
          static_cast<ProjectMSurface*>(context)->failed_preset_ = true;
        },
        this);
    projectm_set_preset_locked(instance, true);
    return instance;
  }

  bool startGallery(EGLint width, EGLint height) {
    if (gallery_error_) return false;
    if (gallery_) return true;
    // Set pessimistically: on partial initialization, never attempt to use
    // any raw surface or release these context-owned resources concurrently.
    gallery_error_ = true;
    raw_width_ = width >= height ? 192 : (192 * width + height - 1) / height;
    raw_height_ = height >= width ? 192 : (192 * height + width - 1) / width;
    const EGLint pbuffer_attributes[] = {
        EGL_WIDTH, raw_width_, EGL_HEIGHT, raw_height_, EGL_NONE};
    raw_surface_ = eglCreatePbufferSurface(display_, config_, pbuffer_attributes);
    if (!select(raw_surface_)) return false;
    auto restoreWindow = [this]() { return select(surface_); };
    guard_ = std::make_unique<ocf::labs::GalleryOutputGuard>();
    if (!guard_->open(width, height)) {
      restoreWindow();
      return false;
    }
    glActiveTexture(GL_TEXTURE0);
    glGenTextures(1, &raw_texture_);
    glBindTexture(GL_TEXTURE_2D, raw_texture_);
    glTexStorage2D(GL_TEXTURE_2D, 1, GL_RGBA8, raw_width_, raw_height_);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    if (!raw_texture_ || glGetError() != GL_NO_ERROR) {
      restoreWindow();
      return false;
    }
    gallery_ = makeEngine();
    if (!gallery_) {
      restoreWindow();
      return false;
    }
    projectm_set_window_size(gallery_, raw_width_, raw_height_);
    failed_preset_ = false;
    if (!restoreWindow()) return false;
    gallery_error_ = false;
    return true;
  }

  bool renderGallery(EGLint width, EGLint height, const float* pcm, unsigned int frames) {
    // projectM's GLES renderer binds framebuffer zero internally. For
    // gallery presets zero always means an offscreen pbuffer, never the
    // Android Flutter-visible Surface. Only the guard may draw there.
    if (!gallery_ || gallery_error_ || !guard_ ||
        !ocf::labs::fitsGalleryBuffer(width, height) || !select(raw_surface_)) return false;
    if (frames) projectm_pcm_add_float(gallery_, pcm, frames, PROJECTM_STEREO);
    projectm_opengl_render_frame(gallery_);
    if (failed_preset_ || glGetError() != GL_NO_ERROR) return false;
    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, raw_texture_);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, 0);
    glReadBuffer(GL_BACK);
    glCopyTexSubImage2D(
        GL_TEXTURE_2D, 0, 0, 0, 0, 0, raw_width_, raw_height_);
    if (glGetError() != GL_NO_ERROR || !guard_->update(raw_texture_) || !select(surface_)) {
      return false;
    }
    return guard_->present(width, height) && eglSwapBuffers(display_, surface_);
  }

  void setTextureDirectory(const std::string& path) {
    const char* paths[] = {path.c_str()};
    projectm_set_texture_search_paths(gallery_, paths, path.empty() ? 0 : 1);
    texture_directory_ = path;
  }

  ANativeWindow* window_;
  std::string texture_directory_;
  EGLDisplay display_ = EGL_NO_DISPLAY;
  EGLSurface surface_ = EGL_NO_SURFACE, raw_surface_ = EGL_NO_SURFACE;
  EGLConfig config_{};
  EGLContext context_ = EGL_NO_CONTEXT;
  projectm_handle engine_ = nullptr, gallery_ = nullptr;
  std::unique_ptr<ocf::labs::GalleryOutputGuard> guard_;
  GLuint raw_texture_ = 0;
  EGLint width_ = 0, height_ = 0, raw_width_ = 0, raw_height_ = 0;
  bool current_ = false, failed_preset_ = false;
  bool can_gallery_ = false, gallery_selected_ = false, gallery_error_ = false;
};

std::optional<std::string> pathFromUtf8(JNIEnv* env, jbyteArray value) {
  if (!value) return std::nullopt;
  const auto length = env->GetArrayLength(value);
  if (length <= 0 || length > 4096) return std::nullopt;
  std::string path(static_cast<size_t>(length), '\0');
  env->GetByteArrayRegion(value, 0, length, reinterpret_cast<jbyte*>(path.data()));
  if (env->ExceptionCheck() || path.find('\0') != std::string::npos) return std::nullopt;
  return path;
}

}  // namespace

extern "C" JNIEXPORT jlong JNICALL
Java_org_ocfproject_ocf_preview_LabsProjectMRenderer_nativeCreate(
    JNIEnv* env, jobject, jobject surface, jstring preset) {
  if (!surface || !preset || env->GetStringUTFLength(preset) > 7) return 0;
  auto window = ANativeWindow_fromSurface(env, surface);
  if (!window) return 0;
  auto renderer = std::make_unique<ProjectMSurface>(window);
  const auto* text = env->GetStringUTFChars(preset, nullptr);
  if (!text) return 0;
  const bool ready = renderer->open(text);
  env->ReleaseStringUTFChars(preset, text);
  return ready ? reinterpret_cast<jlong>(renderer.release()) : 0;
}

extern "C" JNIEXPORT jboolean JNICALL
Java_org_ocfproject_ocf_preview_LabsProjectMRenderer_nativeSetPreset(
    JNIEnv* env, jobject, jlong handle, jstring preset, jboolean animate) {
  if (!handle || !preset || env->GetStringUTFLength(preset) > 7) return JNI_FALSE;
  const auto* text = env->GetStringUTFChars(preset, nullptr);
  if (!text) return JNI_FALSE;
  const bool loaded = reinterpret_cast<ProjectMSurface*>(handle)->setPreset(
      text, animate == JNI_TRUE);
  env->ReleaseStringUTFChars(preset, text);
  return loaded ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT jboolean JNICALL
Java_org_ocfproject_ocf_preview_LabsProjectMRenderer_nativeSetPackPreset(
    JNIEnv* env, jobject, jlong handle, jbyteArray preset_path, jbyteArray texture_path,
    jboolean animate) {
  if (!handle) return JNI_FALSE;
  try {
    const auto preset = pathFromUtf8(env, preset_path);
    if (!preset) return JNI_FALSE;
    const auto textures = pathFromUtf8(env, texture_path);
    if (!textures) return JNI_FALSE;
    return reinterpret_cast<ProjectMSurface*>(handle)->setPackPreset(
        *preset, *textures, animate == JNI_TRUE) ? JNI_TRUE : JNI_FALSE;
  } catch (...) {
    // Never let a C++ allocation/filesystem exception cross a JNI boundary.
    return JNI_FALSE;
  }
}

extern "C" JNIEXPORT jboolean JNICALL
Java_org_ocfproject_ocf_preview_LabsProjectMRenderer_nativeRender(
    JNIEnv* env, jobject, jlong handle, jfloatArray samples, jint frames) {
  if (!handle || frames < 0 || frames > 512 ||
      (frames != 0 && (!samples || env->GetArrayLength(samples) < frames * 2))) {
    return JNI_FALSE;
  }
  std::array<float, 1024> pcm{};
  if (frames) env->GetFloatArrayRegion(samples, 0, frames * 2, pcm.data());
  if (env->ExceptionCheck()) return JNI_FALSE;
  return reinterpret_cast<ProjectMSurface*>(handle)->render(
      pcm.data(), static_cast<unsigned int>(frames)) ? JNI_TRUE : JNI_FALSE;
}

extern "C" JNIEXPORT void JNICALL
Java_org_ocfproject_ocf_preview_LabsProjectMRenderer_nativeDestroy(
    JNIEnv*, jobject, jlong handle) {
  delete reinterpret_cast<ProjectMSurface*>(handle);
}
