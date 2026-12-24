// SPDX-License-Identifier: Apache-2.0
#include "../../../windows/runner/setup_update_cleanup.h"
#include <objbase.h>
#include <sddl.h>
#include "../../../windows/runner/setup_update_launch.h"

#include <chrono>
#include <memory>
#include <vector>

#include <filesystem>
#include <iostream>
#include <fstream>
#include <stdexcept>

namespace fs = std::filesystem;
namespace setup = ocf::setup_update;

void Require(bool condition, const char* message) {
  if (!condition) throw std::runtime_error(message);
}

// The child is only a copy of this locally compiled fixture, never an
// installer or downloaded executable. It records its own token and session.
struct LaunchIdentity {
  std::string sid;
  DWORD session;
  DWORD integrity;
};

std::vector<BYTE> TokenValue(HANDLE token, TOKEN_INFORMATION_CLASS type) {
  DWORD bytes = 0;
  GetTokenInformation(token, type, nullptr, 0, &bytes);
  Require(bytes != 0, "Could not size process token information");
  std::vector<BYTE> data(bytes);
  Require(GetTokenInformation(token, type, data.data(), bytes, &bytes),
          "Could not read process token information");
  return data;
}

LaunchIdentity CurrentIdentity() {
  HANDLE token = nullptr;
  Require(OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token),
          "Could not query current process token");
  std::unique_ptr<void, decltype(&CloseHandle)> guard(token, CloseHandle);
  const auto user = TokenValue(token, TokenUser);
  const auto label = TokenValue(token, TokenIntegrityLevel);
  const auto* tokenUser = reinterpret_cast<const TOKEN_USER*>(user.data());
  const auto* tokenLabel =
      reinterpret_cast<const TOKEN_MANDATORY_LABEL*>(label.data());
  const PSID integritySid = tokenLabel->Label.Sid;
  Require(IsValidSid(integritySid), "Invalid token integrity SID");
  const auto count = *GetSidSubAuthorityCount(integritySid);
  Require(count != 0, "Missing integrity authority");
  DWORD session = 0;
  Require(ProcessIdToSessionId(GetCurrentProcessId(), &session),
          "Could not query process Windows session");
  LPSTR sid = nullptr;
  Require(ConvertSidToStringSidA(tokenUser->User.Sid, &sid),
          "Could not render process SID");
  const LaunchIdentity result{
      sid, session, *GetSidSubAuthority(integritySid, count - 1)};
  LocalFree(sid);
  return result;
}

fs::path CurrentExecutable() {
  std::wstring path(32768, L'\0');
  const auto length =
      GetModuleFileNameW(nullptr, path.data(), static_cast<DWORD>(path.size()));
  Require(length > 0 && length < path.size(), "Could not resolve fixture executable");
  path.resize(length);
  return fs::path(path);
}

const auto kChildName = L"ocf-setup-launch-fixture.exe";
const auto kProofDir = L"native launch witness";

int WriteLaunchWitness(const fs::path& executable) {
  const auto identity = CurrentIdentity();
  const auto dir = executable.parent_path();
  const auto stem = L"witness-" + std::to_wstring(GetCurrentProcessId());
  const auto pending = dir / (stem + L".pending");
  const auto complete = dir / (stem + L".txt");
  {
    std::ofstream output(pending, std::ios::binary);
    output << identity.sid << ' ' << identity.session << ' '
           << identity.integrity << '\n';
    output.flush();
    Require(output.good(), "Could not write launch witness");
  }
  fs::rename(pending, complete);
  return 0;
}

void PumpOwnerMessages() {
  MSG message;
  while (PeekMessageW(&message, nullptr, 0, 0, PM_REMOVE)) {
    TranslateMessage(&message);
    DispatchMessageW(&message);
  }
}

void VerifyNativeLaunch(const fs::path& local) {
  const auto root = local / kProofDir;
  Require(fs::create_directory(root), "Native launch witness path must be new");
  const auto child = root / kChildName;
  fs::copy_file(CurrentExecutable(), child);
  const auto identity = CurrentIdentity();

  struct OwnerWindow {
    HWND value;
    ~OwnerWindow() {
      if (value) DestroyWindow(value);
    }
  };
  const OwnerWindow owner{CreateWindowExW(
      0, L"STATIC", L"OCF setup handoff test", WS_OVERLAPPED,
      0, 0, 1, 1, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr)};
  Require(owner.value != nullptr, "Could not create native owner window");
  setup::SetupLaunch launch;
  Require(launch.Poll() == -1, "Idle native launcher reported success");
  Require(!launch.Begin(nullptr, child.native()), "Missing owner was admitted");
  Require(!launch.Begin(owner.value, L""), "Empty path was admitted");
  Require(launch.Begin(owner.value, child.native()), "Native handoff did not begin");
  Require(!launch.Begin(owner.value, child.native()), "Duplicate handoff was admitted");

  const auto deadline =
      std::chrono::steady_clock::now() + std::chrono::seconds(30);
  int status = 0;
  do {
    PumpOwnerMessages();
    status = launch.Poll();
    if (status != 0) break;
    Sleep(25);
  } while (std::chrono::steady_clock::now() < deadline);
  Require(status == 1, "Shell did not accept the native synthetic handoff");
  Require(launch.Poll() == -1, "Completed handoff was reported twice");

  fs::path witness;
  size_t count = 0;
  do {
    PumpOwnerMessages();
    count = 0;
    for (const auto& entry : fs::directory_iterator(root)) {
      if (entry.path().filename().wstring().rfind(L"witness-", 0) == 0 &&
          entry.path().extension() == L".txt") {
        witness = entry.path();
        ++count;
      }
    }
    if (count != 0) break;
    Sleep(25);
  } while (std::chrono::steady_clock::now() < deadline);
  Require(count == 1, "Expected exactly one synthetic child witness");

  std::ifstream input(witness, std::ios::binary);
  LaunchIdentity received{};
  Require(static_cast<bool>(input >> received.sid >> received.session >>
                            received.integrity),
          "Native launch witness was incomplete");
  Require(received.sid == identity.sid, "Native launch changed Windows user");
  Require(received.session == identity.session, "Native launch changed Windows session");
  Require(received.integrity <= identity.integrity,
          "Native launch elevated the child token");
  std::cout << "Native ShellExecuteEx opened one local synthetic child; "
               "same Windows user/session, no elevation. No Setup or policy bypass.\n";
}

int wmain(int argc, wchar_t** argv) {
  try {
    const auto executable = CurrentExecutable();
    if (argc == 1 && executable.filename() == kChildName &&
        executable.parent_path().filename() == kProofDir) {
      return WriteLaunchWitness(executable);
    }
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
    VerifyNativeLaunch(local);
    return 0;
  } catch (const std::exception& e) {
    std::cerr << e.what() << '\n';
    return 1;
  }
}
