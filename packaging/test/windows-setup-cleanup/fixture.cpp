// SPDX-License-Identifier: Apache-2.0
#include "../../../windows/runner/setup_update_cleanup.h"

#include <filesystem>
#include <iostream>
#include <fstream>
#include <stdexcept>

namespace fs = std::filesystem;
namespace setup = ocf::setup_update;

void Require(bool condition, const char* message) {
  if (!condition) throw std::runtime_error(message);
}
int wmain(int argc, wchar_t** argv) {
  try {
    Require(argc == 2, "Expected one disposable fixture directory");
    const fs::path local = argv[1];
    Require(SetEnvironmentVariableW(L"LOCALAPPDATA", local.c_str()),
            "Could not isolate LOCALAPPDATA");
    const auto root = local / L"OCF Setup Staging";
    const auto slot = root / L"slot-1";
    const auto name = L"ocf-preview_0.1.0-alpha.246_windows-x64-setup.exe";
    const auto staged = slot / name;
    fs::create_directories(slot);
    std::ofstream(staged) << "synthetic executable bytes, never launched";
    const auto unrelated = local / name;
    std::ofstream(unrelated) << "unrelated file";
    Require(!setup::ReclaimCompletedSetup(unrelated.native()) && fs::exists(unrelated),
            "Unrelated file was not protected");
    auto running = CreateMutexW(nullptr, FALSE, L"Local\\OCFProject.OCF.Windows.User.SetupActive");
    Require(running != nullptr, "Could not acquire synthetic active Setup mutex");
    Require(!setup::ReclaimCompletedSetup(staged.native()) && fs::exists(staged),
            "Active Setup mutex did not protect the fixture");
    CloseHandle(running);
    auto file = CreateFileW(staged.c_str(), GENERIC_READ, 0, nullptr,
                            OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
    Require(file != INVALID_HANDLE_VALUE, "Could not lock synthetic setup file");
    Require(!setup::ReclaimCompletedSetup(staged.native()) && fs::exists(staged),
            "Busy Windows handle did not protect the fixture");
    CloseHandle(file);
    auto link = slot / L"alias.exe";
    Require(CreateHardLinkW(link.c_str(), staged.c_str(), nullptr), "Could not create isolated hard link");
    Require(!setup::ReclaimCompletedSetup(staged.native()) && fs::exists(link),
            "Multiple-link file was not protected");
    fs::remove(link);
    const auto junctionFile = root / L"slot-2" / name;
    Require(fs::exists(junctionFile) &&
            !setup::ReclaimCompletedSetup(junctionFile.native()) &&
            fs::exists(junctionFile), "Reparse slot was not protected");
    Require(setup::ReclaimCompletedSetup(staged.native()) && !fs::exists(staged),
            "Stopped exclusive owned fixture was not reclaimed");
    std::cout << "Protected active, busy, reparse, hard-linked and unrelated paths; reclaimed exact closed fixture.\n";
    return 0;
  } catch (const std::exception& e) {
    std::cerr << e.what() << '\n';
    return 1;
  }
}
