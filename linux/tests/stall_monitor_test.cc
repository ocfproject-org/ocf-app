// SPDX-License-Identifier: Apache-2.0
#include "stall_monitor.h"

#include <glib.h>

#include <chrono>
#include <fstream>
#include <iterator>
#include <string>
#include <thread>
#include <unistd.h>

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
  g_assert(argc == 2 || argc == 3);
  const std::string path = argv[1];
  if (argc == 3) {
    const std::string marker = argv[2];
    const auto read = [&path]() {
      std::ifstream stream(path);
      return std::string((std::istreambuf_iterator<char>(stream)),
                         std::istreambuf_iterator<char>());
    };
    ocf_stall_start();
    tick(true);
    std::this_thread::sleep_for(1100ms);
    g_assert(!g_file_test(path.c_str(), G_FILE_TEST_EXISTS));
    {
      std::ofstream file(marker);
      file << g_get_real_time() / 1000;
    }
    tick_until(true, "linux-start", path);
    ocf_stall_consent(false);  // Immediate in-session revocation, even if disk fails.
    const auto previous = read();
    std::this_thread::sleep_for(6200ms);
    g_assert(read() == previous);
    g_assert(unlink(marker.c_str()) == 0);
    ocf_stall_consent(true);  // A native call cannot override absent persisted consent.
    std::this_thread::sleep_for(1100ms);
    ocf_stall_stop();
    g_assert(read() == previous);
    return 0;
  }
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
