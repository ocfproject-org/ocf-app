// SPDX-License-Identifier: Apache-2.0
#pragma once
#include "portable_backup_cipher.h"
#include <filesystem>
#include <memory>
#include <optional>
namespace ocf::audio_sources {
// OS-personal private data (Linux Secret Service; Windows user DPAPI). No
// ordinary preferences, application library paths, environment key fallback,
// plaintext credential files or broad cache deletion.
class DesktopPrivateStorage final {
 public:
 DesktopPrivateStorage();
 ~DesktopPrivateStorage();
 DesktopPrivateStorage(const DesktopPrivateStorage&)=delete;
 DesktopPrivateStorage& operator=(const DesktopPrivateStorage&)=delete;
 std::filesystem::path transfer_root() const;
 std::optional<Bytes> read();
 void replace(const Bytes& bytes);
 private:
 struct Impl;
 std::unique_ptr<Impl> impl_;
};
}
