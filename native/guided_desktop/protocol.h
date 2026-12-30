// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <optional>
#include <string>
#include <string_view>

namespace ocf::guided {
enum class Scene { kModel, kBox, kPaths };
constexpr std::string_view kChannel = "org.ocfproject.ocf/desktop-guided-native";
constexpr std::string_view kUrl = "https://guided.ocf.invalid/index.html";
constexpr std::string_view kLocalUri = "ocf-guided://local/index.html";
constexpr size_t kMaxCommand = 131072;
constexpr size_t kMaxDocument = 12 * 1024 * 1024;
constexpr std::string_view kCsp =
    "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; "
    "connect-src 'none'; img-src data:; font-src data:; media-src 'none'; "
    "worker-src 'none'; object-src 'none'; frame-src 'none'; "
    "frame-ancestors 'none'; base-uri 'none'; form-action 'none'";
std::optional<Scene> ParseScene(std::string_view view_type);
std::string_view AssetName(Scene scene);
bool IsCommand(Scene scene, std::string_view method);
// Only exact closed command names and hex-encoded bytes enter fixed JS.
// JS protocol validates the same typed data schema as Android.
std::optional<std::string> InitializeScript(std::string_view json);
std::optional<std::string> CommandScript(Scene scene, std::string_view method,
                                          std::string_view json);
// The caller MUST authenticate both exact file payloads before assembly.
// Adds only fixed CSP and app-authored bridge, preserving the approved viewer.
std::optional<std::string> AssembleDocument(std::string_view verified_html,
                                             std::string_view verified_bridge);
}  // namespace ocf::guided
