// SPDX-License-Identifier: Apache-2.0
#include "stall_monitor.h"

#include <glib.h>

#include <chrono>
#include <fstream>
#include <iterator>
#include <string>
#include <thread>

namespace {
using namespace std::chrono_literals;

void tick(bool dart) {
  ocf_stall_pulse(OcfPulse::kGtk);
  if (dart) ocf_stall_pulse(OcfPulse::kDart);
}

void tick_until(bool dart, const std::string& event, const std::string& path) {
  for (int i = 0; i < 100; ++i) {
    if (dart) tick(true);
    else ocf_stall_pulse(OcfPulse::kGtk);
    std::ifstream stream(path);
    const std::string text((std::istreambuf_iterator<char>(stream)),
                           std::istreambuf_iterator<char>());
    if (text.find(event) != std::string::npos) return;
    std::this_thread::sleep_for(100ms);
  }
  g_error("Missing expected event: %s", event.c_str());
}
}  // namespace

int main(int argc, char** argv) {
  g_assert(argc == 2);
  const std::string path = argv[1];
  ocf_stall_start();
  ocf_stall_pulse(OcfPulse::kFrame);
  ocf_stall_pulse(OcfPulse::kInput);
  tick(true);
  tick_until(false, "first-input-check-dart-pulse-missing", path);
  tick_until(true, "dart-pulse-recovered", path);
  std::this_thread::sleep_for(6500ms);
  tick_until(true, "gtk-recovered", path);
  ocf_stall_stop();
}
