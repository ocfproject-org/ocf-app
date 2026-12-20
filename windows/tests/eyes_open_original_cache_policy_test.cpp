// SPDX-License-Identifier: Apache-2.0
#include "../runner/eyes_open_original_cache_policy.h"

#include <iostream>
#include <optional>

int main() {
  using ocf::windows_original::AuthorizedPresetRead;
  using ocf::windows_original::SafePresetName;
  for (const std::string_view name : {
           "Author - Preset [2] + Stuff.milk", "COM10.milk", "Normal.MILK",
           "Scene (A-B) #4; 4% & more.milk"}) {
    if (!SafePresetName(name)) return 1;
  }
  for (const std::string_view name : {
           "", "/Outside.milk", "..\\outside.milk", "name.milk:ads",
           "Nul.foo.milk", "cOm1 .milk", "lPT9.milk", "CON.milk",
           "fake.milk ", ".milk", "   .milk", "splash.exe", "bad?.milk",
           "Volume|.milk", "Alpha.milk.", "not_ascii-é.milk"}) {
    if (SafePresetName(name)) return 2;
  }
  if (SafePresetName(std::string("N\0ame.milk", 10)) ||
      SafePresetName(std::string(251, 'a') + ".milk")) return 3;

  int choice_calls = 0;
  int reads = 0;
  bool accepted = false;
  auto choice = [&] { ++choice_calls; return accepted; };
  auto read = [&] { ++reads; return std::optional<int>(123); };
  if (AuthorizedPresetRead(choice, read, "cached.milk", 1) ||
      choice_calls != 1 || reads != 0) return 4;
  accepted = true;
  if (AuthorizedPresetRead(choice, read, "bad:cache.milk", 1) ||
      AuthorizedPresetRead(choice, read, "cached.milk", 0) ||
      AuthorizedPresetRead(choice, read, "cached.milk", 131073) ||
      choice_calls != 4 || reads != 0) return 5;
  if (AuthorizedPresetRead(choice, read, "cached.milk", 131072) != 123 ||
      choice_calls != 5 || reads != 1) return 6;
  std::cout << "Portable Windows Original basename and consent-before-access policy passed\n";
}
