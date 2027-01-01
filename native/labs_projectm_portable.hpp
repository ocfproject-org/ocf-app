// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <projectM-4/projectM.h>

#include <cstdint>
#include <filesystem>
#include <optional>
#include <string>
#include <string_view>
#include <thread>
#include <vector>

namespace ocf::labs {

// Candidate source contract. Only a platform adapter with an actual current
// supported graphics context may instantiate this class. No audio device or
// app-facing capability is created by this API.
struct TextureExtent {
  uint32_t width = 0, height = 0;
  static std::optional<TextureExtent> Fit(int64_t requested_width,
                                          int64_t requested_height);
  bool Valid() const noexcept;
};

constexpr size_t kPortablePcmSamples = 1024;
bool ValidStereoInput(const float* samples, size_t sample_count) noexcept;

// The caller must supply the *already verified* app-private Original pack
// catalog (and separately enforce the existing motion consent). This adapter
// never downloads, imports, or certifies arbitrary external files.
class OriginalPresetPaths {
 public:
  static std::optional<OriginalPresetPaths> FromVerifiedCatalog(
      const std::filesystem::path& active_pack,
      const std::vector<std::string>& verified_names, std::string_view name);
  const std::filesystem::path& file() const noexcept { return file_; }
  const std::filesystem::path& textures() const noexcept { return textures_; }
 private:
  OriginalPresetPaths(std::filesystem::path file, std::filesystem::path textures)
      : file_(std::move(file)), textures_(std::move(textures)) {}
  std::filesystem::path file_, textures_;
};

// All methods, including destruction, run on the context-owning renderer
// thread. This is deliberately not a generic plug-in or admission signal.
class PortableProjectM final {
 public:
  PortableProjectM() noexcept : owner_(std::this_thread::get_id()) {}
  PortableProjectM(const PortableProjectM&) = delete;
  PortableProjectM& operator=(const PortableProjectM&) = delete;
  ~PortableProjectM();
  static bool PinnedRuntimeVersion() noexcept;
  bool Open(TextureExtent extent, std::string_view initial) noexcept;
  bool SetPreset(std::string_view id, bool animate) noexcept;
  bool SetOriginal(const OriginalPresetPaths& preset, bool animate) noexcept;
  bool Render(const float* samples, size_t sample_count) noexcept;
  bool Close() noexcept;
  bool IsOpen() const noexcept { return engine_ != nullptr; }
 private:
  bool OnOwner() const noexcept { return owner_ == std::this_thread::get_id(); }
  void Textures(const std::string& path);
  void ResetFailure() noexcept { failed_preset_ = false; }
  const std::thread::id owner_;
  projectm_handle engine_ = nullptr;
  bool failed_preset_ = false;
  std::string textures_;
};

// Copy raw bottom-up GL RGBA into opaque top-down RGBA, as the existing Linux
// Flutter pixel texture does. Caller owns both buffers. No invented pixels.
bool CopyReadback(TextureExtent extent, const std::vector<uint8_t>& raw,
                  std::vector<uint8_t>& rgba);

}  // namespace ocf::labs
