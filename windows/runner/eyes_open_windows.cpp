// SPDX-License-Identifier: Apache-2.0
#include "eyes_open_windows.h"
#include "eyes_open_pixel_frames.h"
#include "eyes_open_wgl_surface.h"

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace {
using Value = flutter::EncodableValue;
using Args = flutter::EncodableMap;
using Clock = std::chrono::steady_clock;
constexpr auto kFrameInterval = std::chrono::milliseconds(33);
constexpr int kMaxSide = 640;
class Worker {
 public:
  Worker(int width, int height, std::string preset,
         flutter::TextureRegistrar* registrar, int64_t texture,
         std::shared_ptr<ocf::EyesOpenPixelFrames> frames,
         std::function<void()> on_failure)
      : width_(width), height_(height), registrar_(registrar), id_(texture),
        frames_(std::move(frames)), initial_preset_(std::move(preset)),
        on_failure_(std::move(on_failure)),
        thread_([this] { Run(); }) {}

  ~Worker() {
    {
      const std::lock_guard<std::mutex> lock(mutex_);
      stopped_ = true;
    }
    wake_.notify_one();
    thread_.join();
    frames_->Stop();
  }

  bool Failed() const { return failed_.load(); }

  void State(bool animate) {
    const std::lock_guard<std::mutex> lock(mutex_);
    animate_ = animate;
    if (!animate_) count_ = 0;
    wake_.notify_one();
  }

  void Pcm(const std::vector<float>& pcm) {
    const std::lock_guard<std::mutex> lock(mutex_);
    if (!animate_) return;
    count_ = static_cast<unsigned>(std::min(pcm.size(), samples_.size())) / 2;
    std::copy_n(pcm.begin(), 2 * count_, samples_.begin());
  }

  void Preset(const std::string& name) {
    const std::lock_guard<std::mutex> lock(mutex_);
    pending_preset_ = name;
    wake_.notify_one();
  }

 private:
  void Run() {
    ocf::WindowsEyesOpenWglSurface surface;
    if (!surface.Open(width_, height_, initial_preset_)) {
      failed_ = true;
      on_failure_();
      return;
    }
    const auto generation = frames_->Start();
    std::vector<uint8_t> pixels(static_cast<size_t>(width_) * height_ * 4);
    bool render = true;
    while (true) {
      std::array<float, 1024> samples{};
      unsigned count;
      std::string new_preset;
      {
        std::unique_lock<std::mutex> lock(mutex_);
        if (!render) {
          wake_.wait(lock, [this] {
            return stopped_ || animate_ || !pending_preset_.empty();
          });
        }
        if (stopped_) return;
        std::swap(samples, samples_);
        count = count_;
        count_ = 0;
        pending_preset_.swap(new_preset);
      }
      if (!new_preset.empty()) surface.Preset(new_preset, true);
      const auto next = Clock::now() + kFrameInterval;
      if (!surface.Frame(width_, height_, samples.data(), count, pixels.data())) {
        failed_ = true;
        on_failure_();
        return;
      }
      if (frames_->Publish(generation, pixels.data(), pixels.size())) {
        registrar_->MarkTextureFrameAvailable(id_);
      }
      std::unique_lock<std::mutex> lock(mutex_);
      wake_.wait_until(lock, next, [this] { return stopped_; });
      if (stopped_) return;
      render = animate_;
    }
  }

  const int width_, height_;
  flutter::TextureRegistrar* const registrar_;
  const int64_t id_;
  const std::shared_ptr<ocf::EyesOpenPixelFrames> frames_;
  const std::string initial_preset_;
  const std::function<void()> on_failure_;
  std::mutex mutex_;
  std::condition_variable wake_;
  bool stopped_ = false, animate_ = false;
  std::atomic<bool> failed_{false};
  std::array<float, 1024> samples_{};
  unsigned count_ = 0;
  std::string pending_preset_;
  std::thread thread_;
};

template <typename T>
const T* Get(const Args& args, const char* key) {
  const auto it = args.find(Value(key));
  return it == args.end() ? nullptr : std::get_if<T>(&it->second);
}
}  // namespace

