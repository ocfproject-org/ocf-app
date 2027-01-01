// SPDX-License-Identifier: Apache-2.0
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
#include "../../native/guided_desktop/proof_pixels.h"
#endif
#include "guided_desktop_host.h"

#include "protocol.h"
#include "guided_assets_manifest.h"
#include <windows.h>
#include <bcrypt.h>
#include <shlwapi.h>
#include <wincodec.h>
#include <wrl.h>
#include <WebView2.h>
#include <WebView2EnvironmentOptions.h>
// JsonObject::Insert and JsonArray::Append are Foundation.Collections
// consume methods; include their C++/WinRT definitions explicitly.
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Data.Json.h>

#include <flutter/method_channel.h>
#include <flutter/method_result_functions.h>
#include <flutter/plugin_registrar.h>
#include <flutter/standard_method_codec.h>
#include <flutter/texture_registrar.h>
#include <algorithm>
#include <atomic>
#include <cmath>
#include <filesystem>
#include <functional>
#include <iterator>
#include <stdexcept>
#include <map>
#include <mutex>
#include <optional>
#include <string>
#include <vector>

namespace ocf::guided {
namespace {
namespace wj=winrt::Windows::Data::Json;
using Microsoft::WRL::ComPtr;
using Microsoft::WRL::Callback;
using Value=flutter::EncodableValue;
using Map=flutter::EncodableMap;
using Channel=flutter::MethodChannel<Value>;
using Result=std::unique_ptr<flutter::MethodResult<Value>>;
using SharedResult=std::shared_ptr<flutter::MethodResult<Value>>;
constexpr uint32_t kMaxWidth=1920,kMaxHeight=1080;
constexpr size_t kMaxViews=2;
const Value* Get(const Value* args,const char* k){
  auto* m=args?std::get_if<Map>(args):nullptr;if(!m)return nullptr;
  auto i=m->find(Value(k));return i==m->end()?nullptr:&i->second;
}
bool Keys(const Value* v,std::initializer_list<const char*> keys){
  auto* m=v?std::get_if<Map>(v):nullptr;
  return m&&m->size()==keys.size()&&std::all_of(keys.begin(),keys.end(),[v](const char* k){return Get(v,k)!=nullptr;});
}
std::optional<std::string> Str(const Value* v,size_t cap){
  auto* s=v?std::get_if<std::string>(v):nullptr;
  if(!s||s->size()>cap||s->find('\0')!=std::string::npos)return std::nullopt;return *s;
}
std::optional<int64_t> Int(const Value* v){
  if(!v)return std::nullopt;if(auto* n=std::get_if<int32_t>(v))return *n;
  if(auto* n=std::get_if<int64_t>(v))return *n;return std::nullopt;
}
std::optional<double> Num(const Value* v,double lo,double hi){
  if(!v)return std::nullopt;
  double n=0;if(auto i=Int(v))n=static_cast<double>(*i);else if(auto* d=std::get_if<double>(v))n=*d;else return std::nullopt;
  if(!std::isfinite(n)||n<lo||n>hi)return std::nullopt;return n;
}
std::optional<bool> Bool(const Value* v){auto* b=v?std::get_if<bool>(v):nullptr;return b?std::optional<bool>(*b):std::nullopt;}
bool Null(const Value* v){return !v||std::holds_alternative<std::monostate>(*v);}
wj::IJsonValue JsonValue(const Value* v,int depth=0){
  if(depth>12)throw std::invalid_argument("guided depth");
  if(Null(v))return wj::JsonValue::CreateNullValue();
  if(auto b=Bool(v))return wj::JsonValue::CreateBooleanValue(*b);
  if(auto n=Num(v,-1e10,1e10))return wj::JsonValue::CreateNumberValue(*n);
  if(auto s=Str(v,kMaxCommand))return wj::JsonValue::CreateStringValue(winrt::to_hstring(*s));
  if(auto* m=std::get_if<Map>(v)){
    if(m->size()>64)throw std::invalid_argument("guided object bounds");
    wj::JsonObject o;
    for(auto& [k,x]:*m){auto key=Str(&k,80);if(!key)throw std::invalid_argument("guided key");o.Insert(winrt::to_hstring(*key),JsonValue(&x,depth+1));}
    return o;
  }
  if(auto* l=std::get_if<flutter::EncodableList>(v)){
    if(l->size()>64)throw std::invalid_argument("guided array bounds");wj::JsonArray a;
    for(auto& x:*l)a.Append(JsonValue(&x,depth+1));return a;
  }
  throw std::invalid_argument("guided type");
}
std::optional<std::string> Json(const Value* v){
  try{auto s=winrt::to_string(JsonValue(v).Stringify());if(s.size()<=kMaxCommand)return s;}
  catch(...){}return std::nullopt;
}
std::optional<Value> Decode(LPCWSTR raw){
  if(!raw||wcsnlen_s(raw,kMaxCommand+1)>kMaxCommand)return std::nullopt;
  try{
    auto v=wj::JsonValue::Parse(raw);
    switch(v.ValueType()){
      case wj::JsonValueType::Null:return Value();
      case wj::JsonValueType::Boolean:return Value(v.GetBoolean());
      case wj::JsonValueType::String:return Value(winrt::to_string(v.GetString()));
      case wj::JsonValueType::Number:{double n=v.GetNumber();if(std::floor(n)==n&&n>=0&&n<=16777216)return Value(static_cast<int32_t>(n));return std::nullopt;}
      default:return std::nullopt;
    }
  }catch(...){return std::nullopt;}
}

std::optional<std::string> Sha256(const std::string& bytes){
  BCRYPT_ALG_HANDLE provider=nullptr;BCRYPT_HASH_HANDLE hash=nullptr;
  if(BCryptOpenAlgorithmProvider(&provider,BCRYPT_SHA256_ALGORITHM,nullptr,0)<0)return std::nullopt;
  DWORD size=0,read=0;std::optional<std::string> result;
  if(BCryptGetProperty(provider,BCRYPT_OBJECT_LENGTH,reinterpret_cast<PUCHAR>(&size),sizeof(size),&read,0)>=0&&size<=65536){
    std::vector<unsigned char> object(size);unsigned char digest[32]{};
    if(BCryptCreateHash(provider,&hash,object.data(),size,nullptr,0,0)>=0&&
       BCryptHashData(hash,reinterpret_cast<PUCHAR>(const_cast<char*>(bytes.data())),static_cast<ULONG>(bytes.size()),0)>=0&&
       BCryptFinishHash(hash,digest,sizeof(digest),0)>=0){
      static constexpr char digits[]="0123456789abcdef";std::string hex;
      for(auto c:digest){hex+=digits[c>>4];hex+=digits[c&15];}result=hex;
    }
    if(hash)BCryptDestroyHash(hash);
  }
  BCryptCloseAlgorithmProvider(provider,0);return result;
}
std::optional<std::string> ReadAsset(std::string_view name,std::string_view digest,size_t cap){
  std::wstring exe(32768,L'\0');DWORD count=GetModuleFileNameW(nullptr,exe.data(),static_cast<DWORD>(exe.size()));
  if(!count||count>=exe.size())return std::nullopt;exe.resize(count);
  auto path=std::filesystem::path(exe).parent_path()/L"data"/L"ocf_guided"/winrt::to_hstring(std::string(name)).c_str();
  HANDLE f=CreateFileW(path.c_str(),GENERIC_READ,FILE_SHARE_READ,nullptr,OPEN_EXISTING,
       FILE_ATTRIBUTE_NORMAL|FILE_FLAG_OPEN_REPARSE_POINT,nullptr);
  if(f==INVALID_HANDLE_VALUE)return std::nullopt;
  BY_HANDLE_FILE_INFORMATION info{};LARGE_INTEGER length{};std::optional<std::string> data;
  if(GetFileInformationByHandle(f,&info)&&!(info.dwFileAttributes&(FILE_ATTRIBUTE_DIRECTORY|FILE_ATTRIBUTE_REPARSE_POINT))&&
      GetFileSizeEx(f,&length)&&length.QuadPart>0&&static_cast<uint64_t>(length.QuadPart)<=cap){
    std::string bytes(static_cast<size_t>(length.QuadPart),'\0');DWORD read=0;
    if(ReadFile(f,bytes.data(),static_cast<DWORD>(bytes.size()),&read,nullptr)&&static_cast<size_t>(read)==bytes.size()){
      auto hash=Sha256(bytes);if(hash&&*hash==digest)data=std::move(bytes);
    }
  }
  CloseHandle(f);return data;
}
std::optional<std::string> Document(Scene s){
  const char* digest=s==Scene::kModel?OCF_GUIDED_MODEL_SHA:s==Scene::kBox?OCF_GUIDED_BOX_SHA:OCF_GUIDED_PATHS_SHA;
  auto html=ReadAsset(AssetName(s),digest,kMaxDocument);
  auto protocol=ReadAsset("protocol.js",OCF_GUIDED_PROTOCOL_SHA,kMaxCommand);
  if(!html||!protocol)return std::nullopt;
  return AssembleDocument(*html,*protocol);
}
bool EvergreenRuntimeInstalled(){
  // Microsoft's documented Evergreen Runtime identity, not an Edge browser
  // preview fallback. Do not use process environment paths/flags injected by
  // another application.
  constexpr wchar_t path[]=L"Software\\Microsoft\\EdgeUpdate\\Clients\\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}";
  for(const wchar_t* key:{L"WEBVIEW2_BROWSER_EXECUTABLE_FOLDER",L"WEBVIEW2_USER_DATA_FOLDER",L"WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS",L"WEBVIEW2_RELEASE_CHANNEL_PREFERENCE"}){
    if(GetEnvironmentVariableW(key,nullptr,0))return false;
  }
  LPWSTR installed=nullptr;
  if(FAILED(GetAvailableCoreWebView2BrowserVersionString(nullptr,&installed))||!installed)return false;
  std::wstring version(installed);CoTaskMemFree(installed);
  for(auto root:{HKEY_CURRENT_USER,HKEY_LOCAL_MACHINE}){
    wchar_t pv[128]{};DWORD size=sizeof(pv);
    DWORD flags=RRF_RT_REG_SZ|(root==HKEY_LOCAL_MACHINE?RRF_SUBKEY_WOW6432KEY:0);
    if(RegGetValueW(root,path,L"pv",flags,nullptr,pv,&size)==ERROR_SUCCESS&&
        version==pv&&version!=L"0.0.0.0"&&!version.empty())return true;
  }
  return false;
}
std::optional<std::filesystem::path> PrivateProfile(){
  wchar_t base[32768]{};auto n=GetTempPathW(static_cast<DWORD>(std::size(base)),base);if(!n||n>=std::size(base))return std::nullopt;
  GUID id{};wchar_t text[40]{};if(FAILED(CoCreateGuid(&id))||!StringFromGUID2(id,text,40))return std::nullopt;
  auto p=std::filesystem::path(base)/(std::wstring(L"ocf-guided-desktop-")+text);
  if(!CreateDirectoryW(p.c_str(),nullptr))return std::nullopt;return p;
}
// Best effort cleanup of this precisely-created private directory only.
// Never recurse across a junction/reparse point; locked browser files remain
// a release-qualification failure, not permission to scan other profiles.
bool RemoveProfile(const std::filesystem::path& p){
  DWORD attr=GetFileAttributesW(p.c_str());if(attr==INVALID_FILE_ATTRIBUTES)return true;
  if(attr&FILE_ATTRIBUTE_REPARSE_POINT)return false;
  if(!(attr&FILE_ATTRIBUTE_DIRECTORY))return DeleteFileW(p.c_str())!=FALSE;
  std::error_code ec;std::filesystem::directory_iterator it(p,ec),end;
  if(ec)return false;
  bool ok=true;
  for(;it!=end;it.increment(ec)){if(ec)return false;ok=RemoveProfile(it->path())&&ok;}
  return RemoveDirectoryW(p.c_str())&&ok;
}

struct Frame{uint32_t width,height;std::vector<uint8_t> rgba;};
struct FrameStore:std::enable_shared_from_this<FrameStore>{
  std::mutex lock;
  std::shared_ptr<const Frame> frame;
  std::atomic<unsigned> leases{0};
  struct Lease{std::shared_ptr<FrameStore> store;std::shared_ptr<const Frame> frame;FlutterDesktopPixelBuffer buffer{};};
  void Publish(std::shared_ptr<const Frame> next){std::lock_guard guard(lock);frame=std::move(next);}
  const FlutterDesktopPixelBuffer* Copy(){
    std::shared_ptr<const Frame> f;{std::lock_guard guard(lock);f=frame;}
    if(!f)return nullptr;
    auto count=leases.load();do{if(count>=3)return nullptr;}while(!leases.compare_exchange_weak(count,count+1));
    auto* lease=new(std::nothrow) Lease{shared_from_this(),f,{}};if(!lease){--leases;return nullptr;}
    lease->buffer.buffer=f->rgba.data();lease->buffer.width=f->width;lease->buffer.height=f->height;
    lease->buffer.release_context=lease;lease->buffer.release_callback=[](void* l){auto* v=static_cast<Lease*>(l);--v->store->leases;delete v;};
    return &lease->buffer;
  }
};
std::shared_ptr<Frame> DecodeFrame(IStream* png){
  LARGE_INTEGER origin{};if(FAILED(png->Seek(origin,STREAM_SEEK_SET,nullptr)))return {};
  STATSTG stat{};if(FAILED(png->Stat(&stat,STATFLAG_NONAME))||stat.cbSize.QuadPart>12*1024*1024)return {};
  ComPtr<IWICImagingFactory> factory;
  ComPtr<IWICBitmapDecoder> decoder;ComPtr<IWICBitmapFrameDecode> source;ComPtr<IWICFormatConverter> converted;
  if(FAILED(CoCreateInstance(CLSID_WICImagingFactory,nullptr,CLSCTX_INPROC_SERVER,IID_PPV_ARGS(&factory)))||
     FAILED(factory->CreateDecoderFromStream(png,nullptr,WICDecodeMetadataCacheOnDemand,&decoder))||
     FAILED(decoder->GetFrame(0,&source)))return {};
  UINT w=0,h=0;if(FAILED(source->GetSize(&w,&h))||!w||!h||w>kMaxWidth||h>kMaxHeight)return {};
  if(FAILED(factory->CreateFormatConverter(&converted))||
     FAILED(converted->Initialize(source.Get(),GUID_WICPixelFormat32bppRGBA,WICBitmapDitherTypeNone,nullptr,0,WICBitmapPaletteTypeCustom)))return {};
  auto frame=std::make_shared<Frame>();frame->width=w;frame->height=h;frame->rgba.resize(static_cast<size_t>(w)*h*4);
  if(FAILED(converted->CopyPixels(nullptr,w*4,static_cast<UINT>(frame->rgba.size()),frame->rgba.data())))return {};
  return frame;
}

struct View:std::enable_shared_from_this<View>{
  int64_t id,texture_id=-1;Scene scene;std::string type,document,init;
  uint32_t width,height;
  flutter::TextureRegistrar* textures;
  std::shared_ptr<FrameStore> frames=std::make_shared<FrameStore>();
  std::shared_ptr<flutter::TextureVariant> texture;
  std::unique_ptr<Channel> channel,docs;
  HWND window=nullptr;
  ComPtr<ICoreWebView2Environment> env;
  ComPtr<ICoreWebView2Controller> controller;
  ComPtr<ICoreWebView2> web;
  std::filesystem::path profile;
  bool closed=false,failed=false,initialized=false,visible=true,imagery_hidden=false,seen_frame=false,pending=false,navigated=false;
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
  ocf::guided::ProofPixels proof;
  int64_t proof_inputs=0;
#endif
  unsigned capture_failures=0;int pressed=0;
  View(int64_t i,Scene s,std::string t,std::string doc,std::string script,uint32_t w,uint32_t h,flutter::TextureRegistrar* r)
    :id(i),scene(s),type(std::move(t)),document(std::move(doc)),init(std::move(script)),width(w),height(h),textures(r){}
  ~View(){Close();}
  static LRESULT CALLBACK WindowProc(HWND hwnd,UINT m,WPARAM w,LPARAM l){
    if(m==WM_NCCREATE){auto* cs=reinterpret_cast<CREATESTRUCTW*>(l);SetWindowLongPtrW(hwnd,GWLP_USERDATA,reinterpret_cast<LONG_PTR>(cs->lpCreateParams));}
    auto* view=reinterpret_cast<View*>(GetWindowLongPtrW(hwnd,GWLP_USERDATA));
    if(m==WM_TIMER&&w==1&&view){view->Snapshot();return 0;}
    if(m==WM_NCDESTROY)SetWindowLongPtrW(hwnd,GWLP_USERDATA,0);
    return DefWindowProcW(hwnd,m,w,l);
  }
  bool Open(flutter::BinaryMessenger* messenger){
    auto p=PrivateProfile();if(!p)return false;profile=*p;
    const auto store=frames;
    texture=std::make_shared<flutter::TextureVariant>(flutter::PixelBufferTexture([store](size_t,size_t){return store->Copy();}));
    texture_id=textures->RegisterTexture(texture.get());if(texture_id<0)return false;
    channel=std::make_unique<Channel>(messenger,type+"/"+std::to_string(id),&flutter::StandardMethodCodec::GetInstance());
    channel->SetMethodCallHandler([this](const auto& c,auto r){Method(c,std::move(r));});
    if(scene==Scene::kBox)docs=std::make_unique<Channel>(messenger,"org.ocfproject.ocf/desktop-guided-documents/"+std::to_string(id),&flutter::StandardMethodCodec::GetInstance());
    constexpr wchar_t name[]=L"OCF.Hidden.Guided.Snapshot";
    WNDCLASSW klass{};klass.lpfnWndProc=WindowProc;klass.hInstance=GetModuleHandleW(nullptr);klass.lpszClassName=name;
    if(!RegisterClassW(&klass)&&GetLastError()!=ERROR_CLASS_ALREADY_EXISTS)return false;
    // An off-desktop tool window is never active/visible to the listener.
    // CapturePreview must pass actual pixel/latency tests before admission.
    window=CreateWindowExW(WS_EX_TOOLWINDOW|WS_EX_NOACTIVATE,name,L"",WS_POPUP,
      GetSystemMetrics(SM_XVIRTUALSCREEN)-4096,GetSystemMetrics(SM_YVIRTUALSCREEN)-4096,width,height,nullptr,nullptr,klass.hInstance,this);
    if(!window)return false;
    ShowWindow(window,SW_SHOWNOACTIVATE);
    auto options=Microsoft::WRL::Make<CoreWebView2EnvironmentOptions>();
    if(!options||FAILED(options->put_AllowSingleSignOnUsingOSPrimaryAccount(FALSE))||
       FAILED(options->put_AdditionalBrowserArguments(L"--disable-background-networking --disable-sync --disable-component-update --no-first-run")))return false;
    auto weak=weak_from_this();
    HRESULT hr=CreateCoreWebView2EnvironmentWithOptions(nullptr,profile.c_str(),options.Get(),
      Callback<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler>([weak](HRESULT result,ICoreWebView2Environment* e)->HRESULT{
        auto self=weak.lock();if(!self||self->closed)return S_OK;
        if(FAILED(result)||!e){self->Fail();return S_OK;}
        self->env=e;ComPtr<ICoreWebView2Environment10> env10;ComPtr<ICoreWebView2ControllerOptions> opts;
        if(FAILED(self->env.As(&env10))||FAILED(env10->CreateCoreWebView2ControllerOptions(&opts))||
           FAILED(opts->put_IsInPrivateModeEnabled(TRUE))){self->Fail();return S_OK;}
        HRESULT create=env10->CreateCoreWebView2ControllerWithOptions(self->window,opts.Get(),
          Callback<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler>([weak](HRESULT result,ICoreWebView2Controller* c)->HRESULT{
            auto view=weak.lock();if(!view||view->closed){if(c)c->Close();return S_OK;}
            if(FAILED(result)||!c||!view->Configure(c))view->Fail();return S_OK;
          }).Get());
        if(FAILED(create))self->Fail();return S_OK;
      }).Get());
    if(FAILED(hr))return false;SetTimer(window,1,33,nullptr);return true;
  }
  bool Configure(ICoreWebView2Controller* c){
    controller=c;if(FAILED(c->get_CoreWebView2(&web))||!web)return false;
    ComPtr<ICoreWebView2Controller3> dpi;
    if(FAILED(controller.As(&dpi))||FAILED(dpi->put_ShouldDetectMonitorScaleChanges(FALSE))||
       FAILED(dpi->put_BoundsMode(COREWEBVIEW2_BOUNDS_MODE_USE_RAW_PIXELS))||
       FAILED(dpi->put_RasterizationScale(1.0)))return false;
    ComPtr<ICoreWebView2Settings> settings;if(FAILED(web->get_Settings(&settings)))return false;
    if(FAILED(settings->put_AreHostObjectsAllowed(FALSE))||FAILED(settings->put_IsWebMessageEnabled(FALSE))||
       FAILED(settings->put_AreDevToolsEnabled(FALSE))||FAILED(settings->put_AreDefaultContextMenusEnabled(FALSE))||
       FAILED(settings->put_AreDefaultScriptDialogsEnabled(FALSE))||FAILED(settings->put_IsStatusBarEnabled(FALSE))||
       FAILED(settings->put_IsZoomControlEnabled(FALSE)))return false;
    ComPtr<ICoreWebView2_8> w8;if(FAILED(web.As(&w8))||FAILED(w8->put_IsMuted(TRUE)))return false;
    auto weak=weak_from_this();EventRegistrationToken token{};
    if(FAILED(web->AddWebResourceRequestedFilter(L"*",COREWEBVIEW2_WEB_RESOURCE_CONTEXT_ALL))||
       FAILED(web->add_WebResourceRequested(Callback<ICoreWebView2WebResourceRequestedEventHandler>(
          [weak](ICoreWebView2*,ICoreWebView2WebResourceRequestedEventArgs* event)->HRESULT{
            auto self=weak.lock();if(!self||self->closed)return E_ABORT;
            ComPtr<ICoreWebView2WebResourceRequest> req;LPWSTR url=nullptr,method=nullptr;
            bool valid=SUCCEEDED(event->get_Request(&req))&&SUCCEEDED(req->get_Uri(&url))&&SUCCEEDED(req->get_Method(&method))&&
              url&&method&&std::wstring_view(url)==L"https://guided.ocf.invalid/index.html"&&std::wstring_view(method)==L"GET";
            CoTaskMemFree(url);CoTaskMemFree(method);
            ComPtr<IStream> body;if(valid)body.Attach(SHCreateMemStream(reinterpret_cast<const BYTE*>(self->document.data()),static_cast<UINT>(self->document.size())));
            ComPtr<ICoreWebView2WebResourceResponse> response;
            const auto headers=winrt::to_hstring(std::string("Content-Type: text/html; charset=UTF-8\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nContent-Security-Policy: ")+std::string(kCsp));
            HRESULT hr=self->env->CreateWebResourceResponse(body.Get(),valid&&body?200:403,valid&&body?L"OK":L"Forbidden",headers.c_str(),&response);
            if(FAILED(hr)||FAILED(event->put_Response(response.Get()))){self->Fail();return E_ABORT;}return S_OK;
          }).Get(),&token)))return false;
    if(FAILED(web->add_NavigationStarting(Callback<ICoreWebView2NavigationStartingEventHandler>(
        [weak](ICoreWebView2*,ICoreWebView2NavigationStartingEventArgs* e)->HRESULT{
          auto self=weak.lock();LPWSTR raw=nullptr;
          const bool allow=self&&!self->closed&&!self->navigated&&SUCCEEDED(e->get_Uri(&raw))&&raw&&
              std::wstring_view(raw)==L"https://guided.ocf.invalid/index.html";
          CoTaskMemFree(raw);if(allow)self->navigated=true;return e->put_Cancel(!allow);
        }).Get(),&token))||
       FAILED(web->add_NewWindowRequested(Callback<ICoreWebView2NewWindowRequestedEventHandler>(
         [](ICoreWebView2*,ICoreWebView2NewWindowRequestedEventArgs* e)->HRESULT{return e->put_Handled(TRUE);}).Get(),&token))||
       FAILED(web->add_PermissionRequested(Callback<ICoreWebView2PermissionRequestedEventHandler>(
         [](ICoreWebView2*,ICoreWebView2PermissionRequestedEventArgs* e)->HRESULT{return e->put_State(COREWEBVIEW2_PERMISSION_STATE_DENY);}).Get(),&token))||
       FAILED(web->add_ProcessFailed(Callback<ICoreWebView2ProcessFailedEventHandler>(
         [weak](ICoreWebView2*,ICoreWebView2ProcessFailedEventArgs*)->HRESULT{if(auto self=weak.lock())self->Fail();return S_OK;}).Get(),&token)))return false;
    ComPtr<ICoreWebView2_4> w4;if(FAILED(web.As(&w4))||FAILED(w4->add_DownloadStarting(Callback<ICoreWebView2DownloadStartingEventHandler>(
        [](ICoreWebView2*,ICoreWebView2DownloadStartingEventArgs* e)->HRESULT{e->put_Handled(TRUE);return e->put_Cancel(TRUE);}).Get(),&token)))return false;
    if(FAILED(web->add_NavigationCompleted(Callback<ICoreWebView2NavigationCompletedEventHandler>(
       [weak](ICoreWebView2*,ICoreWebView2NavigationCompletedEventArgs* e)->HRESULT{
         auto self=weak.lock();if(!self||self->closed)return S_OK;BOOL ok=FALSE;
         if(FAILED(e->get_IsSuccess(&ok))||!ok){self->Fail();return S_OK;}
         self->Eval(self->init,[weak](std::optional<Value> value){if(auto v=weak.lock()){
           if(value&&Bool(&*value).value_or(false))v->initialized=true;else v->Fail();
         }});return S_OK;
       }).Get(),&token)))return false;
    Resize(width,height);if(FAILED(controller->put_IsVisible(TRUE)))return false;
    return SUCCEEDED(web->Navigate(L"https://guided.ocf.invalid/index.html"));
  }
  void Fail(){if(closed||failed)return;failed=true;visible=false;
    if(controller)controller->put_IsVisible(FALSE);
    if(web)web->Stop();
    if(channel)channel->InvokeMethod("unavailable",std::make_unique<Value>());}
  void Close(){
    if(closed)return;closed=true;
    if(channel)channel->SetMethodCallHandler(nullptr);
    if(window)KillTimer(window,1);
    if(controller)controller->Close();
    web.Reset();controller.Reset();env.Reset();
    if(window){DestroyWindow(window);window=nullptr;}
    if(texture_id>=0){auto hold=texture;textures->UnregisterTexture(texture_id,[hold]{});texture_id=-1;}
    if(!profile.empty())RemoveProfile(profile);
    docs.reset();channel.reset();
  }
  void Resize(uint32_t w,uint32_t h){
    width=w;height=h;
    if(window)SetWindowPos(window,nullptr,0,0,w,h,SWP_NOMOVE|SWP_NOZORDER|SWP_NOACTIVATE);
    if(controller){RECT r{0,0,static_cast<LONG>(w),static_cast<LONG>(h)};controller->put_Bounds(r);}
  }
  void Visibility(bool v){
    if(closed||failed||v==visible)return;visible=v;pressed=0;
    if(initialized)if(auto script=CommandScript(scene,v?"resume":"suspend","null"))Eval(*script,{});
  }
  void Eval(const std::string& script,std::function<void(std::optional<Value>)> complete){
    if(closed||failed||!web){if(complete)complete(std::nullopt);return;}
    auto weak=weak_from_this();auto cb=std::make_shared<std::function<void(std::optional<Value>)>>(std::move(complete));
    const auto wide=winrt::to_hstring(script);
    HRESULT hr=web->ExecuteScript(wide.c_str(),Callback<ICoreWebView2ExecuteScriptCompletedHandler>(
      [weak,cb](HRESULT result,LPCWSTR value)->HRESULT{
        auto self=weak.lock();if(*cb){auto f=std::move(*cb);f(self&&!self->closed&&!self->failed&&SUCCEEDED(result)?Decode(value):std::nullopt);}return S_OK;
      }).Get());
    if(FAILED(hr)&&*cb){auto f=std::move(*cb);f(std::nullopt);}
  }
  void ClearFrame(){auto frame=std::make_shared<Frame>();frame->width=2;frame->height=2;frame->rgba.resize(16);frames->Publish(frame);textures->MarkTextureFrameAvailable(texture_id);}
  void Method(const flutter::MethodCall<Value>& call,Result result){
    if(closed||failed){result->Error("guided_desktop_unavailable");return;}
    const auto& m=call.method_name();auto* arg=call.arguments();
    if(scene==Scene::kBox&&(m=="saveDesign"||m=="restoreDesign"||m=="exportDesign"||m=="importDesign"||m=="saveDesignAndWait"||m=="restoreDesignAndWait")){
      if(!initialized||!docs||!Null(arg)){result->Success(Value(false));return;}
      const char* kind=m=="saveDesign"||m=="saveDesignAndWait"?"save":m=="restoreDesign"||m=="restoreDesignAndWait"?"restore":m=="exportDesign"?"export":"import";
      auto reply=SharedResult(std::move(result));
      docs->InvokeMethod("operate",std::make_unique<Value>(kind),
        std::make_unique<flutter::MethodResultFunctions<Value>>(
          [reply](const Value* v){reply->Success(Value(Bool(v).value_or(false)));},
          [reply](const std::string&,const std::string&,const Value*){reply->Success(Value(false));},
          [reply](){reply->Success(Value(false));}));
      return;
    }
    if(!IsCommand(scene,m)){result->NotImplemented();return;}
    if(m=="ready"&&(!initialized||!seen_frame)){result->Success(Value(false));return;}
    if(!initialized||(!visible&&m!="pause"&&m!="suspend"&&m!="resume"&&m!="ready")){
      if(m=="takeRequest"||m=="status"||m=="snapshot"||m=="state"||m=="designChunk"||m=="receiveResult")result->Success();
      else result->Success(Value(false));return;
    }
    if(!visible&&m=="resume"){result->Success(Value(true));return;}
    auto data=Json(arg);auto script=data?CommandScript(scene,m,*data):std::nullopt;
    if(!script){result->Success(Value(false));return;}
    auto reply=SharedResult(std::move(result));auto weak=weak_from_this();auto hide=m=="hide"?Bool(arg):std::nullopt;
    Eval(*script,[reply,weak,hide](std::optional<Value> value){
      if(hide&&value&&Bool(&*value).value_or(false))if(auto self=weak.lock()){self->imagery_hidden=*hide;if(*hide)self->ClearFrame();}
      if(value)reply->Success(*value);else reply->Success(Value(false));
    });
  }
  void Snapshot(){
    if(closed||failed||!initialized||!visible||imagery_hidden||pending||!web||frames->leases.load()>=3)return;
    ComPtr<IStream> stream;if(FAILED(CreateStreamOnHGlobal(nullptr,TRUE,&stream))){Fail();return;}
    pending=true;auto weak=weak_from_this();
    HRESULT hr=web->CapturePreview(COREWEBVIEW2_CAPTURE_PREVIEW_IMAGE_FORMAT_PNG,stream.Get(),
      Callback<ICoreWebView2CapturePreviewCompletedHandler>([weak,stream](HRESULT result)->HRESULT{
        auto self=weak.lock();if(!self||self->closed)return S_OK;self->pending=false;
        if(!self->visible||self->imagery_hidden||self->failed)return S_OK;
        auto frame=SUCCEEDED(result)?DecodeFrame(stream.Get()):nullptr;
        if(frame){
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
          self->proof.Observe(frame->width,frame->height,frame->rgba);
#endif
          self->frames->Publish(frame);self->seen_frame=true;self->capture_failures=0;self->textures->MarkTextureFrameAvailable(self->texture_id);}
        else if(++self->capture_failures>=60)self->Fail();
        return S_OK;
      }).Get());
    if(FAILED(hr)){pending=false;if(++capture_failures>=60)Fail();}
  }
  bool Input(const Value* args){
    if(!initialized||!visible||failed||closed||!web)return false;
    auto kind=Str(Get(args,"kind"),16);if(!kind)return false;
    // Only these two fixed DevTools input methods are used to send ordinary
    // input into this immutable offline WebView. The caller cannot choose an
    // arbitrary DevTools command, URL, target, or script.
    wj::JsonObject event;
    const wchar_t* api=nullptr;
    auto string=[&](const wchar_t* k,const std::string& s){event.Insert(k,wj::JsonValue::CreateStringValue(winrt::to_hstring(s)));};
    auto number=[&](const wchar_t* k,double n){event.Insert(k,wj::JsonValue::CreateNumberValue(n));};
    if(*kind=="keyDown"||*kind=="keyUp"){
      if(!Keys(args,{"id","kind","key","text","shift","control","alt","meta"}))return false;
      auto key=Str(Get(args,"key"),48),text=Str(Get(args,"text"),64);
      auto shift=Bool(Get(args,"shift")),ctrl=Bool(Get(args,"control")),alt=Bool(Get(args,"alt")),meta=Bool(Get(args,"meta"));
      if(!key||!text||!shift||!ctrl||!alt||!meta)return false;
      const std::map<std::string,std::pair<std::string,int>> named={{"Arrow Left",{"ArrowLeft",VK_LEFT}},{"Arrow Right",{"ArrowRight",VK_RIGHT}},{"Arrow Up",{"ArrowUp",VK_UP}},{"Arrow Down",{"ArrowDown",VK_DOWN}},{"Tab",{"Tab",VK_TAB}},{"Backspace",{"Backspace",VK_BACK}},{"Delete",{"Delete",VK_DELETE}},{"Enter",{"Enter",VK_RETURN}},{"Home",{"Home",VK_HOME}},{"End",{"End",VK_END}},{"Page Up",{"PageUp",VK_PRIOR}},{"Page Down",{"PageDown",VK_NEXT}}};
      auto named_key=named.find(*key);if(named_key==named.end()&&text->empty()&&key->size()!=1)return false;
      const bool up=*kind=="keyUp";string(L"type",up?"keyUp":text->empty()?"rawKeyDown":"keyDown");
      string(L"key",named_key!=named.end()?named_key->second.first:text->empty()?*key:*text);
      if(named_key!=named.end())number(L"windowsVirtualKeyCode",named_key->second.second);
      number(L"modifiers",(*alt?1:0)|(*ctrl?2:0)|(*meta?4:0)|(*shift?8:0));
      if(!up&&!text->empty()&&!*ctrl&&!*alt&&!*meta)string(L"text",*text);
      api=L"Input.dispatchKeyEvent";
    }else{
      auto x=Num(Get(args,"x"),0,1),y=Num(Get(args,"y"),0,1);
      auto buttons=Int(Get(args,"buttons")),down=Int(Get(args,"pressed"));
      if(!x||!y||!buttons||!down||*buttons<0||*buttons>7||*down<0||*down>7)return false;
      number(L"x",*x*(width-1));number(L"y",*y*(height-1));number(L"buttons",static_cast<double>(*down));
      if(*kind=="scroll"){
        if(!Keys(args,{"id","kind","x","y","buttons","pressed","dx","dy"}))return false;
        auto dx=Num(Get(args,"dx"),-1200,1200),dy=Num(Get(args,"dy"),-1200,1200);if(!dx||!dy)return false;
        string(L"type","mouseWheel");number(L"deltaX",*dx);number(L"deltaY",*dy);string(L"button","none");
      }else{
        if(!Keys(args,{"id","kind","x","y","buttons","pressed"}))return false;
        if(*kind=="move"){string(L"type","mouseMoved");string(L"button","none");}
        else if(*kind=="down"||*kind=="up"||*kind=="cancel"){
          int changed=*kind=="down"?static_cast<int>(*down)&~pressed:pressed&~static_cast<int>(*down);
          if(*kind=="cancel")changed=pressed;
          if(!changed)return true;string(L"type",*kind=="down"?"mousePressed":"mouseReleased");
          string(L"button",changed&1?"left":changed&2?"right":"middle");number(L"clickCount",1);
          pressed=static_cast<int>(*down);
        }else return false;
      }
      api=L"Input.dispatchMouseEvent";
    }
    return SUCCEEDED(web->CallDevToolsProtocolMethod(api,event.Stringify().c_str(),
        Callback<ICoreWebView2CallDevToolsProtocolMethodCompletedHandler>([](HRESULT,LPCWSTR)->HRESULT{return S_OK;}).Get()));
  }
};
}  // namespace

struct WindowsHost::Impl{
  std::unique_ptr<flutter::PluginRegistrar> registrar;
  flutter::TextureRegistrar* textures=nullptr;
  std::unique_ptr<Channel> channel;
  std::map<int64_t,std::shared_ptr<View>> views;
  bool available=false;
  int64_t sequence=0;
  ~Impl(){if(channel)channel->SetMethodCallHandler(nullptr);for(auto& entry:views)entry.second->Close();views.clear();}
  bool Attach(flutter::FlutterEngine* engine){
    auto plugin=engine->GetRegistrarForPlugin("OCFGuidedDesktopHost");if(!plugin)return false;
    registrar=std::make_unique<flutter::PluginRegistrar>(plugin);textures=registrar->texture_registrar();if(!textures)return false;
    available=EvergreenRuntimeInstalled()&&Document(Scene::kModel)&&Document(Scene::kBox)&&Document(Scene::kPaths);
    channel=std::make_unique<Channel>(registrar->messenger(),std::string(kChannel),&flutter::StandardMethodCodec::GetInstance());
    channel->SetMethodCallHandler([this](const auto& c,auto r){
      try{Method(c,r.get());}catch(...){r->Error("guided_desktop_unavailable");}
    });
    return true;
  }
  void Method(const flutter::MethodCall<Value>& c,flutter::MethodResult<Value>* r){
    const auto& m=c.method_name();auto* a=c.arguments();
    #ifdef OCF_DESKTOP_GUIDED_HOST_PRODUCTION
    if(m=="productionCapability"){r->Success(Value(available));return;}
#elif defined(OCF_DESKTOP_GUIDED_HOST_PROOF)
    if(m=="capability"){r->Success(Value(available));return;}
#endif
    if(!available){r->Error("guided_desktop_unavailable");return;}
    if(m=="create"){
      if(!Keys(a,{"viewType","creationParams","width","height"})||views.size()>=kMaxViews){r->Error("guided_desktop_bounds");return;}
      auto type=Str(Get(a,"viewType"),80);auto scene=type?ParseScene(*type):std::nullopt;
      auto w=Int(Get(a,"width")),h=Int(Get(a,"height"));
      if(!scene||!w||*w<2||*w>kMaxWidth||!h||*h<2||*h>kMaxHeight){r->Error("guided_desktop_bounds");return;}
      Value initial(Map{{Value("viewType"),Value(*type)},{Value("creationParams"),*Get(a,"creationParams")}});
      auto json=Json(&initial);auto script=json?InitializeScript(*json):std::nullopt;auto doc=Document(*scene);
      if(!script||!doc){r->Error("guided_desktop_data");return;}
      auto v=std::make_shared<View>(++sequence,*scene,*type,std::move(*doc),std::move(*script),static_cast<uint32_t>(*w),static_cast<uint32_t>(*h),textures);
      if(!v->Open(registrar->messenger())){v->Close();r->Error("guided_desktop_unavailable");return;}
      views.emplace(v->id,v);
      r->Success(Value(Map{{Value("id"),Value(v->id)},{Value("textureId"),Value(v->texture_id)}}));return;
    }
    auto id=Int(m=="dispose"?a:Get(a,"id"));auto it=id?views.find(*id):views.end();if(it==views.end()){r->Error("guided_desktop_unknown");return;}
    auto v=it->second;
    if(m=="dispose"){v->Close();views.erase(it);r->Success();return;}
    if(m=="resize"&&Keys(a,{"id","width","height"})){
      auto w=Int(Get(a,"width")),h=Int(Get(a,"height"));if(w&&*w>=2&&*w<=kMaxWidth&&h&&*h>=2&&*h<=kMaxHeight){v->Resize(static_cast<uint32_t>(*w),static_cast<uint32_t>(*h));r->Success();return;}
    }else if(m=="visibility"&&Keys(a,{"id","visible"})){
      if(auto b=Bool(Get(a,"visible"))){v->Visibility(*b);r->Success();return;}
    }else if(m=="input"){bool accepted=v->Input(a);
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
      if(accepted)v->proof_inputs++;
#endif
      r->Success(Value(accepted));return;}
#ifdef OCF_DESKTOP_GUIDED_HOST_PROOF
    else if(m=="proofEvidence"&&Keys(a,{"id"})){
      const auto& p=v->proof;
      r->Success(Value(Map{{Value("frames"),Value(p.frames)},{Value("changes"),Value(p.changes)},
        {Value("width"),Value(int64_t(p.width))},{Value("height"),Value(int64_t(p.height))},
        {Value("samples"),Value(p.samples)},{Value("nonblack"),Value(p.nonblack)},{Value("varied"),Value(p.varied)},
        {Value("inputs"),Value(v->proof_inputs)}}));return;
    }
#endif
    else if(m=="documentEvent"&&Keys(a,{"id","name","value"})&&v->scene==Scene::kBox){
      auto name=Str(Get(a,"name"),16);auto value=Get(a,"value");
      if(name&&((*name=="manual"&&Null(value))||(*name=="pickerActive"&&Bool(value).has_value()))){
        v->channel->InvokeMethod(*name,std::make_unique<Value>(*value));r->Success();return;
      }
    }
    r->Error("guided_desktop_data");
  }
};
WindowsHost::WindowsHost():impl_(std::make_unique<Impl>()){}
WindowsHost::~WindowsHost()=default;
bool WindowsHost::Attach(flutter::FlutterEngine* e){return impl_->Attach(e);}
}  // namespace ocf::guided
