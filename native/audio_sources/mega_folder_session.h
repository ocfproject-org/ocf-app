// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <cstdint>
#include <filesystem>
#include <functional>
#include <memory>
#include <optional>
#include <stdexcept>
#include <string>
#include <vector>
namespace ocf::audio_sources {
// All failures use a fixed protocol code; never propagate SDK errors or paths.
class Failure final : public std::runtime_error {
 public: explicit Failure(const char* code) : std::runtime_error(code) {}
};
struct Item {
 std::string id, revision, name;
 bool folder;
 std::int64_t bytes;
};
struct SelectedFile {
 std::string token;
 std::filesystem::path path;
 std::int64_t bytes;
};
using Progress = std::function<void(std::int64_t received, std::int64_t total)>;
// One dedicated SDK per explicitly reviewed public-folder connection. Call all
// methods on a single background queue except cancel(), which is thread-safe.
// session_directory must be a new, exclusively owned, private directory created
// by platform storage. No SDK path, link or native token may be logged.
class MegaFolderSession final {
 public:
 explicit MegaFolderSession(std::filesystem::path session_directory);
 ~MegaFolderSession();
 MegaFolderSession(const MegaFolderSession&) = delete;
 MegaFolderSession& operator=(const MegaFolderSession&) = delete;
 void open(const std::string& link, const std::optional<std::string>& key,
           const std::optional<std::string>& password);
 std::vector<Item> list(const std::optional<std::string>& parent);
 void refresh();
 // Prepare before publishing the active transfer ID to a concurrent cancel
 // caller. This is the only method which clears a previous cancellation.
 void prepare_download();
 SelectedFile download(const std::string& item, const std::string& revision,
                       Progress progress);
 void cancel() noexcept;
 void dispose(const std::string& token);
 void close() noexcept;
 private:
 struct Impl;
 std::unique_ptr<Impl> impl_;
};
} // namespace ocf::audio_sources
