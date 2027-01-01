// SPDX-License-Identifier: Apache-2.0
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
#include "../../native/guided_desktop/proof_pixels.h"
#endif
#include "ocf_linux_guided_host.h"

#include <webkit2/webkit2.h>
#include <gtk/gtk.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <vector>

#include "protocol.h"
#include "guided_assets_manifest.h"

namespace {
using ocf::guided::Scene;
constexpr int kMaxViews=2;
constexpr uint32_t kMaxWidth=1920,kMaxHeight=1080;
struct Frame { uint32_t width,height; std::vector<uint8_t> rgba; };
struct Buffer { std::mutex mutex; std::unique_ptr<Frame> pending,presented;
  int64_t copy_calls=0,copy_missing=0,copy_presented=0; };
struct OcfGuidedTexture { FlPixelBufferTexture parent; Buffer* buffer; };
struct OcfGuidedTextureClass { FlPixelBufferTextureClass parent; };
G_DEFINE_TYPE(OcfGuidedTexture,ocf_guided_texture,fl_pixel_buffer_texture_get_type())
void ocf_guided_texture_init(OcfGuidedTexture* t){t->buffer=new Buffer;}
void ocf_guided_texture_class_init(OcfGuidedTextureClass* klass){
  G_OBJECT_CLASS(klass)->finalize=[](GObject* o){
    delete reinterpret_cast<OcfGuidedTexture*>(o)->buffer;
    G_OBJECT_CLASS(ocf_guided_texture_parent_class)->finalize(o);
  };
  FL_PIXEL_BUFFER_TEXTURE_CLASS(klass)->copy_pixels=[](
      FlPixelBufferTexture* t,const uint8_t** bytes,uint32_t* w,uint32_t* h,GError** error)->gboolean{
    auto* b=reinterpret_cast<OcfGuidedTexture*>(t)->buffer;
    std::lock_guard guard(b->mutex);
    ++b->copy_calls;
    if(b->pending){b->presented=std::move(b->pending);++b->copy_presented;}
    if(!b->presented){++b->copy_missing;g_set_error_literal(error,G_IO_ERROR,G_IO_ERROR_FAILED,"No guided frame");return FALSE;}
    *bytes=b->presented->rgba.data();*w=b->presented->width;*h=b->presented->height;return TRUE;
  };
}

FlValue* Get(FlValue* v,const char* k){
  return v&&fl_value_get_type(v)==FL_VALUE_TYPE_MAP?fl_value_lookup_string(v,k):nullptr;
}
std::optional<std::string> Str(FlValue* v,size_t max){
  if(!v||fl_value_get_type(v)!=FL_VALUE_TYPE_STRING)return std::nullopt;
  std::string s=fl_value_get_string(v);if(s.size()>max)return std::nullopt;return s;
}
std::optional<int64_t> Int(FlValue* v){
  if(!v||fl_value_get_type(v)!=FL_VALUE_TYPE_INT)return std::nullopt;
  return fl_value_get_int(v);
}
std::optional<double> Num(FlValue* v,double lo,double hi){
  if(!v)return std::nullopt;
  double n=0;
  if(fl_value_get_type(v)==FL_VALUE_TYPE_FLOAT)n=fl_value_get_float(v);
  else if(fl_value_get_type(v)==FL_VALUE_TYPE_INT)n=static_cast<double>(fl_value_get_int(v));
  else return std::nullopt;
  if(!std::isfinite(n)||n<lo||n>hi)return std::nullopt;
  return n;
}
std::optional<bool> Bool(FlValue* v){
  if(!v||fl_value_get_type(v)!=FL_VALUE_TYPE_BOOL)return std::nullopt;
  return fl_value_get_bool(v);
}
bool Keys(FlValue* v,std::initializer_list<const char*> keys){
  if(!v||fl_value_get_type(v)!=FL_VALUE_TYPE_MAP||fl_value_get_length(v)!=keys.size())return false;
  return std::all_of(keys.begin(),keys.end(),[v](const char* k){return Get(v,k)!=nullptr;});
}
std::optional<std::string> Json(FlValue* v) {
  g_autoptr(FlJsonMessageCodec) codec=fl_json_message_codec_new();
  g_autoptr(GBytes) bytes=fl_message_codec_encode_message(FL_MESSAGE_CODEC(codec),v,nullptr);
  if(!bytes)return std::nullopt;
  gsize n=0;const auto data=static_cast<const char*>(g_bytes_get_data(bytes,&n));
  if(n>ocf::guided::kMaxCommand)return std::nullopt;
  return std::string(data,n);
}
FlValue* Decode(const char* text){
  if(!text||strlen(text)>ocf::guided::kMaxCommand)return nullptr;
  g_autoptr(FlJsonMessageCodec) codec=fl_json_message_codec_new();
  g_autoptr(GBytes) bytes=g_bytes_new(text,strlen(text));
  FlValue* value=fl_message_codec_decode_message(FL_MESSAGE_CODEC(codec),bytes,nullptr);
  if(!value)return nullptr;
  auto type=fl_value_get_type(value);
  if(type==FL_VALUE_TYPE_NULL||type==FL_VALUE_TYPE_BOOL||type==FL_VALUE_TYPE_INT||type==FL_VALUE_TYPE_STRING)return value;
  fl_value_unref(value);return nullptr;
}
void Reply(FlMethodCall* c,bool ok){g_autoptr(FlValue) v=fl_value_new_bool(ok);fl_method_call_respond_success(c,v,nullptr);}
void Error(FlMethodCall* c){fl_method_call_respond_error(c,"guided_desktop_unavailable","Detailed desktop renderer unavailable",nullptr,nullptr);}
std::optional<std::string> ReadAsset(std::string_view name,std::string_view digest,size_t cap){
  // Installed bundle only, not cwd or a caller-provided path. Files must be
  // normal files, not symlink endpoints; the checked bytes match the build pin.
  g_autofree char* executable=g_file_read_link("/proc/self/exe",nullptr);
  if(!executable)return std::nullopt;
  g_autofree char* base=g_path_get_dirname(executable);
  const std::string path=std::string(base)+"/data/ocf_guided/"+std::string(name);
  int fd=open(path.c_str(),O_RDONLY|O_CLOEXEC|O_NOFOLLOW|O_NONBLOCK);
  if(fd<0)return std::nullopt;
  struct stat s{};
  if(fstat(fd,&s)||!S_ISREG(s.st_mode)||s.st_size<=0||static_cast<uint64_t>(s.st_size)>cap){
    close(fd);return std::nullopt;
  }
  std::string bytes;bytes.reserve(static_cast<size_t>(s.st_size));char buf[32768];
  for(;;){ssize_t n=read(fd,buf,sizeof(buf));if(n==0)break;
    if(n<0||bytes.size()+static_cast<size_t>(n)>cap){close(fd);return std::nullopt;}
    bytes.append(buf,static_cast<size_t>(n));
  }
  close(fd);
  if(bytes.size()!=static_cast<size_t>(s.st_size))return std::nullopt;
  g_autofree char* hash=g_compute_checksum_for_data(G_CHECKSUM_SHA256,
      reinterpret_cast<const guchar*>(bytes.data()),bytes.size());
  if(!hash||digest!=hash)return std::nullopt;
  return bytes;
}
std::optional<std::string> Document(Scene scene){
  const char* hash=scene==Scene::kModel?OCF_GUIDED_MODEL_SHA:
      scene==Scene::kBox?OCF_GUIDED_BOX_SHA:OCF_GUIDED_PATHS_SHA;
  auto html=ReadAsset(ocf::guided::AssetName(scene),hash,ocf::guided::kMaxDocument);
  auto bridge=ReadAsset("protocol.js",OCF_GUIDED_PROTOCOL_SHA,ocf::guided::kMaxCommand);
  if(!html||!bridge)return std::nullopt;
  return ocf::guided::AssembleDocument(*html,*bridge);
}

struct View : std::enable_shared_from_this<View> {
  int64_t id;
  Scene scene;
  std::string type,document,init;
  GtkWidget* window=nullptr;
  WebKitWebView* web=nullptr;
  WebKitWebContext* context=nullptr;
  OcfGuidedTexture* texture=nullptr;
  FlTextureRegistrar* registrar=nullptr;
  FlMethodChannel *channel=nullptr,*docs=nullptr;
  GCancellable* cancel=nullptr;
  guint tick=0;
  uint32_t width,height;
  bool closed=false,failed=false,initialized=false,seen_frame=false,init_pending=false,document_ready=false;
  gint64 last_init_probe=0;
  bool visible=true,snapshot_pending=false,navigated=false,registered=false,imagery_hidden=false;
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
  ocf::guided::ProofPixels proof;
  int64_t proof_inputs=0;
#endif
  unsigned capture_failures=0;
  // Proof-only bounded observations; no URL, exception text or pixels leave this host.
  int64_t scheme_served=0,load_event=-1,init_attempts=0,init_result=-1,
      failure_code=0,snapshot_attempts=0,snapshot_returns=0,snapshot_errors=0,
      no_allocation=0,last_surface_status=-1;
  int pressed=0;

