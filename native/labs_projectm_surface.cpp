// SPDX-License-Identifier: Apache-2.0
#include <EGL/egl.h>
#include <GLES3/gl3.h>
#include <android/native_window_jni.h>
#include <jni.h>
#include <projectM-4/projectM.h>

#include "labs_projectm_presets.h"

#include <array>
#include <memory>

namespace {

// Every instance belongs to a single Android render thread. Flutter and the
// audio engine do not call EGL through this object.
class ProjectMSurface final {
 public:
  explicit ProjectMSurface(ANativeWindow* window) : window_(window) {}
  ProjectMSurface(const ProjectMSurface&) = delete;
  ProjectMSurface& operator=(const ProjectMSurface&) = delete;

  ~ProjectMSurface() {
    if (engine_) projectm_destroy(engine_);
    if (display_ != EGL_NO_DISPLAY) {
      if (current_) {
        eglMakeCurrent(display_, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
      }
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
    const EGLint attributes[] = {
        EGL_SURFACE_TYPE, EGL_WINDOW_BIT, EGL_RENDERABLE_TYPE, EGL_OPENGL_ES3_BIT,
        EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8,
        EGL_NONE};
    EGLConfig config;
    EGLint count = 0;
    if (!eglChooseConfig(display_, attributes, &config, 1, &count) || count != 1) {
      return false;
    }
    const EGLint version[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
    context_ = eglCreateContext(display_, config, EGL_NO_CONTEXT, version);
    surface_ = eglCreateWindowSurface(display_, config, window_, nullptr);
    if (context_ == EGL_NO_CONTEXT || surface_ == EGL_NO_SURFACE ||
        !eglMakeCurrent(display_, surface_, surface_, context_)) return false;
    current_ = true;
    engine_ = projectm_create();
    if (!engine_) return false;
    eglSwapInterval(display_, 1);
    projectm_set_fps(engine_, 30);
    projectm_set_hard_cut_enabled(engine_, false);
    projectm_set_soft_cut_duration(engine_, ocf::labs::kPresetTransitionSeconds);
    projectm_set_preset_switch_failed_event_callback(
        engine_,
        [](const char*, const char*, void* context) {
          static_cast<ProjectMSurface*>(context)->failed_preset_ = true;
        },
        this);
    projectm_set_preset_locked(engine_, true);
    return setPreset(preset, false);
  }

  bool setPreset(const char* id, bool animate) {
    const char* data = ocf::labs::presetData(id);
    if (!engine_ || !data) return false;
    failed_preset_ = false;
    projectm_load_preset_data(engine_, data, animate);
    // If creation/initialization fails, projectM leaves the previous preset in
    // place. Reject the change without treating the working surface as fatal.
    const bool loaded = !failed_preset_;
    failed_preset_ = false;
    return loaded;
  }

  bool render(const float* pcm, unsigned int frames) {
    if (!engine_ || failed_preset_) return false;
    EGLint width = 0, height = 0;
    if (!eglQuerySurface(display_, surface_, EGL_WIDTH, &width) ||
        !eglQuerySurface(display_, surface_, EGL_HEIGHT, &height) ||
        width <= 0 || height <= 0) return false;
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
  ANativeWindow* window_;
  EGLDisplay display_ = EGL_NO_DISPLAY;
  EGLSurface surface_ = EGL_NO_SURFACE;
  EGLContext context_ = EGL_NO_CONTEXT;
  projectm_handle engine_ = nullptr;
  EGLint width_ = 0, height_ = 0;
  bool current_ = false, failed_preset_ = false;
};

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
