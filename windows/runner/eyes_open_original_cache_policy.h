// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <string>
#include <string_view>

namespace ocf::windows_original {

constexpr std::size_t kMaxPresetBytes = 128u << 10;
using PresetDigest = std::array<std::uint8_t, 32>;

// The currently pinned Original pack has only ASCII basenames. Do not extend
// the accepted filesystem language without checking any replacement pin.
inline bool SafePresetName(std::string_view name) {
  if (name.size() <= 5 || name.size() > 255 ||
      name.find_first_not_of(" !#$%&'()+,-.0123456789;=@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz{}~") !=
          std::string_view::npos) {
    return false;
  }
  std::string folded(name);
  for (char& c : folded) {
    if (c >= 'a' && c <= 'z') c = static_cast<char>(c - 'a' + 'A');
  }
  if (folded.compare(folded.size() - 5, 5, ".MILK") != 0) return false;
  const auto first_dot = folded.find('.');
  const auto last_non_space = folded.find_last_not_of(' ', first_dot - 1);
  if (first_dot == 0 || last_non_space == std::string::npos) return false;
  const std::string_view first_component(folded.data(), last_non_space + 1);
  if (first_component == "CON" || first_component == "PRN" ||
      first_component == "AUX" || first_component == "NUL") return false;
  if (first_component.size() == 4 &&
      (first_component.substr(0, 3) == "COM" ||
       first_component.substr(0, 3) == "LPT") &&
      first_component.back() >= '1' && first_component.back() <= '9') {
    return false;
  }
  return true;
}

template <class Consent, class Reader>
auto AuthorizedPresetRead(Consent&& consent, Reader&& read,
                          std::string_view name, std::size_t length)
    -> decltype(read()) {
  // Keep this first: an existing verified cache never implies consent.
  if (!consent() || !SafePresetName(name) || !length ||
      length > kMaxPresetBytes) return {};
  return read();
}

}  // namespace ocf::windows_original
