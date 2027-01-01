// SPDX-License-Identifier: Apache-2.0
#ifdef _WIN32
#include "labs_projectm_wgl_worker.hpp"
#include "labs_projectm_presets.h"

namespace ocf::labs {
bool WglVisualizerWorker::Start(TextureExtent extent,std::string_view initial) {
  if(!extent.Valid() || !presetData(initial))return false;
  std::lock_guard guard(mutex_);
  if(worker_.joinable() || status_!=WglWorkerStatus::stopped)return false;
  stopping_=animate_=selection_inflight_=false;
  epoch_=sequence_=0;pcm_.clear();selection_.reset();selected_.reset();latest_.reset();
  status_=WglWorkerStatus::starting;
  try{worker_=std::thread([this,extent,initial=std::string(initial)]{Run(extent,initial);});}
  catch(...){status_=WglWorkerStatus::stopped;return false;}
  return true;
}
void WglVisualizerWorker::Stop() noexcept {
  {
    std::lock_guard guard(mutex_);stopping_=true;animate_=false;++epoch_;pcm_.clear();selection_.reset();
  }
  wake_.notify_one();
  if(worker_.joinable())worker_.join();
  std::lock_guard guard(mutex_);
  status_=WglWorkerStatus::stopped;selection_inflight_=false;selected_.reset();latest_.reset();
}
WglWorkerStatus WglVisualizerWorker::Status() const noexcept {std::lock_guard guard(mutex_);return status_;}
std::shared_ptr<const WglFrame> WglVisualizerWorker::Latest() const noexcept {std::lock_guard guard(mutex_);return latest_;}
bool WglVisualizerWorker::SetAnimate(bool animate) noexcept {
  {std::lock_guard guard(mutex_);if(status_!=WglWorkerStatus::ready || stopping_)return false;
   if(animate_!=animate){animate_=animate;++epoch_;pcm_.clear();}}
  wake_.notify_one();return true;
}
bool WglVisualizerWorker::SubmitPcm(const float* samples,size_t count) {
  if(!ValidStereoInput(samples,count)||count==0)return false;
  {std::lock_guard guard(mutex_);if(status_!=WglWorkerStatus::ready || stopping_ || !animate_)return false;
   pcm_.assign(samples,samples+count);}
  wake_.notify_one();return true;
}
bool WglVisualizerWorker::QueueSelection(Selection request) {
  {std::lock_guard guard(mutex_);if(status_!=WglWorkerStatus::ready || stopping_ || selection_inflight_ || selected_)return false;
   selection_=std::move(request);selection_inflight_=true;}
  wake_.notify_one();return true;
}
bool WglVisualizerWorker::RequestPreset(std::string_view id,bool transition) {
  return presetData(id) && QueueSelection(Selection{std::string(id),std::nullopt,transition});
}
bool WglVisualizerWorker::RequestOriginal(const OriginalPresetPaths& preset,bool transition) {
  return QueueSelection(Selection{"",preset,transition});
}
std::optional<bool> WglVisualizerWorker::TakePresetResult() noexcept {
  std::lock_guard guard(mutex_);auto value=selected_;selected_.reset();return value;
}
void WglVisualizerWorker::Run(TextureExtent extent,std::string initial) noexcept {
  auto fail=[this](WglWorkerStatus status){std::lock_guard guard(mutex_);status_=status;pcm_.clear();selection_.reset();if(selection_inflight_)selected_=false;selection_inflight_=false;};
  try{
    WglProjectM host;
    const auto result=host.Open(extent,initial);
    if(result!=WglOpenResult::ready){fail(result==WglOpenResult::native_context_unavailable?WglWorkerStatus::native_context_unavailable:WglWorkerStatus::failed);return;}
    auto initial_frame=std::make_shared<WglFrame>();initial_frame->extent=extent;
    if(!host.Render(nullptr,0,initial_frame->rgba)){fail(WglWorkerStatus::failed);return;}
    {std::lock_guard guard(mutex_);if(stopping_)return;
     initial_frame->sequence=++sequence_;latest_=std::move(initial_frame);status_=WglWorkerStatus::ready;}
    for(;;){
      std::vector<float> input;std::optional<Selection> chosen;uint64_t epoch=0;
      {std::unique_lock lock(mutex_);wake_.wait(lock,[&]{return stopping_||selection_||(animate_&&!pcm_.empty());});
       if(stopping_)return;epoch=epoch_;chosen=std::move(selection_);selection_.reset();if(animate_)input.swap(pcm_);}
      if(chosen){
        input.clear(); // A chosen still never consumes pre-pause queued PCM.
        const bool ok=chosen->original?host.SetOriginal(*chosen->original,chosen->transition):host.SetPreset(chosen->builtin,chosen->transition);
        if(!ok){std::lock_guard guard(mutex_);selected_=false;selection_inflight_=false;continue;}
      }
      auto frame=std::make_shared<WglFrame>();frame->extent=extent;
      // A selection makes an explicit still even while paused. In-flight PCM
      // frames from before a pause are discarded at the publication boundary.
      if(!host.Render(input.empty()?nullptr:input.data(),input.size(),frame->rgba)){fail(WglWorkerStatus::failed);return;}
      {std::lock_guard guard(mutex_);if(stopping_)return;
       if(chosen || (animate_ && epoch_==epoch)){frame->sequence=++sequence_;latest_=std::move(frame);}
       if(chosen){selected_=true;selection_inflight_=false;}}
    }
  }catch(...){fail(WglWorkerStatus::failed);}
}
}  // namespace ocf::labs
#endif
