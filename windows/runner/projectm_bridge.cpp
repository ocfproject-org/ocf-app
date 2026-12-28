// SPDX-License-Identifier: Apache-2.0
#include "projectm_bridge.h"

#include "../../native/windows_projectm/pack.hpp"
#include "../../native/windows_projectm/renderer.hpp"
#include <flutter/method_channel.h>
#include <flutter/plugin_registrar.h>
#include <flutter/standard_method_codec.h>
#include <flutter/texture_registrar.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <stdexcept>
#include <condition_variable>
#include <deque>
#include <iomanip>
#include <mutex>
#include <new>
#include <sstream>
#include <thread>

namespace ocf::windows_visualizer {
namespace {
using Value = flutter::EncodableValue;
using Map = flutter::EncodableMap;
using Reply = flutter::MethodResult<Value>;
using Result = std::unique_ptr<Reply>;
using Channel = flutter::MethodChannel<Value>;
using Call = flutter::MethodCall<Value>;
constexpr char kRenderer[] = "org.ocfproject.ocf.labs/visualizer";
constexpr char kPack[] = "org.ocfproject.ocf.labs/milkdrop";
constexpr char kMotion[] = "org.ocfproject.ocf.labs/original-motion";
constexpr char kBars[] = "org.ocfproject.ocf.labs/system-bars";
template<class T> const T* Arg(const Call& call, const char* name) {
  const auto* args = call.arguments() ? std::get_if<Map>(call.arguments()) : nullptr;
  if (!args) return nullptr;
  const auto it = args->find(Value(name));
  return it == args->end() ? nullptr : std::get_if<T>(&it->second);
}
std::optional<int64_t> Number(const Call& call, const char* name) {
  const auto* args = call.arguments() ? std::get_if<Map>(call.arguments()) : nullptr;
  if (!args) return std::nullopt;
  const auto it = args->find(Value(name));
  return it == args->end() ? std::nullopt : it->second.TryGetLongValue();
}
bool Flag(const Call& call, const char* name) {
  const auto* found = Arg<bool>(call, name);
  return found && *found;
}
bool BuiltIn(const std::string& name) { return name == "square" || name == "orbit" || name == "ribbons"; }

std::filesystem::path ModulePath(HMODULE module) {
  std::wstring path(32768, L'\0');
  const DWORD length = GetModuleFileNameW(module, path.data(), static_cast<DWORD>(path.size()));
  if (!length || length >= path.size()) throw std::runtime_error("module path");
  path.resize(length);
  return path;
}
bool LoadedExact(const wchar_t* name, const std::filesystem::path& app) {
  const HMODULE module = GetModuleHandleW(name);
  if (!module) return false;
  std::error_code error;
  return std::filesystem::equivalent(ModulePath(module), app / name, error) && !error;
}
struct Module {
  HMODULE handle = nullptr;
  ~Module() { if (handle) FreeLibrary(handle); }
};
bool VerifyBackend(Module& audio) {
  // Required modules must resolve to this isolated candidate executable's
  // exact adjacent package, never an arbitrary PATH or system replacement.
  const auto directory = ModulePath(nullptr).parent_path();
  if (!LoadedExact(L"libEGL.dll", directory) || !LoadedExact(L"libGLESv2.dll", directory) ||
      !LoadedExact(L"projectM-4.dll", directory) || !Renderer::VerifiedVersion()) return false;
  audio.handle = LoadLibraryExW((directory / L"ocf_engine.dll").c_str(), nullptr,
      LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_DEFAULT_DIRS);
  if (!audio.handle || !LoadedExact(L"ocf_engine.dll", directory)) return false;
#if defined(OCF_WINDOWS_PROJECTM_PACED_TEST)
  if (!GetProcAddress(audio.handle, "ocf_test_resume_output")) return false;
#else
  if (GetProcAddress(audio.handle, "ocf_test_resume_output") ||
      GetProcAddress(audio.handle, "ocf_temporary_duck")) return false;
#endif
  for (const char* name : {"ocf_labs_visual_enable", "ocf_labs_visual_read", "ocf_labs_analysis_enable",
                           "ocf_labs_analysis_latest", "ocf_labs_analysis_spectrum"})
    if (!GetProcAddress(audio.handle, name)) return false;
  return true;
}

struct FrameStore : std::enable_shared_from_this<FrameStore> {
  mutable std::mutex mutex;
  std::shared_ptr<const Frame> latest;
  std::atomic<unsigned> leases{0};
  struct Lease {
    std::shared_ptr<FrameStore> owner;
    std::shared_ptr<const Frame> frame;
    FlutterDesktopPixelBuffer buffer{};
  };
  bool Room() const { return leases.load() < 3; }
  void Publish(std::shared_ptr<const Frame> frame) {
    std::lock_guard guard(mutex); latest = std::move(frame);
  }
  std::shared_ptr<const Frame> Snapshot() const { std::lock_guard guard(mutex); return latest; }
  const FlutterDesktopPixelBuffer* Copy() {
    auto frame = Snapshot();
    if (!frame) return nullptr;
    auto count = leases.load();
    do { if (count >= 3) return nullptr; }
    while (!leases.compare_exchange_weak(count, count + 1));
    auto* lease = new (std::nothrow) Lease{shared_from_this(), std::move(frame), {}};
    if (!lease) { --leases; return nullptr; }
    lease->buffer.buffer = lease->frame->rgba.data();
    lease->buffer.width = lease->frame->width;
    lease->buffer.height = lease->frame->height;
    lease->buffer.release_context = lease;
    lease->buffer.release_callback = [](void* opaque) {
      auto* held = static_cast<Lease*>(opaque);
      --held->owner->leases;
      delete held;
    };
    return &lease->buffer;
  }
};
enum class Kind { Open, Pcm, Preset, Original };
struct Job {
  Kind kind;
  uint32_t width = 0, height = 0;
  std::string preset;
  std::optional<PresetChoice> original;
  std::vector<float> pcm;
  bool animate = true;
};
struct Completion {
  Kind kind;
  bool accepted = false, frame = false, fatal = false;
  size_t samples = 0;
};
struct Session {
  const HWND window;
  const uintptr_t generation;
  const std::shared_ptr<FrameStore> frames = std::make_shared<FrameStore>();
  std::shared_ptr<flutter::TextureVariant> texture;
  int64_t id = -1;
  std::mutex mutex;
  std::condition_variable ready;
  std::deque<Job> jobs;
  std::deque<Completion> done;
  std::thread worker;
  bool stopping = false;
  std::atomic<bool> worker_failed{false};
  // Platform-thread state only, never touched by render worker.
  bool opening = true, animate = false, failed = false, busy = false, selecting = false;
  size_t accepted_pcm = 0;
  Result open_result, pcm_result, select_result;
  Session(HWND hwnd, uintptr_t value) : window(hwnd), generation(value) {
    const auto store = frames;
    texture = std::make_shared<flutter::TextureVariant>(
        flutter::PixelBufferTexture([store](size_t, size_t) { return store->Copy(); }));
  }
  ~Session() { Stop(); }
  void Start() {
    worker = std::thread([this] {
      try { Run(); }
      catch (...) {
        worker_failed = true;
        PostMessageW(window, Bridge::kRenderMessage, generation, 0);
      }
    });
  }
  bool Submit(Job job) {
    {
      std::lock_guard guard(mutex);
      if (stopping || jobs.size() >= 2) return false;
      jobs.push_back(std::move(job));
    }
    ready.notify_one();
    return true;
  }
  std::deque<Completion> Drain() {
    std::lock_guard guard(mutex);
    std::deque<Completion> result;
    result.swap(done);
    return result;
  }
  void Stop() noexcept {
    {
      std::lock_guard guard(mutex); stopping = true; jobs.clear();
    }
    ready.notify_one();
    if (worker.joinable()) worker.join();
  }
  void Run() {
    // Local context destructor executes on the render owner before join.
    Renderer renderer;
    for (;;) {
      Job job{Kind::Pcm};
      {
        std::unique_lock lock(mutex);
        ready.wait(lock, [&] { return stopping || !jobs.empty(); });
        if (stopping) return;
        job = std::move(jobs.front()); jobs.pop_front();
      }
      Completion result{job.kind};
      if (job.kind == Kind::Open) result.accepted = renderer.Open(job.width, job.height, job.preset);
      else if (job.kind == Kind::Preset) result.accepted = renderer.Select(job.preset);
      else if (job.kind == Kind::Original && job.original) result.accepted = renderer.Select(*job.original, job.animate);
      else if (job.kind == Kind::Pcm) result.accepted = true;
      if (!result.accepted && job.kind == Kind::Open) result.fatal = true;
      if (result.accepted) {
        // Give a paused preset a bounded opportunity to publish a fresh
        // still when the Flutter raster thread holds all three frame leases.
        if (job.kind != Kind::Pcm) {
          for (int count = 0; count < 3 && !frames->Room(); ++count)
            std::this_thread::sleep_for(std::chrono::milliseconds(16));
        }
        if (frames->Room()) {
          auto frame = renderer.Render(job.pcm);
          if (frame) {
            frames->Publish(std::move(frame));
            result.frame = true;
            result.samples = job.pcm.size() / 2;
          } else result.fatal = true;
        } else if (job.kind == Kind::Open) result.fatal = true;
      }
      {
        std::lock_guard guard(mutex);
        if (stopping) return;
        done.push_back(result);
      }
      // Never send engine callbacks from the native render owner; only the
      // existing platform HWND receives this generation-tagged notification.
      PostMessageW(window, Bridge::kRenderMessage, generation, 0);
      if (result.fatal) return;
    }
  }
};

class WindowFullscreen {
 public:
  explicit WindowFullscreen(HWND window) : hwnd_(window) {}
  ~WindowFullscreen() { Set(false); }
  bool Owned() const noexcept { return owned_; }
  bool Set(bool enabled) noexcept {
    if (enabled == owned_) return true;
    if (!enabled) {
      SetWindowLongPtrW(hwnd_, GWL_STYLE, style_);
      SetWindowPlacement(hwnd_, &placement_);
      SetWindowPos(hwnd_, nullptr, 0, 0, 0, 0,
          SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
      owned_ = false;
      return true;
    }
    placement_.length = sizeof(placement_);
    MONITORINFO monitor{}; monitor.cbSize = sizeof(monitor);
    if (!GetWindowPlacement(hwnd_, &placement_) ||
        !GetMonitorInfoW(MonitorFromWindow(hwnd_, MONITOR_DEFAULTTONEAREST), &monitor)) return false;
    style_ = GetWindowLongPtrW(hwnd_, GWL_STYLE);
    SetLastError(0);
    if (!SetWindowLongPtrW(hwnd_, GWL_STYLE, style_ & ~static_cast<LONG_PTR>(WS_OVERLAPPEDWINDOW)) &&
        GetLastError() != 0) return false;
    owned_ = true;
    const auto& rect = monitor.rcMonitor;
    if (!SetWindowPos(hwnd_, HWND_TOP, rect.left, rect.top, rect.right - rect.left, rect.bottom - rect.top,
        SWP_FRAMECHANGED | SWP_NOOWNERZORDER | SWP_NOACTIVATE)) { Set(false); return false; }
    return true;
  }
 private:
  HWND hwnd_;
  bool owned_ = false;
  LONG_PTR style_ = 0;
  WINDOWPLACEMENT placement_{};
};
}  // namespace

struct Bridge::Impl {
  const HWND window;
  Module audio;
  std::unique_ptr<flutter::PluginRegistrar> registrar;
  flutter::TextureRegistrar* textures = nullptr;
  std::unique_ptr<Channel> renderer_channel, pack_channel, motion_channel, bars_channel;
  std::shared_ptr<OriginalPack> pack;
  std::unique_ptr<Session> active;
  uintptr_t generation = 0;
  bool foreground = true, minimized = false;
  EXECUTION_STATE previous_execution = 0;
  WindowFullscreen fullscreen;
  explicit Impl(HWND hwnd) : window(hwnd), fullscreen(hwnd) {}
  ~Impl() {
    if (renderer_channel) renderer_channel->SetMethodCallHandler(nullptr);
    if (pack_channel) pack_channel->SetMethodCallHandler(nullptr);
    if (motion_channel) motion_channel->SetMethodCallHandler(nullptr);
    if (bars_channel) bars_channel->SetMethodCallHandler(nullptr);
    Close();
    if (pack) pack->Stop();
  }
  bool Foreground() const { return foreground && !minimized; }
  void KeepScreen(bool keep) noexcept {
    if (keep && Foreground() && active) {
      if (!previous_execution)
        previous_execution = SetThreadExecutionState(ES_CONTINUOUS | ES_DISPLAY_REQUIRED);
    } else if (previous_execution) {
      SetThreadExecutionState(previous_execution | ES_CONTINUOUS);
      previous_execution = 0;
    }
  }
  bool Attach(flutter::FlutterEngine* engine) {
    if (!VerifyBackend(audio)) return false;
    pack = OriginalPack::Open();
    auto plugin = engine->GetRegistrarForPlugin("OCFProjectMProof");
    if (!plugin) return false;
    registrar = std::make_unique<flutter::PluginRegistrar>(plugin);
    textures = registrar->texture_registrar();
    if (!textures) return false;
    const auto codec = &flutter::StandardMethodCodec::GetInstance();
    renderer_channel = std::make_unique<Channel>(registrar->messenger(), kRenderer, codec);
    pack_channel = std::make_unique<Channel>(registrar->messenger(), kPack, codec);
    motion_channel = std::make_unique<Channel>(registrar->messenger(), kMotion, codec);
    bars_channel = std::make_unique<Channel>(registrar->messenger(), kBars, codec);
    renderer_channel->SetMethodCallHandler([this](const Call& call, Result result) {
      HandleRenderer(call, std::move(result));
    });
    pack_channel->SetMethodCallHandler([this](const Call& call, Result result) {
      HandlePack(call, std::move(result));
    });
    motion_channel->SetMethodCallHandler([](const Call& call, Result result) {
      if (call.method_name() == "accepted") result->Success(Value(OriginalMotionAccepted()));
      else if (call.method_name() == "accept") {
        if (RememberOriginalMotion()) result->Success();
        else result->Error("motion-choice-not-saved");
      } else result->NotImplemented();
    });
    bars_channel->SetMethodCallHandler([this](const Call& call, Result result) {
      const auto* value = call.arguments() ? std::get_if<bool>(call.arguments()) : nullptr;
      if (call.method_name() != "immersive") { result->NotImplemented(); return; }
      if (!value || (*value && !active) || !fullscreen.Set(*value)) result->Error("visualizer_fullscreen_failed");
      else result->Success();
    });
    return true;
  }
  void Close() noexcept {
    KeepScreen(false);
    fullscreen.Set(false);
    if (!active) return;
    auto session = std::move(active);
    session->animate = false;
    session->Stop();
    // No rendering, pack reader or worker can touch this texture after join.
    // The release callback retains the variant until Flutter unregisters.
    if (session->id >= 0) {
      auto held = session->texture;
      textures->UnregisterTexture(session->id, [held]{});
    }
    for (auto* reply : {&session->open_result, &session->pcm_result, &session->select_result})
      if (*reply) { (*reply)->Error("visualizer_closed"); reply->reset(); }
  }
  void Failure(Session& session) {
    if (session.failed) return;
    session.failed = true; session.animate = false;
    session.Stop();
    if (session.select_result) { session.select_result->Error("visualizer_unavailable"); session.select_result.reset(); }
    if (session.pcm_result) { session.pcm_result->Error("visualizer_unavailable"); session.pcm_result.reset(); }
    KeepScreen(false);
    renderer_channel->InvokeMethod("surfaceFailed", std::make_unique<Value>(session.id));
  }
  void Drain(uintptr_t value) {
    if (!active || active->generation != value) return;
    if (active->worker_failed) {
      if (active->opening) { Close(); return; }
      Failure(*active);
      return;
    }
    auto done = active->Drain();
    for (const auto& completed : done) {
      if (!active || active->generation != value) break;
      auto& session = *active;
      if (completed.frame && Foreground()) textures->MarkTextureFrameAvailable(session.id);
      if (completed.kind == Kind::Open) {
        session.opening = false;
        auto result = std::move(session.open_result);
        if (completed.fatal || !completed.accepted || !completed.frame) {
          Close();
          if (result) result->Error("visualizer_unavailable");
          return;
        }
        if (result) result->Success(Value(session.id));
      } else if (completed.kind == Kind::Pcm) {
        session.busy = false;
        if (completed.frame && Foreground() && session.animate) session.accepted_pcm += completed.samples;
        if (completed.fatal) Failure(session);
        if (session.pcm_result) { session.pcm_result->Success(); session.pcm_result.reset(); }
      } else {
        session.selecting = false;
        if (completed.fatal) Failure(session);
        if (session.select_result) {
          session.select_result->Success(Value(completed.accepted && !completed.fatal));
          session.select_result.reset();
        }
      }
    }
  }
  void WindowState(UINT message, WPARAM value) {
    if (message == WM_ACTIVATEAPP) foreground = value != 0;
    if (message == WM_SIZE) minimized = value == SIZE_MINIMIZED;
    if (!Foreground()) {
      if (active) active->animate = false;
      KeepScreen(false);
    }
  }
  void HandlePack(const Call& call, Result result) {
    try {
      const auto& method = call.method_name();
      if (method == "status") {
        const auto status = pack->Status();
        flutter::EncodableList names;
        for (const auto& name : status.names) names.emplace_back(name);
        Map response{
          {Value("state"), Value(status.state)}, {Value("names"), Value(names)},
          {Value("completedBytes"), Value(static_cast<int64_t>(status.completed))},
          {Value("totalBytes"), Value(static_cast<int64_t>(status.total))},
          {Value("canRemove"), Value(!active && status.state == "ready")}};
#if defined(OCF_WINDOWS_PROJECTM_PACED_TEST)
        response.emplace(Value("proofDownloadsStarted"), Value(static_cast<int64_t>(status.downloads)));
#endif
        result->Success(Value(response));
      } else if (method == "downloadOriginal") result->Success(Value(pack->Download(OriginalMotionAccepted())));
      else if (method == "removeOriginal") result->Success(Value(!active && pack->Remove()));
      else if (method == "lastOriginal") {
        const auto last = pack->LastOriginal();
        if (last) result->Success(Value(*last)); else result->Success();
      } else if (method == "originalRotation") {
        const auto seconds = pack->Rotation();
        if (seconds) result->Success(Value(*seconds)); else result->Success();
      } else if (method == "rememberOriginal") {
        if (const auto* name = Arg<std::string>(call,"name")) pack->Remember(*name);
        result->Success();
      } else if (method == "rememberOriginalRotation") {
        const auto seconds = Number(call,"seconds");
        if (seconds && *seconds >= 0 && *seconds <= 120) pack->Remember(static_cast<int>(*seconds));
        result->Success();
      } else result->NotImplemented();
    } catch (...) { result->Error("visualizer_pack_unavailable"); }
  }
#if defined(OCF_WINDOWS_PROJECTM_PACED_TEST)
  void ProofFrame(Reply& result) {
    if (!active) { result.Success(); return; }
    auto frame = active->frames->Snapshot();
    if (!frame) { result.Success(); return; }
    uint64_t hash = 1469598103934665603ull;
    size_t lit = 0, varying = 0;
    const auto& rgba = frame->rgba;
    for (size_t i = 0; i < rgba.size(); i += 4) {
      if (rgba[i] || rgba[i+1] || rgba[i+2]) ++lit;
      if (rgba[i] != rgba[0] || rgba[i+1] != rgba[1] || rgba[i+2] != rgba[2]) ++varying;
      for (unsigned k = 0; k < 3; ++k) hash = (hash ^ rgba[i+k]) * 1099511628211ull;
    }
    std::ostringstream out; out << std::hex << std::setw(16) << std::setfill('0') << hash;
    result.Success(Value(Map{
      {Value("sequence"), Value(static_cast<int64_t>(frame->sequence))},
      {Value("width"), Value(static_cast<int64_t>(frame->width))},
      {Value("height"), Value(static_cast<int64_t>(frame->height))},
      {Value("hash"), Value(out.str())}, {Value("lit"), Value(static_cast<int64_t>(lit))},
      {Value("varying"), Value(static_cast<int64_t>(varying))},
      {Value("textureId"), Value(active->id)},
      {Value("acceptedPCMFrames"), Value(static_cast<int64_t>(active->accepted_pcm))},
      {Value("animate"), Value(active->animate)}, {Value("failed"), Value(active->failed)},
      {Value("fullscreen"), Value(fullscreen.Owned())},
      {Value("fullscreenStyle"), Value((GetWindowLongPtrW(window, GWL_STYLE) & WS_OVERLAPPEDWINDOW) == 0)}}));
  }
#endif
  void HandleRenderer(const Call& call, Result result) {
    const auto& method = call.method_name();
    try {
      if (method == "available") { result->Success(Value(true)); return; }
#if defined(OCF_WINDOWS_PROJECTM_PACED_TEST)
      if (method == "proofFrame") { ProofFrame(*result); return; }
#endif
      if (method == "open") {
        const auto w = Number(call,"width"), h = Number(call,"height");
        const auto* preset = Arg<std::string>(call,"preset");
        if (!Foreground() || active || !OriginalMotionAccepted() || !w || !h ||
            *w < 1 || *w > 1080 || *h < 1 || *h > 1080 || !preset || !BuiltIn(*preset)) {
          result->Error("visualizer_unavailable"); return;
        }
        auto session = std::make_unique<Session>(window, ++generation);
        session->id = textures->RegisterTexture(session->texture.get());
        if (session->id < 0) { result->Error("visualizer_unavailable"); return; }
        active = std::move(session);
        active->open_result = std::move(result);
        try {
          active->Start();
          Job job{Kind::Open}; job.width = static_cast<uint32_t>(*w);
          job.height = static_cast<uint32_t>(*h); job.preset = *preset;
          if (!active->Submit(std::move(job))) Close();
        } catch (...) { Close(); }
        return;
      }
      auto id = Number(call,"id");
      if (!id) id = Number(call,"textureId");
      if (!active || !id || *id != active->id) {
        if (method == "close") result->Success();
        else result->Error("visualizer_closed");
        return;
      }
      if (method == "close") { Close(); result->Success(); return; }
      auto& session = *active;
      if (session.opening || session.failed) { result->Error("visualizer_unavailable"); return; }
      if (method == "state") {
        session.animate = Foreground() && Flag(call,"animate");
        KeepScreen(Flag(call,"keepScreenOn"));
        result->Success(); return;
      }
      if (method == "pcm") {
        if (!Foreground() || !session.animate || session.busy || session.selecting) { result->Success(); return; }
        const auto* pcm = Arg<std::vector<float>>(call,"samples");
        if (!pcm || pcm->empty() || pcm->size() > 1024 || pcm->size() % 2) {
          result->Error("invalid_visual_samples"); return;
        }
        Job job{Kind::Pcm}; job.pcm = *pcm;
        if (!session.Submit(std::move(job))) { result->Success(); return; }
        session.busy = true; session.pcm_result = std::move(result); return;
      }
      bool original_preset = method == "setPackPreset";
#if defined(OCF_WINDOWS_PROJECTM_PACED_TEST)
      original_preset = original_preset || method == "proofSetPackPreset";
#endif
      if (method == "setPreset" || original_preset) {
        if (!Foreground() || session.selecting) { result->Success(Value(false)); return; }
        Job job{Kind::Preset};
        if (method == "setPreset") {
          const auto* preset = Arg<std::string>(call,"preset");
          if (!preset || !BuiltIn(*preset)) { result->Success(Value(false)); return; }
          job.preset = *preset;
        } else {
          const auto* name = Arg<std::string>(call,"name");
          if (!name || !OriginalMotionAccepted()) { result->Success(Value(false)); return; }
          job.original = pack->Resolve(*name);
          if (!job.original) { result->Success(Value(false)); return; }
          job.kind = Kind::Original; job.animate = true;
#if defined(OCF_WINDOWS_PROJECTM_PACED_TEST)
          job.animate = method != "proofSetPackPreset";
#endif
        }
        if (!session.Submit(std::move(job))) { result->Success(Value(false)); return; }
        session.selecting = true; session.select_result = std::move(result); return;
      }
      result->NotImplemented();
    } catch (...) { if (result) result->Error("visualizer_unavailable"); }
  }
};

Bridge::Bridge(std::unique_ptr<Impl> impl) : impl_(std::move(impl)) {}
Bridge::~Bridge() = default;
std::unique_ptr<Bridge> Bridge::Attach(HWND window, flutter::FlutterEngine* engine) noexcept {
  try {
    auto impl = std::make_unique<Impl>(window);
    if (!impl->Attach(engine)) return {};
    return std::unique_ptr<Bridge>(new Bridge(std::move(impl)));
  } catch (...) { return {}; }
}
void Bridge::Drain(WPARAM generation) noexcept {
  try { impl_->Drain(static_cast<uintptr_t>(generation)); } catch (...) {}
}
void Bridge::WindowState(UINT message, WPARAM value) noexcept {
  try { impl_->WindowState(message, value); } catch (...) {}
}
}  // namespace ocf::windows_visualizer
