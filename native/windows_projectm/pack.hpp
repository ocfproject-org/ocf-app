// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <atomic>
#include <filesystem>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <vector>

namespace ocf::windows_visualizer {
struct PackStatus {
  std::string state = "working";
  std::vector<std::string> names;
  size_t completed = 0, total = 4912582;
  unsigned downloads = 0; // disposable candidate receipt only
};
struct PresetChoice {
  std::filesystem::path file, textures;
  std::string expected_sha;
};
std::string Utf8(const std::filesystem::path&);
std::optional<std::string> ReadVerifiedPreset(const PresetChoice&);
std::filesystem::path PrivateVisualizerRoot();
bool OriginalMotionAccepted();
bool RememberOriginalMotion();

// The render owner releases its lease before Remove can be admitted. Pack
// work never touches the Flutter engine or the playback/audio callback.
class OriginalPack final : public std::enable_shared_from_this<OriginalPack> {
 public:
  static std::shared_ptr<OriginalPack> Open();
  ~OriginalPack();
  PackStatus Status() const;
  bool Download(bool motion_accepted);
  bool Remove();
  std::optional<PresetChoice> Resolve(const std::string& name) const;
  std::optional<std::string> LastOriginal() const;
  std::optional<int> Rotation() const;
  void Remember(const std::string& name);
  void Remember(int seconds);
  void Stop() noexcept;

 private:
  explicit OriginalPack(std::filesystem::path root);
  void Restore();
  void PersistLocked();
  void Finish(std::vector<std::string>, std::vector<std::string>);
  void Fail();
  const std::filesystem::path root_;
  mutable std::mutex mutex_;
  std::atomic<bool> stopping_{false};
  PackStatus status_;
  std::vector<std::string> hashes_;
  std::string last_;
  int rotation_ = -1;
  void* lock_ = nullptr;
};
}  // namespace ocf::windows_visualizer
