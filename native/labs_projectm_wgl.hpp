// SPDX-License-Identifier: Apache-2.0
#pragma once

#ifdef _WIN32
#include "labs_projectm_portable.hpp"
#include <memory>

namespace ocf::labs {
// Not an admitted Flutter backend. The platform's eventual render worker owns
// this offscreen WGL candidate for its full lifetime and passes only passive
// PCM copies. No desktop/window capture or audio device is used.
enum class WglOpenResult { ready, invalid_request, native_context_unavailable, projectm_unavailable };
class WglProjectM final {
 public:
  WglProjectM();
  ~WglProjectM();
  WglProjectM(const WglProjectM&) = delete;
  WglProjectM& operator=(const WglProjectM&) = delete;
  WglOpenResult Open(TextureExtent extent, std::string_view initial);
  bool SetPreset(std::string_view id,bool animate);
  bool SetOriginal(const OriginalPresetPaths& preset,bool animate);
  // Only call when an active visual frame or explicit still is requested.
  // Passing nullptr,0 renders without PCM, not a replacement audio signal.
  bool Render(const float* samples,size_t count,std::vector<uint8_t>& rgba);
  void Close() noexcept;
 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};
}  // namespace ocf::labs
#endif
