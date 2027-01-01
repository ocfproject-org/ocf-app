// SPDX-License-Identifier: Apache-2.0
#pragma once
#ifdef _WIN32
#include "labs_projectm_wgl.hpp"
#include <condition_variable>
#include <mutex>
#include <memory>
#include <optional>
#include <thread>

namespace ocf::labs {
struct WglFrame {
  TextureExtent extent;
  uint64_t sequence=0;
  std::vector<uint8_t> rgba;
};
enum class WglWorkerStatus { stopped,starting,ready,native_context_unavailable,failed };
// Native candidate worker suitable for a future Flutter pixel-buffer bridge.
// Only latest PCM and latest immutable frame are retained, no UI/audio thread
// enters WGL. No app-facing channel/capability is admitted in this source.
class WglVisualizerWorker final {
 public:
  WglVisualizerWorker()=default;
  WglVisualizerWorker(const WglVisualizerWorker&)=delete;
  WglVisualizerWorker& operator=(const WglVisualizerWorker&)=delete;
  ~WglVisualizerWorker(){Stop();}
  bool Start(TextureExtent extent,std::string_view initial);
  void Stop() noexcept;
  WglWorkerStatus Status() const noexcept;
  std::shared_ptr<const WglFrame> Latest() const noexcept;
  bool SetAnimate(bool animate) noexcept;
  bool SubmitPcm(const float* samples,size_t count);
  bool RequestPreset(std::string_view id,bool transition);
  bool RequestOriginal(const OriginalPresetPaths& preset,bool transition);
  std::optional<bool> TakePresetResult() noexcept;
 private:
  struct Selection {std::string builtin;std::optional<OriginalPresetPaths> original;bool transition=false;};
  void Run(TextureExtent extent,std::string initial) noexcept;
  bool QueueSelection(Selection request);
  mutable std::mutex mutex_;
  std::condition_variable wake_;
  std::thread worker_;
  WglWorkerStatus status_=WglWorkerStatus::stopped;
  bool stopping_=false,animate_=false,selection_inflight_=false;
  uint64_t epoch_=0,sequence_=0;
  std::vector<float> pcm_;
  std::optional<Selection> selection_;
  std::optional<bool> selected_;
  std::shared_ptr<const WglFrame> latest_;
};
}  // namespace ocf::labs
#endif
