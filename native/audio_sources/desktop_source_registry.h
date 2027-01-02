// SPDX-License-Identifier: Apache-2.0
#pragma once
#include "mega_folder_session.h"
#include <memory>
#include <optional>
#include <string>
#include <utility>
namespace ocf::audio_sources {
// Cross-platform native desktop adapter state. Platform host must supply a
// securely owned, exclusively locked transfer root, after bounded recovery.
// No provider path or session token may be exposed outside private transports.
class DesktopSourceRegistry final {
 public:
 explicit DesktopSourceRegistry(std::filesystem::path verified_transfer_root);
 ~DesktopSourceRegistry();
 DesktopSourceRegistry(const DesktopSourceRegistry&)=delete;
 DesktopSourceRegistry& operator=(const DesktopSourceRegistry&)=delete;
 std::string open(const std::string& link,const std::optional<std::string>& key,const std::optional<std::string>& password);
 std::vector<Item> list(const std::string& session,const std::optional<std::string>& parent);
 void refresh(const std::string& session);
 SelectedFile download(const std::string& session,const std::string& item,const std::string& revision,const std::string& transfer);
 void cancel(const std::string& session,const std::string& transfer);
 std::optional<std::pair<std::int64_t,std::int64_t>> progress(const std::string& session,const std::string& transfer);
 void dispose(const std::string& session,const std::string& token);
 void close(const std::string& session);
 private:
 struct Impl;
 std::unique_ptr<Impl> impl_;
};
}
