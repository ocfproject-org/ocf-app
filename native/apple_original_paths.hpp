// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <filesystem>
#include <string>

namespace ocf::apple {

// The future platform cache must resolve an exact catalog name and verify its
// digest before calling this. This is a second boundary: only sibling subdirs
// in one immutable pack, not arbitrary paths, aliases, or symlinks.
inline bool originalPaths(const std::filesystem::path& preset,
                          const std::filesystem::path& textures) {
  namespace fs = std::filesystem;
  const auto folder = preset.parent_path();
  const auto root = folder.parent_path();
  const auto name = preset.filename().string();
  if (!preset.is_absolute() || !textures.is_absolute() ||
      preset != preset.lexically_normal() || textures != textures.lexically_normal() ||
      name.empty() || name.size() > 255 || name.find_first_of("/\\:") != name.npos ||
      preset.extension() != ".milk" || folder.filename() != "Milkdrop-Original" ||
      textures.filename() != "textures" || textures.parent_path() != root ||
      root.filename().string().rfind(".milkdrop-", 0) != 0) return false;
  for (unsigned char c : name) if (c < 32 || c == 127) return false;
  const auto plain = [](const fs::path& path, fs::file_type type) {
    std::error_code error;
    return fs::symlink_status(path, error).type() == type && !error;
  };
  return plain(root, fs::file_type::directory) && plain(folder, fs::file_type::directory) &&
         plain(textures, fs::file_type::directory) && plain(preset, fs::file_type::regular);
}

}  // namespace ocf::apple
