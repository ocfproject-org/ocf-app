// SPDX-License-Identifier: Apache-2.0
#ifndef OCF_LABS_MILKDROP_ORIGINAL_COMPAT_H
#define OCF_LABS_MILKDROP_ORIGINAL_COMPAT_H

#include <algorithm>
#include <array>
#include <charconv>
#include <fstream>
#include <optional>
#include <string>
#include <string_view>
#include <vector>

namespace ocf::labs::milkdrop_original {

inline constexpr size_t kMaxPresetBytes = 128 * 1024;

// This is intentionally not a general MilkDrop import parser. Use only for
// the app's exact, verified Original pack and only after raw loading fails.
inline std::optional<std::string> restoreEquationContinuations(std::string_view data) {
  if (data.empty() || data.size() > kMaxPresetBytes ||
      data.find('\0') != std::string_view::npos) return std::nullopt;
  constexpr std::array<std::string_view, 2> prefixes = {"per_frame_", "per_pixel_"};
  std::array<std::vector<std::string_view>, prefixes.size()> groups;
  std::string untouched;
  bool foundContinuation = false;
  const auto identifierChar = [](char c) {
    return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
           (c >= '0' && c <= '9') || c == '_';
  };
  for (size_t start = 0; start < data.size();) {
    const auto end = data.find('\n', start);
    const auto width = (end == std::string_view::npos ? data.size() : end + 1) - start;
    auto row = data.substr(start, width);
    start += width;
    const auto raw = row;
    if (!row.empty() && row.back() == '\n') row.remove_suffix(1);
    if (!row.empty() && row.back() == '\r') row.remove_suffix(1);
    if (row.find('\r') != std::string_view::npos) return std::nullopt;

    bool kept = true;
    for (size_t family = 0; family < prefixes.size(); ++family) {
      const auto prefix = prefixes[family];
      if (row.substr(0, prefix.size()) != prefix) continue;
      const auto equal = row.find('=', prefix.size());
      if (equal == std::string_view::npos || equal == prefix.size()) continue;
      const auto decimal = row.substr(prefix.size(), equal - prefix.size());
      unsigned index = 0;
      const auto conversion = std::from_chars(decimal.data(), decimal.data() + decimal.size(),
                                               index);
      // Keep non-numbered categories such as per_frame_init_ unchanged.
      if (conversion.ec != std::errc{} ||
          conversion.ptr != decimal.data() + decimal.size()) continue;
      auto& group = groups[family];
      // Don't try to repair noncanonical sequences or ambiguous duplicates.
      if (index != group.size() + 1 || decimal.front() == '0') return std::nullopt;
      auto body = row.substr(equal + 1);
      const auto comment = std::min(body.find("//"), body.find("\\\\"));
      if (comment != std::string_view::npos) body = body.substr(0, comment);
      if (!group.empty() && !group.back().empty() && !body.empty() &&
          identifierChar(group.back().back()) && identifierChar(body.front())) {
        foundContinuation = true;
      }
      group.push_back(body);
      kept = false;
      break;
    }
    if (kept) untouched.append(raw);
  }
  if (!foundContinuation) return std::nullopt;
  if (!untouched.empty() && untouched.back() != '\n') untouched += '\n';
  for (size_t family = 0; family < prefixes.size(); ++family) {
    if (groups[family].empty()) continue;
    untouched.append(prefixes[family]);
    untouched += "1=";
    for (const auto body : groups[family]) untouched.append(body);
    untouched += '\n';
  }
  return untouched;
}

inline std::optional<std::string> readPreset(std::string_view path) {
  std::ifstream input(std::string(path), std::ios::binary);
  if (!input) return std::nullopt;
  std::string data(kMaxPresetBytes + 1, '\0');
  input.read(data.data(), static_cast<std::streamsize>(data.size()));
  if (input.bad() || !input.eof() || input.gcount() <= 0 ||
      input.gcount() > static_cast<std::streamsize>(kMaxPresetBytes)) return std::nullopt;
  data.resize(static_cast<size_t>(input.gcount()));
  return data;
}

}  // namespace ocf::labs::milkdrop_original

#endif  // OCF_LABS_MILKDROP_ORIGINAL_COMPAT_H