struct EyesOpenWindows::Impl {
  explicit Impl(flutter::FlutterEngine* engine)
      : registrar(flutter::PluginRegistrarManager::GetInstance()
                ->GetRegistrar<flutter::PluginRegistrarWindows>(
                    engine->GetRegistrarForPlugin("OcfEyesOpen"))
                ->texture_registrar()),
        channel(engine->messenger(), "org.ocfproject.ocf.labs/visualizer",
                &flutter::StandardMethodCodec::GetInstance()) {
    channel.SetMethodCallHandler([this, engine](const auto& call, auto result) {
      const auto* args = call.arguments() ? std::get_if<Args>(call.arguments()) : nullptr;
      if (!args) { result->NotImplemented(); return; }
      const std::string& method = call.method_name();
      if (method == "open") {
        auto* width = Get<int32_t>(*args, "width");
        auto* height = Get<int32_t>(*args, "height");
        auto* preset = Get<std::string>(*args, "preset");
        if (worker || !width || !height || *width < 1 || *height < 1 ||
            !preset || !ocf::labs::presetData(preset->c_str())) {
          result->Error("invalid_surface"); return;
        }
        const double scale = std::min(1.0, static_cast<double>(kMaxSide) /
                                           std::max(*width, *height));
        const int w = std::max(1, static_cast<int>(*width * scale));
        const int h = std::max(1, static_cast<int>(*height * scale));
        auto frames = ocf::EyesOpenPixelFrames::Create(w, h);
        texture = std::make_shared<flutter::TextureVariant>(
            flutter::PixelBufferTexture([frames](size_t, size_t) {
              return frames->Acquire();
            }));
        id = registrar->RegisterTexture(texture.get());
        if (id < 0) {
          texture.reset(); result->Error("texture_unavailable"); return;
        }
        const int64_t view_id = id;
        const std::weak_ptr<int> alive = lifetime;
        worker = std::make_unique<Worker>(
            w, h, *preset, registrar, id, frames, [engine, alive, this, view_id] {
              engine->PostPlatformThreadTask([alive, this, view_id] {
                if (alive.expired() || id != view_id) return;
                channel.InvokeMethod("surfaceFailed", std::make_unique<Value>(view_id));
              });
            });
        result->Success(Value(id)); return;
      }
      const auto name = method == "setPreset" ? "textureId" : "id";
      const auto* id64 = Get<int64_t>(*args, name);
      const auto* id32 = Get<int32_t>(*args, name);
      if (!worker || (id64 ? *id64 : (id32 ? *id32 : -1)) != id) {
        result->Error("surface_closed"); return;
      }
      if (method == "close") {
        Close(); result->Success(); return;
      }
      if (worker->Failed()) { result->Error("graphics_unavailable"); return; }
      if (method == "state") {
        if (auto* animate = Get<bool>(*args, "animate")) worker->State(*animate);
        result->Success(); return;
      }
      if (method == "pcm") {
        if (auto* samples = Get<std::vector<float>>(*args, "samples")) worker->Pcm(*samples);
        result->Success(); return;
      }
      if (method == "setPreset") {
        const auto* preset = Get<std::string>(*args, "preset");
        const bool accepted = preset && ocf::labs::presetData(preset->c_str());
        if (accepted) worker->Preset(*preset);
        result->Success(Value(accepted)); return;
      }
      result->NotImplemented();
    });
  }

  ~Impl() { lifetime.reset(); channel.SetMethodCallHandler(nullptr); Close(); }

  void Close() {
    if (!worker) return;
    worker.reset();
    registrar->UnregisterTexture(id, [keep = std::move(texture)] {});
    id = -1;
  }

  flutter::TextureRegistrar* registrar;
  flutter::MethodChannel<Value> channel;
  std::shared_ptr<int> lifetime = std::make_shared<int>(0);
  int64_t id = -1;
  std::shared_ptr<flutter::TextureVariant> texture;
  std::unique_ptr<Worker> worker;
};

EyesOpenWindows::EyesOpenWindows(flutter::FlutterEngine* engine)
    : impl_(std::make_unique<Impl>(engine)) {}
EyesOpenWindows::~EyesOpenWindows() = default;
