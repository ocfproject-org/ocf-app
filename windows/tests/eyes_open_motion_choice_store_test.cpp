// SPDX-License-Identifier: Apache-2.0
#include "../runner/eyes_open_motion_choice_store.h"

#include <array>
#include <atomic>
#include <cassert>
#include <string>
#include <thread>

namespace {
constexpr wchar_t kValue[] = L"OriginalMotionAcknowledgedV1";
}

int wmain(int argc, wchar_t** argv) {
  // Shell harness supplies only a disposable sandbox namespace, never the
  // production key. Read/write different processes to simulate a restart.
  if (argc != 3) return 2;
  const std::wstring key = L"Software\\OCF Motion Smoke\\" + std::wstring(argv[1]);
  const std::wstring action = argv[2];
  ocf::EyesOpenMotionChoiceStore store(key);
  if (action == L"initial") {
    assert(!store.Accepted());
    assert(RegSetKeyValueW(HKEY_CURRENT_USER, key.c_str(), L"PresetCacheReady",
                           REG_SZ, L"ready", sizeof(L"ready")) == ERROR_SUCCESS);
    assert(!store.Accepted());  // Presence of cache never opts the user in.
    const DWORD one = 1;
    assert(RegSetKeyValueW(HKEY_CURRENT_USER, key.c_str(), kValue, REG_BINARY,
                           &one, sizeof(one)) == ERROR_SUCCESS);
    assert(!store.Accepted());  // Wrong type is not a grant.
    const DWORD two = 2;
    assert(RegSetKeyValueW(HKEY_CURRENT_USER, key.c_str(), kValue, REG_DWORD,
                           &two, sizeof(two)) == ERROR_SUCCESS);
    assert(!store.Accepted());  // Unexpected value is not a grant.
  } else if (action == L"accept") {
    assert(!store.Accepted());
    std::array<std::thread, 12> contenders;
    std::atomic<unsigned> accepted{0};
    for (auto& t : contenders) t = std::thread([&] { if (store.Accept()) ++accepted; });
    for (auto& t : contenders) t.join();
    assert(accepted == contenders.size() && store.Accepted());
  } else if (action == L"reopen") {
    assert(store.Accepted());
    ocf::EyesOpenMotionChoiceStore other(key + L"-otherversion");
    assert(!other.Accepted());
  } else if (action == L"clean") {
    assert(RegDeleteTreeW(HKEY_CURRENT_USER, key.c_str()) == ERROR_SUCCESS);
    assert(!store.Accepted());
  } else {
    return 2;
  }
  return 0;
}
