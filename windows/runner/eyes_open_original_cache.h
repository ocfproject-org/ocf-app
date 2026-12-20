// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "eyes_open_motion_choice_store.h"
#include "eyes_open_original_cache_policy.h"

#include <filesystem>
#include <optional>
#include <string>

namespace ocf::windows_original {

// Read-only native loader boundary. The caller must obtain name, size and
// digest from the pinned, independently verified source archive, never a
// mutable cache receipt or arguments supplied by Flutter. root is an
// application-selected committed cache directory, not a channel parameter.
// No file path or unverified bytes may escape this boundary.
std::optional<std::string> ReadOriginalPreset(
    const EyesOpenMotionChoiceStore& motion_choice,
    const std::filesystem::path& root, std::string_view name, std::size_t length,
    const PresetDigest& expected);

}  // namespace ocf::windows_original
