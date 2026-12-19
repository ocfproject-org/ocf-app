#include "ocf_linux_visualizer.h"
#include "ocf_linux_pack_channel.h"

#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES3/gl3.h>
#include <projectM-4/projectM.h>

#include "../../native/labs_projectm_presets.h"
#include "../../native/labs_milkdrop_original_compat.h"
#include <algorithm>
#include <array>
#include <chrono>
#include <condition_variable>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace {
constexpr char kChannel[] = "org.ocfproject.ocf.labs/visualizer";
struct Frame {
  uint32_t width, height;
  std::vector<uint8_t> rgba;
};
struct FrameBridge {
  std::mutex mutex;
  std::unique_ptr<Frame> pending, presented;
};
struct OcfTexture { FlPixelBufferTexture parent; FrameBridge* frames; };
struct OcfTextureClass { FlPixelBufferTextureClass parent; };
G_DEFINE_TYPE(OcfTexture, ocf_texture, fl_pixel_buffer_texture_get_type())
void ocf_texture_init(OcfTexture* self) { self->frames = new FrameBridge; }
void ocf_texture_class_init(OcfTextureClass* klass) {
  G_OBJECT_CLASS(klass)->finalize = [](GObject* self) {
    delete reinterpret_cast<OcfTexture*>(self)->frames;
    G_OBJECT_CLASS(ocf_texture_parent_class)->finalize(self);
  };
  FL_PIXEL_BUFFER_TEXTURE_CLASS(klass)->copy_pixels =
      [](FlPixelBufferTexture* self, const uint8_t** bytes, uint32_t* w,
         uint32_t* h, GError** error) -> gboolean {
    auto* frames = reinterpret_cast<OcfTexture*>(self)->frames;
    std::lock_guard guard(frames->mutex);
    if (frames->pending) frames->presented = std::move(frames->pending);
    if (!frames->presented) {
      g_set_error_literal(error, G_IO_ERROR, G_IO_ERROR_FAILED,
                          "No Linux visualizer frame yet");
      return FALSE;
    }
    const auto& frame = *frames->presented;
    *bytes = frame.rgba.data();
    *w = frame.width;
    *h = frame.height;
    return TRUE;
  };
}

struct Egl {
  EGLDisplay display = EGL_NO_DISPLAY;
  EGLContext context = EGL_NO_CONTEXT;
  EGLSurface surface = EGL_NO_SURFACE;
  projectm_handle engine = nullptr;
  bool failed_preset = false;
  ~Egl() {
    if (engine) projectm_destroy(engine);
    if (display == EGL_NO_DISPLAY) return;
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    if (surface != EGL_NO_SURFACE) eglDestroySurface(display, surface);
    if (context != EGL_NO_CONTEXT) eglDestroyContext(display, context);
    eglTerminate(display);
  }
  bool Open(uint32_t w, uint32_t h) {
    // Keep host Flutter Skia/GL display separate from our EGL worker.
    auto get_platform = reinterpret_cast<PFNEGLGETPLATFORMDISPLAYEXTPROC>(
        eglGetProcAddress("eglGetPlatformDisplayEXT"));
    if (!get_platform) return false;
    display = get_platform(EGL_PLATFORM_SURFACELESS_MESA,
                           EGL_DEFAULT_DISPLAY, nullptr);
    EGLint count = 0;
    EGLConfig cfg;
    const EGLint attrs[] = {EGL_SURFACE_TYPE, EGL_PBUFFER_BIT, EGL_RENDERABLE_TYPE,
        EGL_OPENGL_ES3_BIT, EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8,
        EGL_ALPHA_SIZE, 8, EGL_NONE};
    if (display == EGL_NO_DISPLAY || !eglInitialize(display, nullptr, nullptr) ||
        !eglBindAPI(EGL_OPENGL_ES_API) ||
        !eglChooseConfig(display, attrs, &cfg, 1, &count) || count == 0) return false;
    const EGLint ca[] = {EGL_CONTEXT_CLIENT_VERSION, 3, EGL_NONE};
    const EGLint sa[] = {EGL_WIDTH, EGLint(w), EGL_HEIGHT, EGLint(h), EGL_NONE};
    context = eglCreateContext(display, cfg, EGL_NO_CONTEXT, ca);
    surface = eglCreatePbufferSurface(display, cfg, sa);
    if (context == EGL_NO_CONTEXT || surface == EGL_NO_SURFACE ||
        !eglMakeCurrent(display, surface, surface, context)) return false;
    engine = projectm_create();
    if (!engine) return false;
    projectm_set_preset_locked(engine, true);
    projectm_set_hard_cut_enabled(engine, false);
    projectm_set_soft_cut_duration(engine, ocf::labs::kPresetTransitionSeconds);
    projectm_set_window_size(engine, w, h);
    projectm_set_preset_switch_failed_event_callback(engine,
        [](const char*, const char*, void* state) { *static_cast<bool*>(state)=true; },
        &failed_preset);
    return true;
  }
};

