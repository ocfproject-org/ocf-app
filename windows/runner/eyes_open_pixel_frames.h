// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <flutter_texture_registrar.h>

#include <array>
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <memory>
#include <mutex>
#include <vector>

namespace ocf {

// Windows Flutter uploads RGBA data synchronously and then releases the lease.
// A GL worker may publish concurrently. Keep memory bounded and drop a frame
// rather than rewriting a leased buffer or making the audio worker wait.
class EyesOpenPixelFrames
    : public std::enable_shared_from_this<EyesOpenPixelFrames> {
 public:
  static std::shared_ptr<EyesOpenPixelFrames> Create(size_t width, size_t height) {
    if (width == 0 || height == 0 || width > 640 || height > 640) return {};
    return std::shared_ptr<EyesOpenPixelFrames>(
        new EyesOpenPixelFrames(width, height));
  }

  uint64_t Start() {
    const std::lock_guard<std::mutex> lock(mutex_);
    latest_ = nullptr;
    running_ = true;
    return ++generation_;
  }

  void Stop() {
    const std::lock_guard<std::mutex> lock(mutex_);
    latest_ = nullptr;
    running_ = false;
  }

  // Accept only packed RGBA from the final GL framebuffer. Convert GL's
  // bottom-left origin to the top-down rows expected by the Flutter texture.
  bool Publish(uint64_t generation, const uint8_t* rgba, size_t byte_count) {
    if (!rgba || byte_count != 4 * width_ * height_) return false;
    const std::lock_guard<std::mutex> lock(mutex_);
    if (!running_ || generation != generation_) return false;
    for (auto& slot : slots_) {
      if (&slot == latest_ || slot.leases != 0) continue;
      const size_t stride = width_ * 4;
      for (size_t y = 0; y < height_; ++y) {
        std::memcpy(slot.bytes.data() + stride * y,
                    rgba + stride * (height_ - y - 1), stride);
      }
      latest_ = &slot;
      return true;
    }
    return false;
  }

  const FlutterDesktopPixelBuffer* Acquire() {
    const std::lock_guard<std::mutex> lock(mutex_);
    if (!latest_) return nullptr;
    if (latest_->leases++ == 0) latest_->keep_alive = shared_from_this();
    return &latest_->descriptor;
  }

 private:
  struct Slot {
    std::vector<uint8_t> bytes;
    size_t leases = 0;
    std::shared_ptr<EyesOpenPixelFrames> keep_alive;
    EyesOpenPixelFrames* owner = nullptr;
    FlutterDesktopPixelBuffer descriptor{};
  };

  EyesOpenPixelFrames(size_t width, size_t height)
      : width_(width), height_(height) {
    for (auto& slot : slots_) {
      slot.owner = this;
      slot.bytes.resize(width * height * 4);
      slot.descriptor = {slot.bytes.data(), width, height, &Release, &slot};
    }
  }

  static void Release(void* pointer) {
    auto* slot = static_cast<Slot*>(pointer);
    std::shared_ptr<EyesOpenPixelFrames> keep_alive;
    {
      const std::lock_guard<std::mutex> lock(slot->owner->mutex_);
      if (--slot->leases == 0) keep_alive = std::move(slot->keep_alive);
    }
    // Last release may destroy the slots. Never do that while locked.
  }

  const size_t width_;
  const size_t height_;
  std::mutex mutex_;
  std::array<Slot, 3> slots_;
  Slot* latest_ = nullptr;
  uint64_t generation_ = 0;
  bool running_ = false;
};

}  // namespace ocf
