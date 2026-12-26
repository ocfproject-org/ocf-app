// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <flutter_texture_registrar.h>

#include <atomic>
#include <cstdint>
#include <memory>
#include <new>

namespace ocf::labs::candidate {
// Actual Flutter C texture ABI. A descriptor owns the exact immutable native
// frame until the engine's release callback. No pixels are drawn here. The
// pinned engine copies RGBA synchronously then invokes release_callback.
// Bounded outstanding descriptors fail closed rather than retaining an
// unbounded number of frames on a stalled engine.
class PixelLeasePool final {
 public:
  static constexpr unsigned kMaxOutstanding=3;
  PixelLeasePool():counter_(std::make_shared<Counter>()){}
  unsigned Outstanding() const noexcept{return counter_->count.load(std::memory_order_relaxed);}
  template <typename Frame>
  const FlutterDesktopPixelBuffer* Acquire(std::shared_ptr<const Frame> frame) noexcept {
    if(!frame || frame->extent.width==0 || frame->extent.height==0 ||
       frame->extent.width>480 || frame->extent.height>480 ||
       frame->rgba.size()!=size_t(frame->extent.width)*frame->extent.height*4)return nullptr;
    auto count=counter_->count.load(std::memory_order_relaxed);
    while(count<kMaxOutstanding && !counter_->count.compare_exchange_weak(count,count+1,std::memory_order_acq_rel)){}
    if(count>=kMaxOutstanding)return nullptr;
    auto* lease=new(std::nothrow) Lease(counter_,frame,frame->rgba.data(),frame->extent.width,frame->extent.height);
    if(!lease){counter_->count.fetch_sub(1,std::memory_order_release);return nullptr;}
    return &lease->buffer;
  }
 private:
  struct Counter{std::atomic<unsigned> count{0};};
  struct Lease {
    std::shared_ptr<Counter> counter;
    std::shared_ptr<const void> frame;
    FlutterDesktopPixelBuffer buffer;
    Lease(std::shared_ptr<Counter> c,std::shared_ptr<const void> f,const uint8_t* bytes,size_t w,size_t h) noexcept
      :counter(std::move(c)),frame(std::move(f)),buffer{bytes,w,h,[](void* p){delete static_cast<Lease*>(p);},this}{}
    ~Lease(){counter->count.fetch_sub(1,std::memory_order_release);}
  };
  std::shared_ptr<Counter> counter_;
};
}  // namespace ocf::labs::candidate