struct Renderer {
  FlTextureRegistrar* registrar;
  FlMethodChannel* channel;
  OcfTexture* texture = nullptr;
  std::mutex mutex;
  std::condition_variable ready;
  std::thread worker;
  bool stopping = false, animate = false, changed = false, failed = false;
  guint tick = 0;
  std::array<float,1024> pcm{};
  size_t samples = 0;
  std::string preset;
  std::optional<OcfLinuxPreset> next_original;
  std::optional<bool> selected;
  FlMethodCall* selection=nullptr;

  Renderer(FlTextureRegistrar* ref, FlMethodChannel* method)
      : registrar(FL_TEXTURE_REGISTRAR(g_object_ref(ref))), channel(method) {}
  ~Renderer() { Close(); g_object_unref(registrar); }
  int64_t Id() const { return fl_texture_get_id(FL_TEXTURE(texture)); }
  void Close() {
    if (tick) { g_source_remove(tick); tick = 0; }
    if (selection) {
      g_autoptr(FlValue) rejected=fl_value_new_bool(false);
      fl_method_call_respond_success(selection,rejected,nullptr);
      g_clear_object(&selection);
    }
    if (!texture) return;
    { std::lock_guard guard(mutex); stopping = true; }
    ready.notify_one();
    if (worker.joinable()) worker.join();
    fl_texture_registrar_unregister_texture(registrar, FL_TEXTURE(texture));
    g_clear_object(&texture);
  }
  bool Open(uint32_t w, uint32_t h, const char* initial) {
    Close();
    stopping = animate = changed = failed = false;
    samples = 0;
    next_original.reset();
    selected.reset();
    preset = initial;
    texture = reinterpret_cast<OcfTexture*>(g_object_new(ocf_texture_get_type(), nullptr));
    {
      auto* frames = texture->frames;
      frames->pending = std::make_unique<Frame>(Frame{w,h,std::vector<uint8_t>(w*h*4,255)});
      for (size_t i=0;i<frames->pending->rgba.size();i+=4)
        std::fill_n(frames->pending->rgba.data()+i,3,12);
    }
    if (!fl_texture_registrar_register_texture(registrar, FL_TEXTURE(texture))) {
      g_clear_object(&texture);
      return false;
    }
    try {
      worker = std::thread([this, w, h] {
        try {
          Run(w,h);
        } catch (...) {
          std::lock_guard guard(mutex);
          failed = true;
        }
      });
    } catch (...) {
      Close();
      return false;
    }
    tick = g_timeout_add(40, [](gpointer data) -> gboolean {
      auto& self = *static_cast<Renderer*>(data);
      {
        std::lock_guard guard(self.mutex);
        if (self.selection && self.selected) {
          g_autoptr(FlValue) result=fl_value_new_bool(*self.selected);
          fl_method_call_respond_success(self.selection,result,nullptr);
          g_clear_object(&self.selection);
          self.selected.reset();
        }
        if (self.failed) {
          if (self.selection) {
            g_autoptr(FlValue) failure=fl_value_new_bool(false);
            fl_method_call_respond_success(self.selection,failure,nullptr);
            g_clear_object(&self.selection);
          }
          self.tick = 0;
          g_autoptr(FlValue) id = fl_value_new_int(self.Id());
          fl_method_channel_invoke_method(self.channel, "surfaceFailed", id, nullptr, nullptr, nullptr);
          return G_SOURCE_REMOVE;
        }
      }
      bool frame_ready;
      { std::lock_guard guard(self.texture->frames->mutex);
        frame_ready = bool(self.texture->frames->pending); }
      if (frame_ready)
        fl_texture_registrar_mark_texture_frame_available(self.registrar, FL_TEXTURE(self.texture));
      return G_SOURCE_CONTINUE;
    }, this);
    return true;
  }
  void Run(uint32_t w, uint32_t h) {
    Egl egl;
    auto fail = [&] { std::lock_guard guard(mutex); failed = true; };
    if (!egl.Open(w,h)) { fail(); return; }
    std::string current, textures;
    std::vector<uint8_t> raw(w*h*4);
    bool first = true;
    for (;;) {
      std::array<float,1024> input{};
      size_t count = 0;
      std::string next;
      std::optional<OcfLinuxPreset> original;
      {
        std::unique_lock lock(mutex);
        ready.wait(lock,[&]{return stopping || first || changed || (animate && samples);});
        if (stopping) return;
        changed = false;
        next = preset;
        original = next_original;
        next_original.reset();
        if (animate) { count = samples; input = pcm; samples = 0; }
      }
      if (original) {
        bool accepted = false;
        auto set_textures=[&](const std::string& path){
          const char* roots[]={path.c_str()};
          projectm_set_texture_search_paths(egl.engine,roots,path.empty()?0:1);
        };
        try {
          if (textures!=original->textures) set_textures(original->textures);
          egl.failed_preset=false;
          projectm_load_preset_file(egl.engine,original->file.c_str(),false);
          if (egl.failed_preset) {
            using namespace ocf::labs::milkdrop_original;
            auto input=readPreset(original->file);
            auto patched=input?restoreEquationContinuations(*input):std::nullopt;
            if (patched) {
              egl.failed_preset=false;
              projectm_load_preset_data(egl.engine,patched->c_str(),false);
            }
          }
          accepted=!egl.failed_preset;
        } catch (...) {}
        if (accepted) { textures=original->textures; current.clear(); }
        else if (textures!=original->textures) set_textures(textures);
        egl.failed_preset=false;
        if (!accepted) {
          std::lock_guard guard(mutex);
          selected=false;
          continue;
        }
      } else if (current != next && !next.empty()) {
        projectm_load_preset_data(egl.engine, ocf::labs::presetData(next), !first);
        if (egl.failed_preset) { fail(); return; }
        current = std::move(next);
      }
      first = false;
      if (count) projectm_pcm_add_float(egl.engine,input.data(),count/2,PROJECTM_STEREO);
      projectm_opengl_render_frame(egl.engine);
      glBindFramebuffer(GL_READ_FRAMEBUFFER, 0);
      glReadPixels(0,0,w,h,GL_RGBA,GL_UNSIGNED_BYTE,raw.data());
      if (glGetError() != GL_NO_ERROR) { fail(); return; }
      auto frame = std::make_unique<Frame>(Frame{w,h,std::vector<uint8_t>(raw.size())});
      for (uint32_t y=0;y<h;++y)
        std::copy_n(raw.data()+(h-y-1)*w*4,w*4,frame->rgba.data()+y*w*4);
      for (size_t i=3;i<frame->rgba.size();i+=4) frame->rgba[i]=255;
      std::lock_guard guard(texture->frames->mutex);
      texture->frames->pending = std::move(frame);
      if (original) {
        std::lock_guard state(mutex);
        preset.clear();
        selected=true;
      }
    }
  }
};
FlValue* get(FlValue* arg, const char* key, FlValueType type) {
  if (!arg || fl_value_get_type(arg) != FL_VALUE_TYPE_MAP) return nullptr;
  auto* value = fl_value_lookup_string(arg,key);
  return value && fl_value_get_type(value)==type ? value : nullptr;
}
void on_method(FlMethodChannel*, FlMethodCall* call, gpointer data) {
  auto& self = *static_cast<Renderer*>(data);
  auto* arg = fl_method_call_get_args(call);
  const std::string method = fl_method_call_get_name(call);
  auto success = [&](FlValue* val=nullptr) {
    fl_method_call_respond_success(call,val,nullptr);
    if (val) fl_value_unref(val);
  };
  auto invalid = [&] { fl_method_call_respond_error(call,
      "visualizer-unavailable","Linux visualizer request unavailable",nullptr,nullptr); };
  if (method=="open") {
    auto* w = get(arg,"width",FL_VALUE_TYPE_INT);
    auto* h = get(arg,"height",FL_VALUE_TYPE_INT);
    auto* preset = get(arg,"preset",FL_VALUE_TYPE_STRING);
    if (!w || !h || !preset) return invalid();
    const auto pw = std::clamp<int64_t>(fl_value_get_int(w),1,1080);
    const auto ph = std::clamp<int64_t>(fl_value_get_int(h),1,1080);
    const auto scale = std::max({1.,pw/480.,ph/480.});
    auto* scene = fl_value_get_string(preset);
    if (!ocf::labs::presetData(scene) || !self.Open(
        std::max(1.,pw/scale),std::max(1.,ph/scale),scene)) return invalid();
    return success(fl_value_new_int(self.Id()));
  }
  if (method!="close" && method!="state" && method!="pcm" && method!="setPreset" && method!="setPackPreset")
    return static_cast<void>(fl_method_call_respond_not_implemented(call,nullptr));
  auto* id = get(arg, (method=="setPreset" || method=="setPackPreset") ? "textureId" : "id", FL_VALUE_TYPE_INT);
  if (!id || !self.texture || fl_value_get_int(id)!=self.Id()) return invalid();
  if (method=="close") { self.Close(); return success(); }
  if (method=="setPackPreset") {
    auto* name=get(arg,"name",FL_VALUE_TYPE_STRING);
    auto preset=name?ocf_linux_find_preset(fl_value_get_string(name)):std::nullopt;
    if (!preset || self.selection) return success(fl_value_new_bool(false));
    {
      std::lock_guard guard(self.mutex);
      if (self.failed) return success(fl_value_new_bool(false));
      self.selection=FL_METHOD_CALL(g_object_ref(call));
      self.next_original=std::move(preset);
      self.changed=true;
    }
    self.ready.notify_one();
    return;
  }
  {
    std::lock_guard guard(self.mutex);
    if (method=="state") {
      auto* state=get(arg,"animate",FL_VALUE_TYPE_BOOL);
      self.animate = state && fl_value_get_bool(state);
      if (!self.animate) self.samples=0;
    } else if (method=="pcm") {
      auto* pcm=get(arg,"samples",FL_VALUE_TYPE_FLOAT32_LIST);
      if (!pcm || fl_value_get_length(pcm)>self.pcm.size() ||
          (fl_value_get_length(pcm)%2)) return invalid();
      if (self.animate) {
        self.samples = fl_value_get_length(pcm);
        std::copy_n(fl_value_get_float32_list(pcm),self.samples,self.pcm.data());
      }
    } else {
      auto* value = get(arg,"preset",FL_VALUE_TYPE_STRING);
      if (!value || !ocf::labs::presetData(fl_value_get_string(value)))
        return success(fl_value_new_bool(false));
      self.preset = fl_value_get_string(value);
      self.changed = true;
    }
  }
  self.ready.notify_one();
  return success(method=="setPreset" ? fl_value_new_bool(true) : nullptr);
}
}
FlMethodChannel* ocf_linux_attach_visualizer(FlEngine* engine) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  auto* channel = fl_method_channel_new(fl_engine_get_binary_messenger(engine),
                                         kChannel, FL_METHOD_CODEC(codec));
  auto* renderer = new Renderer(fl_engine_get_texture_registrar(engine),channel);
  fl_method_channel_set_method_call_handler(channel,on_method,renderer,
      [](gpointer self){ delete static_cast<Renderer*>(self); });
  return channel;
}
