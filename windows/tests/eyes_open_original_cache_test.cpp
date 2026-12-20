// SPDX-License-Identifier: Apache-2.0
#include "../runner/eyes_open_original_cache.h"

#include <fstream>
#include <iostream>

namespace fs = std::filesystem;
using ocf::windows_original::PresetDigest;
using ocf::windows_original::ReadOriginalPreset;

int wmain(int argc, wchar_t** argv) {
  if (argc != 3) return 1;
  const fs::path test_root(argv[1]);
  const std::wstring scope(argv[2]);
  if (scope.size() != 32 ||
      scope.find_first_not_of(L"0123456789abcdef") != scope.npos) return 2;
  const auto key = std::wstring(L"Software\\OCF Original Cache Smoke\\") + scope;
  const ocf::EyesOpenMotionChoiceStore choice(key);
  const fs::path cache = test_root / "real-cache";
  const auto selected = cache / "Milkdrop-Original" / "fixture.milk";
  const std::string fixture("fixture preset bytes\n");
  const PresetDigest expected{
      0xf8, 0x5, 0xa6, 0xd4, 0x4e, 0x10, 0x4b, 0x8b,
      0xb1, 0x3f, 0x98, 0x34, 0x10, 0xba, 0xe, 0x9f,
      0xed, 0xac, 0xa, 0x22, 0x5d, 0xa2, 0xa6, 0xeb,
      0xc1, 0x1e, 0xfe, 0x70, 0xef, 0x93, 0xf1, 0x45};
  const auto read = [&](const fs::path& root, const std::string& name,
                        const PresetDigest& digest) {
    return ReadOriginalPreset(choice, root, name, fixture.size(), digest);
  };
  {
    std::ofstream out(selected, std::ios::binary);
    out.write(fixture.data(), static_cast<std::streamsize>(fixture.size()));
    if (!out.good()) return 3;
  }
  if (read(cache, "fixture.milk", expected)) return 4;
  if (!choice.Accept()) return 5;
  if (read(cache, "fixture.milk", expected) != fixture) return 6;
  auto wrong_hash = expected;
  wrong_hash.back() ^= 1;
  if (read(cache, "fixture.milk", wrong_hash) ||
      read(cache, "../fixture.milk", expected) ||
      read(cache, "fixture.milk:stream", expected) ||
      read(cache / ".", "fixture.milk", expected) ||
      read(test_root / "junction", "fixture.milk", expected) ||
      read(test_root / "nested-cache", "fixture.milk", expected)) return 7;
  const auto hard = selected.parent_path() / "hardlink.milk";
  if (!CreateHardLinkW(hard.c_str(), selected.c_str(), nullptr)) return 8;
  if (read(cache, "hardlink.milk", expected) ||
      read(cache, "fixture.milk", expected)) return 9;
  if (!DeleteFileW(hard.c_str())) return 10;
  if (read(cache, "fixture.milk", expected) != fixture) return 11;
  {
    std::ofstream out(selected, std::ios::binary | std::ios::trunc);
    const std::string altered(fixture.size(), 'x');
    out.write(altered.data(), static_cast<std::streamsize>(altered.size()));
    if (!out.good()) return 12;
  }
  if (read(cache, "fixture.milk", expected)) return 13;
  std::cout << "Verified Win32 Original read: consent, exact SHA, leaf/ancestor junctions, hard links and tampering\n";
  return 0;
}