  View(int64_t i,Scene s,std::string t,std::string doc,std::string script,uint32_t w,uint32_t h)
    :id(i),scene(s),type(std::move(t)),document(std::move(doc)),init(std::move(script)),width(w),height(h){}
  ~View(){Close();}
  static View* Self(gpointer p){return static_cast<View*>(p);}
  bool Open(FlEngine* engine){
    registrar=FL_TEXTURE_REGISTRAR(g_object_ref(fl_engine_get_texture_registrar(engine)));
    texture=reinterpret_cast<OcfGuidedTexture*>(g_object_new(ocf_guided_texture_get_type(),nullptr));
    if(!fl_texture_registrar_register_texture(registrar,FL_TEXTURE(texture))){
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
      TraceLifecycle("register-failed");
#endif
      return false;
    }
    registered=true;
    auto* messenger=fl_engine_get_binary_messenger(engine);
    g_autoptr(FlStandardMethodCodec) codec=fl_standard_method_codec_new();
    std::string name=type+"/"+std::to_string(id);
    channel=fl_method_channel_new(messenger,name.c_str(),FL_METHOD_CODEC(codec));
    fl_method_channel_set_method_call_handler(channel,[](FlMethodChannel*,FlMethodCall* call,gpointer p){
      Self(p)->Method(call);
    },this,nullptr);
    if(scene==Scene::kBox){
      name="org.ocfproject.ocf/desktop-guided-documents/"+std::to_string(id);
      docs=fl_method_channel_new(messenger,name.c_str(),FL_METHOD_CODEC(codec));
    }
    cancel=g_cancellable_new();
    context=webkit_web_context_new_ephemeral();
    // Custom synthetic origin serves one exact, hash-authenticated document.
    // CSP, no network-enabled UI, and policy denial prohibit external content.
    webkit_web_context_register_uri_scheme(context,"ocf-guided",[](WebKitURISchemeRequest* r,gpointer p){
      auto self=static_cast<std::weak_ptr<View>*>(p)->lock();
      if(!self||self->closed||self->failed||webkit_uri_scheme_request_get_web_view(r)!=self->web||
          std::string_view(webkit_uri_scheme_request_get_uri(r))!=ocf::guided::kLocalUri){
        g_autoptr(GError) err=g_error_new_literal(G_IO_ERROR,G_IO_ERROR_PERMISSION_DENIED,"Guided resource denied");
        webkit_uri_scheme_request_finish_error(r,err);return;
      }
      ++self->scheme_served;
      g_autoptr(GBytes) bytes=g_bytes_new(self->document.data(),self->document.size());
      g_autoptr(GInputStream) stream=g_memory_input_stream_new_from_bytes(bytes);
      webkit_uri_scheme_request_finish(r,stream,self->document.size(),"text/html");
    },new std::weak_ptr<View>(weak_from_this()),[](gpointer p){delete static_cast<std::weak_ptr<View>*>(p);});
    webkit_security_manager_register_uri_scheme_as_secure(webkit_web_context_get_security_manager(context),"ocf-guided");
    g_signal_connect(context,"download-started",G_CALLBACK(+[](WebKitWebContext*,WebKitDownload* download,gpointer){
      webkit_download_cancel(download);
    }),nullptr);
    window=gtk_offscreen_window_new();
    web=WEBKIT_WEB_VIEW(webkit_web_view_new_with_context(context));
    // A committed load is not a script-ready document. In the ordinary
    // Flutter app, evaluating at COMMITTED left the request pending until the
    // readiness deadline. Use the document-end signal as the normal trigger;
    // the exact local origin, successful real initialization and actual frame
    // remain independent requirements.
    auto* manager=webkit_web_view_get_user_content_manager(web);
    g_signal_connect(manager,"script-message-received::ocfGuidedDocumentReady",
      G_CALLBACK(+[](WebKitUserContentManager*,WebKitJavascriptResult* result,gpointer p){
        auto* self=Self(p);
        if(self->closed||self->failed||self->document_ready||!self->web)return;
        const char* uri=webkit_web_view_get_uri(self->web);
        auto* value=webkit_javascript_result_get_js_value(result);
        if(!uri||std::string_view(uri)!=ocf::guided::kLocalUri||
            !value||!jsc_value_is_boolean(value)||!jsc_value_to_boolean(value))return;
        self->document_ready=true;
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
        g_print("OCF_GUIDED_HOST_DOCUMENT ready\n");
#endif
        self->TryInitialize();
      }),this);
    if(!webkit_user_content_manager_register_script_message_handler(manager,"ocfGuidedDocumentReady"))
      return false;
    auto* ready_script=webkit_user_script_new(
      "if(location.href==='ocf-guided://local/index.html'&&"
      "typeof window.__ocfDesktopHost?.initialize==='function'){"
      "window.webkit.messageHandlers.ocfGuidedDocumentReady.postMessage(true);}",
      WEBKIT_USER_CONTENT_INJECT_TOP_FRAME,WEBKIT_USER_SCRIPT_INJECT_AT_DOCUMENT_END,nullptr,nullptr);
    webkit_user_content_manager_add_script(manager,ready_script);
    webkit_user_script_unref(ready_script);
    auto* settings=webkit_web_view_get_settings(web);
    auto setting=[settings](const char* name,gboolean value){
      if(g_object_class_find_property(G_OBJECT_GET_CLASS(settings),name))
        g_object_set(settings,name,value,nullptr);
    };
    setting("enable-javascript",TRUE);
    for(const char* name:{"enable-html5-local-storage","enable-html5-database",
        "enable-offline-web-application-cache","enable-plugins","enable-developer-extras",
        "javascript-can-open-windows-automatically","allow-file-access-from-file-urls",
        "allow-universal-access-from-file-urls","enable-media-stream"})
      setting(name,FALSE);
    setting("enable-webgl",TRUE);
    webkit_web_view_set_is_muted(web,TRUE);
    GdkRGBA bg{0.027,0.067,0.11,1.0};webkit_web_view_set_background_color(web,&bg);
    g_signal_connect(web,"decide-policy",G_CALLBACK(+[](WebKitWebView*,WebKitPolicyDecision* d,WebKitPolicyDecisionType t,gpointer p)->gboolean{
      auto* self=Self(p);
      if(t==WEBKIT_POLICY_DECISION_TYPE_NAVIGATION_ACTION&&!self->navigated){
        auto* action=webkit_navigation_policy_decision_get_navigation_action(WEBKIT_NAVIGATION_POLICY_DECISION(d));
        auto* req=webkit_navigation_action_get_request(action);
        if(req&&std::string_view(webkit_uri_request_get_uri(req))==ocf::guided::kLocalUri){
          self->navigated=true;webkit_policy_decision_use(d);return TRUE;
        }
      }
      if(t==WEBKIT_POLICY_DECISION_TYPE_RESPONSE){
        auto* response=WEBKIT_RESPONSE_POLICY_DECISION(d);
        auto* req=webkit_response_policy_decision_get_request(response);
        if(req&&std::string_view(webkit_uri_request_get_uri(req))==ocf::guided::kLocalUri){
          webkit_policy_decision_use(d);return TRUE;
        }
      }
      webkit_policy_decision_ignore(d);return TRUE;
    }),this);
    g_signal_connect(web,"permission-request",G_CALLBACK(+[](WebKitWebView*,WebKitPermissionRequest* request,gpointer)->gboolean{
      webkit_permission_request_deny(request);return TRUE;
    }),nullptr);
    g_signal_connect(web,"run-file-chooser",G_CALLBACK(+[](WebKitWebView*,WebKitFileChooserRequest* request,gpointer)->gboolean{
      webkit_file_chooser_request_cancel(request);return TRUE;
    }),nullptr);
    g_signal_connect(web,"create",G_CALLBACK(+[](WebKitWebView*,WebKitNavigationAction*,gpointer)->GtkWidget*{return nullptr;}),nullptr);
    g_signal_connect(web,"context-menu",G_CALLBACK(+[](WebKitWebView*,WebKitContextMenu*,GdkEvent*,WebKitHitTestResult*,gpointer)->gboolean{return TRUE;}),nullptr);
    g_signal_connect(web,"enter-fullscreen",G_CALLBACK(+[](WebKitWebView*,gpointer)->gboolean{return TRUE;}),nullptr);
    g_signal_connect(web,"load-failed",G_CALLBACK(+[](WebKitWebView*,WebKitLoadEvent,const gchar*,GError*,gpointer p)->gboolean{
      Self(p)->Fail(1);return TRUE;
    }),this);
    g_signal_connect(web,"web-process-terminated",G_CALLBACK(+[](WebKitWebView*,WebKitWebProcessTerminationReason,gpointer p){
      Self(p)->Fail(2);
    }),this);
    g_signal_connect(web,"load-changed",G_CALLBACK(+[](WebKitWebView*,WebKitLoadEvent event,gpointer p){
      auto* self=Self(p);
      self->load_event=static_cast<int64_t>(event);
      // LOAD_FINISHED is a valid fallback if the document-end message did
      // not arrive. Never evaluate against a merely committed document.
      self->TryInitialize();
    }),this);
    gtk_container_add(GTK_CONTAINER(window),GTK_WIDGET(web));
    Resize(width,height);gtk_widget_show_all(window);
    webkit_web_view_load_uri(web,ocf::guided::kLocalUri.data());
    tick=g_timeout_add(33,[](gpointer p)->gboolean{Self(p)->TryInitialize();Self(p)->Snapshot();return G_SOURCE_CONTINUE;},this);
    return true;
  }
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
  void TraceLifecycle(const char* phase){
    // Proof runner only: fixed counters, not document or error content.
    int64_t calls=0,missing=0,presented=0;
    if(texture){
      auto* b=texture->buffer;std::lock_guard guard(b->mutex);
      calls=b->copy_calls;missing=b->copy_missing;presented=b->copy_presented;
    }
    std::string values;
    for(int64_t value:{failure_code,scheme_served,load_event,init_attempts,init_result,
      static_cast<int64_t>(initialized),static_cast<int64_t>(visible),
      snapshot_attempts,snapshot_returns,snapshot_errors,
      static_cast<int64_t>(snapshot_pending),no_allocation,last_surface_status,
      static_cast<int64_t>(seen_frame),calls,missing,presented}){
      if(!values.empty())values+=",";
      values+=std::to_string(value);
    }
    g_printerr("OCF_GUIDED_HOST_LIFECYCLE %s %s\n",phase,values.c_str());
    int responsive=-1;
    if(web&&g_object_class_find_property(G_OBJECT_GET_CLASS(web),"is-web-process-responsive")){
      gboolean value=FALSE;g_object_get(web,"is-web-process-responsive",&value,nullptr);responsive=value?1:0;
    }
    g_printerr("OCF_GUIDED_HOST_DIMENSIONS %u,%u,%d,%d,%d\n",width,height,
       web?gtk_widget_get_allocated_width(GTK_WIDGET(web)):0,
       web?gtk_widget_get_allocated_height(GTK_WIDGET(web)):0,responsive);
  }
#endif
  void Fail(int64_t reason){
    if(closed||failed)return;
    failure_code=reason;failed=true;
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
    TraceLifecycle("native-fail");
#endif
    initialized=false;visible=false;
    if(window)gtk_widget_hide(window);
    if(web)webkit_web_view_stop_loading(web);
    if(channel)fl_method_channel_invoke_method(channel,"unavailable",nullptr,nullptr,nullptr,nullptr);
  }
  void Close(){
    if(closed)return;
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
    TraceLifecycle("close");
#endif
    closed=true;
    if(tick){g_source_remove(tick);tick=0;}
    if(cancel)g_cancellable_cancel(cancel);
    if(channel)fl_method_channel_set_method_call_handler(channel,nullptr,nullptr,nullptr);
    if(web){
      auto* manager=webkit_web_view_get_user_content_manager(web);
      g_signal_handlers_disconnect_by_data(manager,this);
      webkit_user_content_manager_unregister_script_message_handler(manager,"ocfGuidedDocumentReady");
      webkit_user_content_manager_remove_all_scripts(manager);
      g_signal_handlers_disconnect_by_data(web,this);
    }
    if(window)gtk_widget_destroy(window);
    window=nullptr;web=nullptr;
    if(registered&&texture&&registrar)fl_texture_registrar_unregister_texture(registrar,FL_TEXTURE(texture));
    g_clear_object(&texture);g_clear_object(&registrar);
    g_clear_object(&context);g_clear_object(&cancel);g_clear_object(&docs);g_clear_object(&channel);
  }
  void Resize(uint32_t w,uint32_t h){
    width=w;height=h;
    // Bootstrap an offscreen WebGL renderer at the proven native host size.
    // Retain the requested physical dimensions; expand immediately after the
    // actual JS bridge initializes, before any readiness/frame is admitted.
    uint32_t view_w=w,view_h=h;
    if(!initialized){
      const double scale=std::min(1.0,std::min(640.0/w,360.0/h));
      view_w=std::max(2u,static_cast<uint32_t>(w*scale));
      view_h=std::max(2u,static_cast<uint32_t>(h*scale));
    }
    if(web)gtk_widget_set_size_request(GTK_WIDGET(web),view_w,view_h);
    if(window)gtk_window_resize(GTK_WINDOW(window),view_w,view_h);
  }
  void Visibility(bool v){
    if(closed||failed||v==visible)return;
    visible=v;
    if(!v){
      pressed=0;
      if(initialized)if(auto s=ocf::guided::CommandScript(scene,"suspend","null"))Eval(*s,{});
    } else if(initialized)if(auto s=ocf::guided::CommandScript(scene,"resume","null"))Eval(*s,{});
  }
  void Eval(const std::string& script,std::function<void(FlValue*)> callback){
    if(closed||failed||!web){if(callback)callback(nullptr);return;}
    struct State{std::weak_ptr<View> view;std::function<void(FlValue*)> complete;};
    auto* state=new State{weak_from_this(),std::move(callback)};
    webkit_web_view_evaluate_javascript(web,script.c_str(),script.size(),nullptr,nullptr,cancel,
      [](GObject* object,GAsyncResult* result,gpointer p){
        std::unique_ptr<State> task(static_cast<State*>(p));
        g_autoptr(GError) error=nullptr;
        g_autoptr(JSCValue) value=webkit_web_view_evaluate_javascript_finish(WEBKIT_WEB_VIEW(object),result,&error);
        auto self=task->view.lock();
        g_autoptr(FlValue) decoded=nullptr;
        if(self&&!self->closed&&!self->failed&&value){
          g_autofree char* json=jsc_value_to_json(value,0);decoded=Decode(json);
        }
        if(task->complete)task->complete(decoded);
      },state);
  }
  void TryInitialize(){
    if(closed||failed||initialized||init_pending||!web||
        load_event<WEBKIT_LOAD_COMMITTED||
        (!document_ready&&load_event!=WEBKIT_LOAD_FINISHED))return;
    const auto now=g_get_monotonic_time();
    if(last_init_probe&&now-last_init_probe<250000)return;
    last_init_probe=now;init_pending=true;++init_attempts;
    // Null means the fixed document's bridge is not present yet; the
    // existing bounded UI readiness deadline remains authoritative.
    const bool probe_finished=load_event==WEBKIT_LOAD_FINISHED;
    auto weak=weak_from_this();
    Eval("typeof window.__ocfDesktopHost?.initialize === 'function' ? ("+init+") : null",
      [weak,probe_finished](FlValue* value){
        if(auto view=weak.lock()){
          view->init_pending=false;
          if(view->closed||view->failed)return;
          auto result=Bool(value);
          if(result){
            view->init_result=*result?1:0;
            if(*result){view->initialized=true;view->Resize(view->width,view->height);}
            else view->Fail(3);
          }else if(probe_finished){
            view->init_result=0;view->Fail(3);
          }
        }
      });
  }
  void Method(FlMethodCall* call){
    if(closed||failed){Error(call);return;}
    const std::string method=fl_method_call_get_name(call);
    auto* arg=fl_method_call_get_args(call);
    if(scene==Scene::kBox&&(method=="saveDesign"||method=="restoreDesign"||method=="exportDesign"||
       method=="importDesign"||method=="saveDesignAndWait"||method=="restoreDesignAndWait")){
      if(!initialized||!docs||(arg&&fl_value_get_type(arg)!=FL_VALUE_TYPE_NULL)){Reply(call,false);return;}
      const char* kind=method=="saveDesign"||method=="saveDesignAndWait"?"save":
        method=="restoreDesign"||method=="restoreDesignAndWait"?"restore":method=="exportDesign"?"export":"import";
      g_autoptr(FlValue) value=fl_value_new_string(kind);
      fl_method_channel_invoke_method(docs,"operate",value,cancel,[](GObject* o,GAsyncResult* r,gpointer p){
        auto* original=FL_METHOD_CALL(p);
        g_autoptr(FlMethodResponse) response=fl_method_channel_invoke_method_finish(FL_METHOD_CHANNEL(o),r,nullptr);
        Reply(original,response&&Bool(fl_method_response_get_result(response,nullptr)).value_or(false));
        g_object_unref(original);
      },g_object_ref(call));return;
    }
    if(!ocf::guided::IsCommand(scene,method)){fl_method_call_respond_not_implemented(call,nullptr);return;}
    if(method=="ready"&&(!initialized||!seen_frame)){Reply(call,false);return;}
    if(!initialized||(!visible&&method!="pause"&&method!="suspend"&&method!="resume"&&method!="ready")){
      if(method=="status"||method=="snapshot"||method=="state"||method=="takeRequest"||method=="receiveResult"||method=="designChunk")fl_method_call_respond_success(call,nullptr,nullptr);
      else Reply(call,false);return;
    }
    auto data=Json(arg);
    auto script=data?ocf::guided::CommandScript(scene,method,*data):std::nullopt;
    if(!script){Reply(call,false);return;}
    if(!visible&&method=="resume"){Reply(call,true);return;}
    auto* retained=FL_METHOD_CALL(g_object_ref(call));
    const auto hide=method=="hide"?Bool(arg):std::nullopt;
    auto weak=weak_from_this();
    Eval(*script,[retained,weak,hide](FlValue* value){
      if(hide&&Bool(value).value_or(false))if(auto view=weak.lock()){
        view->imagery_hidden=*hide;if(*hide)view->ClearFrame();
      }
      if(value)fl_method_call_respond_success(retained,value,nullptr);
      else Reply(retained,false);
      g_object_unref(retained);
    });
  }
  void Snapshot(){
    if(closed||failed||!initialized||!visible||imagery_hidden||snapshot_pending||!web)return;
    // Do not admit bootstrap pixels as the requested ordinary-app frame.
    if(!seen_frame&&(gtk_widget_get_allocated_width(GTK_WIDGET(web))!=static_cast<int>(width)||
        gtk_widget_get_allocated_height(GTK_WIDGET(web))!=static_cast<int>(height))){++no_allocation;return;}
    snapshot_pending=true;++snapshot_attempts;
    auto* weak=new std::weak_ptr<View>(weak_from_this());
    webkit_web_view_get_snapshot(web,WEBKIT_SNAPSHOT_REGION_VISIBLE,WEBKIT_SNAPSHOT_OPTIONS_NONE,cancel,
      [](GObject* object,GAsyncResult* result,gpointer p){
        std::unique_ptr<std::weak_ptr<View>> ctx(static_cast<std::weak_ptr<View>*>(p));
        g_autoptr(GError) error=nullptr;
        cairo_surface_t* surface=webkit_web_view_get_snapshot_finish(WEBKIT_WEB_VIEW(object),result,&error);
        auto self=ctx->lock();if(self){self->snapshot_pending=false;
          ++self->snapshot_returns;self->last_surface_status=surface?static_cast<int64_t>(cairo_surface_status(surface)):-1;
          if(!surface||cairo_surface_status(surface)!=CAIRO_STATUS_SUCCESS)++self->snapshot_errors;
        }
        if(self&&!self->closed&&!self->failed&&self->visible&&!self->imagery_hidden){
          if(surface&&cairo_surface_status(surface)==CAIRO_STATUS_SUCCESS){
            self->Capture(surface);self->capture_failures=0;
          } else if(++self->capture_failures>=60)self->Fail(4);
        }
        if(surface)cairo_surface_destroy(surface);
      },weak);
  }
  void ClearFrame(){
    auto frame=std::make_unique<Frame>();frame->width=2;frame->height=2;frame->rgba.resize(16);
    {std::lock_guard guard(texture->buffer->mutex);texture->buffer->pending=std::move(frame);}
    fl_texture_registrar_mark_texture_frame_available(registrar,FL_TEXTURE(texture));
  }
  void Capture(cairo_surface_t* source){
    // Offscreen snapshot may have a device scale. Resample into the bounded
    // Flutter texture's physical pixel dimensions without painting Flutter UI.
    auto* surface=cairo_image_surface_create(CAIRO_FORMAT_ARGB32,width,height);
    if(cairo_surface_status(surface)!=CAIRO_STATUS_SUCCESS){cairo_surface_destroy(surface);Fail(5);return;}
    auto* cr=cairo_create(surface);
    double sw=static_cast<double>(gtk_widget_get_allocated_width(GTK_WIDGET(web))),
           sh=static_cast<double>(gtk_widget_get_allocated_height(GTK_WIDGET(web)));
    if(sw<1||sh<1){++no_allocation;cairo_destroy(cr);cairo_surface_destroy(surface);return;}
    cairo_scale(cr,width/sw,height/sh);cairo_set_operator(cr,CAIRO_OPERATOR_SOURCE);
    cairo_set_source_surface(cr,source,0,0);cairo_paint(cr);cairo_destroy(cr);cairo_surface_flush(surface);
    const auto* bytes=cairo_image_surface_get_data(surface);
    int stride=cairo_image_surface_get_stride(surface);
    auto frame=std::make_unique<Frame>();frame->width=width;frame->height=height;
    frame->rgba.resize(static_cast<size_t>(width)*height*4);
    for(uint32_t y=0;y<height;y++){
      const auto* row=reinterpret_cast<const uint32_t*>(bytes+y*stride);
      for(uint32_t x=0;x<width;x++){
        uint32_t c=row[x];auto off=(static_cast<size_t>(y)*width+x)*4;
        uint8_t a=c>>24;
        if(a){frame->rgba[off]=static_cast<uint8_t>(std::min(255u,(((c>>16)&255)*255u+a/2)/a));
          frame->rgba[off+1]=static_cast<uint8_t>(std::min(255u,(((c>>8)&255)*255u+a/2)/a));
          frame->rgba[off+2]=static_cast<uint8_t>(std::min(255u,((c&255)*255u+a/2)/a));}
        frame->rgba[off+3]=a;
      }
    }
    cairo_surface_destroy(surface);
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
    proof.Observe(frame->width,frame->height,frame->rgba);
#endif
    {std::lock_guard guard(texture->buffer->mutex);texture->buffer->pending=std::move(frame);}
    seen_frame=true;
    fl_texture_registrar_mark_texture_frame_available(registrar,FL_TEXTURE(texture));
  }
  bool Input(FlValue* args){
    if(!initialized||!visible||closed||failed||!web)return false;
    const auto kind=Str(Get(args,"kind"),16);
    auto* widget=GTK_WIDGET(web);auto* win=gtk_widget_get_window(widget);
    if(!kind||!win)return false;
    auto* seat=gdk_display_get_default_seat(gdk_window_get_display(win));
    if(!seat)return false;
    if(*kind=="keyDown"||*kind=="keyUp"){
      if(!Keys(args,{"id","kind","key","text","shift","control","alt","meta"}))return false;
      auto key=Str(Get(args,"key"),48),text=Str(Get(args,"text"),64);
      auto shift=Bool(Get(args,"shift")),ctrl=Bool(Get(args,"control")),alt=Bool(Get(args,"alt")),meta=Bool(Get(args,"meta"));
      if(!key||!text||!shift||!ctrl||!alt||!meta||(text->size()&&!g_utf8_validate(text->data(),text->size(),nullptr)))return false;
      const std::map<std::string,std::string> names={{"Arrow Left","Left"},{"Arrow Right","Right"},{"Arrow Up","Up"},{"Arrow Down","Down"},{"Backspace","BackSpace"},{"Enter","Return"},{"Tab","Tab"},{"Delete","Delete"},{"Home","Home"},{"End","End"},{"Space","space"},{"Page Up","Page_Up"},{"Page Down","Page_Down"}};
      auto name=names.find(*key);guint val=name!=names.end()?gdk_keyval_from_name(name->second.c_str()):0;
      if(!val&&!text->empty())val=gdk_unicode_to_keyval(g_utf8_get_char(text->c_str()));
      if(!val&&g_utf8_validate(key->data(),key->size(),nullptr)&&g_utf8_strlen(key->c_str(),-1)==1)val=gdk_unicode_to_keyval(g_utf8_get_char(key->c_str()));
      if(!val||val==GDK_KEY_VoidSymbol)return false;
      gtk_widget_grab_focus(widget);
      GdkEvent* ev=gdk_event_new(*kind=="keyDown"?GDK_KEY_PRESS:GDK_KEY_RELEASE);
      ev->key.window=GDK_WINDOW(g_object_ref(win));ev->key.send_event=TRUE;ev->key.time=GDK_CURRENT_TIME;
      ev->key.keyval=val;ev->key.state=(*shift?GDK_SHIFT_MASK:0)|(*ctrl?GDK_CONTROL_MASK:0)|(*alt?GDK_MOD1_MASK:0)|(*meta?GDK_META_MASK:0);
      ev->key.length=text->size();ev->key.string=g_strdup(text->c_str());
      gdk_event_set_device(ev,gdk_seat_get_keyboard(seat));gtk_widget_event(widget,ev);gdk_event_free(ev);return true;
    }
    auto x=Num(Get(args,"x"),0,1),y=Num(Get(args,"y"),0,1);
    auto button=Int(Get(args,"buttons")),down=Int(Get(args,"pressed"));
    if(!x||!y||!button||!down||*button<0||*button>7||*down<0||*down>7)return false;
    const double px=*x*std::max(1,gtk_widget_get_allocated_width(widget)-1),py=*y*std::max(1,gtk_widget_get_allocated_height(widget)-1);
    auto state=[](int b){return static_cast<guint>((b&1?GDK_BUTTON1_MASK:0)|(b&2?GDK_BUTTON3_MASK:0)|(b&4?GDK_BUTTON2_MASK:0));};
    GdkEvent* ev=nullptr;
    if(*kind=="down"||*kind=="up"||*kind=="cancel"){
      if(!Keys(args,{"id","kind","x","y","buttons","pressed"}))return false;
      int changed=*kind=="down"?static_cast<int>(*down)&~pressed:pressed&~static_cast<int>(*down);
      if(*kind=="cancel")changed=pressed;
      if(!changed)return true;
      for(auto b:{1,2,4})if(changed&b){
        ev=gdk_event_new(*kind=="down"?GDK_BUTTON_PRESS:GDK_BUTTON_RELEASE);
        ev->button.window=GDK_WINDOW(g_object_ref(win));ev->button.send_event=TRUE;ev->button.time=GDK_CURRENT_TIME;
        ev->button.x=px;ev->button.y=py;ev->button.state=state(pressed);
        ev->button.button=b==1?1:b==2?3:2;
        if(*kind=="down")gtk_widget_grab_focus(widget);
        gdk_event_set_device(ev,gdk_seat_get_pointer(seat));gtk_widget_event(widget,ev);gdk_event_free(ev);
        pressed=*kind=="down"?pressed|b:pressed&~b;
      }
      return true;
    }else if(*kind=="move"){
      if(!Keys(args,{"id","kind","x","y","buttons","pressed"}))return false;
      ev=gdk_event_new(GDK_MOTION_NOTIFY);ev->motion.window=GDK_WINDOW(g_object_ref(win));
      ev->motion.send_event=TRUE;ev->motion.time=GDK_CURRENT_TIME;ev->motion.x=px;ev->motion.y=py;ev->motion.state=state(pressed);
    }else if(*kind=="scroll"){
      if(!Keys(args,{"id","kind","x","y","buttons","pressed","dx","dy"}))return false;
      auto dx=Num(Get(args,"dx"),-1200,1200),dy=Num(Get(args,"dy"),-1200,1200);if(!dx||!dy)return false;
      ev=gdk_event_new(GDK_SCROLL);ev->scroll.window=GDK_WINDOW(g_object_ref(win));ev->scroll.send_event=TRUE;
      ev->scroll.time=GDK_CURRENT_TIME;ev->scroll.x=px;ev->scroll.y=py;ev->scroll.direction=GDK_SCROLL_SMOOTH;
      ev->scroll.delta_x=*dx/40;ev->scroll.delta_y=*dy/40;ev->scroll.state=state(pressed);
    }else return false;
    gdk_event_set_device(ev,gdk_seat_get_pointer(seat));gtk_widget_event(widget,ev);gdk_event_free(ev);return true;
  }
};

struct Host {
  FlEngine* engine;
  bool available;
  int64_t sequence=0;
  std::map<int64_t,std::shared_ptr<View>> views;
  explicit Host(FlEngine* e):engine(e),available(Document(Scene::kModel)&&Document(Scene::kBox)&&Document(Scene::kPaths)){}
  ~Host(){for(auto& item:views)item.second->Close();views.clear();}
  void Method(FlMethodCall* call){
    const std::string method=fl_method_call_get_name(call);auto* args=fl_method_call_get_args(call);
    #ifdef OCF_DESKTOP_GUIDED_HOST_PRODUCTION
    if(method=="productionCapability"){Reply(call,available);return;}
#elif defined(OCF_DESKTOP_GUIDED_HOST_PROOF)
    if(method=="capability"){Reply(call,available);return;}
#endif
    if(!available){Error(call);return;}
    if(method=="create"){
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
      g_printerr("OCF_GUIDED_HOST_CREATE request\n");
#endif
      if(!Keys(args,{"viewType","creationParams","width","height"})||views.size()>=kMaxViews){Error(call);return;}
      auto type=Str(Get(args,"viewType"),80);auto scene=type?ocf::guided::ParseScene(*type):std::nullopt;
      auto w=Int(Get(args,"width")),h=Int(Get(args,"height"));
      if(!scene||!w||*w<2||*w>kMaxWidth||!h||*h<2||*h>kMaxHeight){Error(call);return;}
      g_autoptr(FlValue) init=fl_value_new_map();
      fl_value_set_string_take(init,"viewType",fl_value_new_string(type->c_str()));
      fl_value_set_string_take(init,"creationParams",fl_value_ref(Get(args,"creationParams")));
      auto json=Json(init);auto script=json?ocf::guided::InitializeScript(*json):std::nullopt;
      auto doc=Document(*scene);
      if(!doc||!script){Error(call);return;}
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
      g_printerr("OCF_GUIDED_HOST_CREATE validated\n");
#endif
      auto v=std::make_shared<View>(++sequence,*scene,*type,std::move(*doc),std::move(*script),*w,*h);
      if(!v->Open(engine)){v->Close();Error(call);return;}
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
      g_printerr("OCF_GUIDED_HOST_CREATE opened\n");
#endif
      views.emplace(v->id,v);
      g_autoptr(FlValue) result=fl_value_new_map();
      fl_value_set_string_take(result,"id",fl_value_new_int(v->id));
      fl_value_set_string_take(result,"textureId",fl_value_new_int(fl_texture_get_id(FL_TEXTURE(v->texture))));
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
      g_printerr("OCF_GUIDED_HOST_CREATE reply\n");
#endif
      fl_method_call_respond_success(call,result,nullptr);return;
    }
    auto id=Int(method=="dispose"?args:Get(args,"id"));
    auto found=id?views.find(*id):views.end();
    if(found==views.end()){Error(call);return;}
    auto v=found->second;
    if(method=="dispose"){v->Close();views.erase(found);fl_method_call_respond_success(call,nullptr,nullptr);return;}
    if(method=="resize"&&Keys(args,{"id","width","height"})){
      auto w=Int(Get(args,"width")),h=Int(Get(args,"height"));
      if(w&&*w>=2&&*w<=kMaxWidth&&h&&*h>=2&&*h<=kMaxHeight){v->Resize(*w,*h);Reply(call,true);return;}
    }else if(method=="visibility"&&Keys(args,{"id","visible"})){
      if(auto visible=Bool(Get(args,"visible"))){v->Visibility(*visible);Reply(call,true);return;}
    }else if(method=="input"){bool accepted=v->Input(args);
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
      if(accepted)v->proof_inputs++;
#endif
      Reply(call,accepted);return;}
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
    else if(method=="proofEvidence"&&Keys(args,{"id"})){
      g_autoptr(FlValue) result=fl_value_new_map();
      auto put=[&](const char* k,int64_t n){fl_value_set_string_take(result,k,fl_value_new_int(n));};
      const auto& p=v->proof;
      put("frames",p.frames);put("changes",p.changes);put("width",p.width);put("height",p.height);
      put("samples",p.samples);put("nonblack",p.nonblack);put("varied",p.varied);put("inputs",v->proof_inputs);
      put("schemeServed",v->scheme_served);put("loadEvent",v->load_event);
      put("initAttempts",v->init_attempts);put("initResult",v->init_result);
      put("failedCode",v->failure_code);put("initialized",v->initialized?1:0);
      put("visible",v->visible?1:0);put("snapshotPending",v->snapshot_pending?1:0);
      put("snapshotAttempts",v->snapshot_attempts);put("snapshotReturns",v->snapshot_returns);
      put("snapshotErrors",v->snapshot_errors);put("consecutiveCaptureErrors",v->capture_failures);
      put("noAllocation",v->no_allocation);put("surfaceStatus",v->last_surface_status);
      if(v->web){
        auto* widget=GTK_WIDGET(v->web);
        put("mapped",gtk_widget_get_mapped(widget)?1:0);put("realized",gtk_widget_get_realized(widget)?1:0);
        put("allocatedWidth",gtk_widget_get_allocated_width(widget));put("allocatedHeight",gtk_widget_get_allocated_height(widget));
      }
      {auto* b=v->texture->buffer;std::lock_guard guard(b->mutex);
        put("copyCalls",b->copy_calls);put("copyMissing",b->copy_missing);put("copyPresented",b->copy_presented);}

      fl_method_call_respond_success(call,result,nullptr);return;
    }
#endif
    else if(method=="documentEvent"&&Keys(args,{"id","name","value"})&&v->scene==Scene::kBox){
      auto name=Str(Get(args,"name"),16);auto value=Get(args,"value");
      if(name&&((*name=="manual"&&fl_value_get_type(value)==FL_VALUE_TYPE_NULL)||
          (*name=="pickerActive"&&Bool(value).has_value()))){
        fl_method_channel_invoke_method(v->channel,name->c_str(),value,nullptr,nullptr,nullptr);Reply(call,true);return;
      }
    }
    Error(call);
  }
};
}  // namespace

FlMethodChannel* ocf_linux_attach_guided_host(FlEngine* engine){
  g_autoptr(FlStandardMethodCodec) codec=fl_standard_method_codec_new();
  auto* channel=fl_method_channel_new(fl_engine_get_binary_messenger(engine),ocf::guided::kChannel.data(),FL_METHOD_CODEC(codec));
  auto* host=new Host(engine);
  fl_method_channel_set_method_call_handler(channel,[](FlMethodChannel*,FlMethodCall* call,gpointer p){
    static_cast<Host*>(p)->Method(call);
  },host,[](gpointer p){delete static_cast<Host*>(p);});
  return channel;
}
