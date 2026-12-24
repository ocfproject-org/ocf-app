// SPDX-License-Identifier: Apache-2.0
#include "stall_monitor.h"

#include <fcntl.h>
#include <glib.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>

#include <array>
#include <atomic>
#include <chrono>
#include <condition_variable>
#include <cstring>
#include <mutex>
#include <system_error>
#include <thread>

namespace {
std::array<std::atomic<gint64>, 4> pulses{};
std::thread worker;
std::mutex mutex;
std::condition_variable wake;
bool stopping = false;
std::atomic<bool> collecting{false};
std::atomic<bool> consent_allowed{true};
constexpr gint64 kStallUs = 5 * G_USEC_PER_SEC;
constexpr off_t kMaxBytes = 16 * 1024;

// The explicit opt-in marker is shared with Dart, and never created here.
gint64 consent_epoch() {
  if (!consent_allowed.load()) return 0;
  g_autofree gchar* path = g_build_filename(
      g_get_user_state_dir(), "ocf-preview", "diagnostics", "consent-v1", nullptr);
  const int fd = open(path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
  if (fd < 0) return 0;
  struct stat info {};
  char raw[14] = {};
  const bool valid = fstat(fd, &info) == 0 && S_ISREG(info.st_mode) &&
      info.st_uid == geteuid() && info.st_size == 13 &&
      read(fd, raw, 13) == 13;
  close(fd);
  if (!valid) return 0;
  for (int i = 0; i < 13; ++i) if (raw[i] < '0' || raw[i] > '9') return 0;
  const auto epoch = g_ascii_strtoll(raw, nullptr, 10);
  return epoch > 0 && epoch <= g_get_real_time() / 1000 ? epoch : 0;
}

// Write on the worker only, never on the GTK/Flutter threads being monitored.
// The only payloads are literal diagnostic events and elapsed seconds.
void record(gint64 began, gint64 epoch, const char* event) {
  if (epoch == 0 || consent_epoch() != epoch) return;
  g_autofree gchar* folder =
      g_build_filename(g_get_user_state_dir(), "ocf-preview", "diagnostics", nullptr);
  const int directory = open(folder, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW);
  if (directory < 0) return;
  const int log = openat(directory, "linux-stall-v1.log",
                         O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW |
                             O_CLOEXEC | O_NONBLOCK,
                         0600);
  close(directory);
  if (log < 0) return;

  struct stat info {};
  if (flock(log, LOCK_EX | LOCK_NB) == 0 && fstat(log, &info) == 0 &&
      S_ISREG(info.st_mode) && info.st_uid == geteuid() && info.st_nlink == 1 &&
      (info.st_mode & 0077) == 0) {
    g_autofree gchar* line = g_strdup_printf(
        "+%" G_GINT64_FORMAT "s %s\n",
        (g_get_monotonic_time() - began) / G_USEC_PER_SEC, event);
    const size_t length = strlen(line);
    if (info.st_size + static_cast<off_t>(length) <= kMaxBytes ||
        ftruncate(log, 0) == 0) {
      const auto written = write(log, line, length);
      (void)written;
    }
  }
  close(log);
}

void run(gint64 began) {
  gint64 active = consent_epoch();
  collecting.store(active != 0);
  if (active != 0) record(began, active, "linux-start");
  bool got_frame = false, got_input = false, got_dart = false;
  bool gtk_stalled = false, dart_stalled = false, no_frame = false;
  bool input_sampled = false;
  auto last_sample = began;
  for (;;) {
    std::unique_lock<std::mutex> lock(mutex);
    if (wake.wait_for(lock, std::chrono::milliseconds(500),
                      [] { return stopping; })) {
      lock.unlock();
      record(began, active, "linux-exit");
      collecting.store(false);
      return;
    }
    lock.unlock();

    const auto now = g_get_monotonic_time();
    const auto consent = consent_epoch();
    if (consent != active) {
      collecting.store(false);
      active = consent;
      for (auto& pulse : pulses) pulse.store(0);
      pulses[0].store(now);
      began = last_sample = now;
      // First-frame failure is meaningful only when consent predated launch.
      got_frame = true;
      got_input = got_dart = false;
      gtk_stalled = dart_stalled = no_frame = input_sampled = false;
      collecting.store(active != 0);
      if (active != 0) record(began, active, "linux-start");
    }
    if (active == 0) continue;
    const auto gtk = pulses[0].load();
    const auto dart = pulses[1].load();
    const auto frame = pulses[2].load();
    const auto input = pulses[3].load();
    if (dart != 0 && !got_dart) {
      got_dart = true;
      record(began, active, "dart-responsive");
    }
    if (frame != 0 && !got_frame) {
      got_frame = true;
      record(began, active, "first-flutter-frame");
    }
    if (input != 0 && !got_input) {
      got_input = true;
      record(began, active, "first-pointer-press");
    }
    if (now - last_sample > kStallUs) {
      // Avoid declaring a stall immediately after the whole process was paused.
      last_sample = now;
      continue;
    }
    last_sample = now;
    const auto stale = [now](gint64 pulse) { return now - pulse > kStallUs; };
    if (!got_frame && !no_frame && stale(began)) {
      no_frame = true;
      record(began, active, "first-frame-missing");
    }
    if (stale(gtk) != gtk_stalled) {
      gtk_stalled = !gtk_stalled;
      record(began, active, gtk_stalled ? "gtk-stalled" : "gtk-recovered");
    }
    // If GTK cannot dispatch channel messages, a missing Dart reply is
    // inconclusive. Only distinguish the Dart path when GTK still ticks.
    if (!gtk_stalled && got_dart && stale(dart) != dart_stalled) {
      dart_stalled = !dart_stalled;
      record(began, active, dart_stalled ? "dart-pulse-missing" : "dart-pulse-recovered");
    }
    if (got_input && !input_sampled && stale(input)) {
      input_sampled = true;
      if (gtk_stalled) {
        record(began, active, "first-input-check-gtk-stalled");
      } else if (!got_dart || dart_stalled) {
        record(began, active, "first-input-check-dart-pulse-missing");
      } else {
        record(began, active, "first-input-check-gtk-and-dart-responsive");
      }
    }
  }
}
}  // namespace

void ocf_stall_start() {
  const auto now = g_get_monotonic_time();
  for (auto& pulse : pulses) pulse.store(0);
  pulses[0].store(now);
  stopping = false;
  collecting.store(consent_epoch() != 0);
  try {
    worker = std::thread(run, now);
  } catch (const std::system_error&) {
    // A resource-limited system can still run OCF without the extra monitor.
  }
}

void ocf_stall_consent(bool enabled) {
  consent_allowed.store(enabled);
  if (!enabled) collecting.store(false);
}

void ocf_stall_pulse(OcfPulse pulse) {
  if (!collecting.load()) return;
  auto& target = pulses[static_cast<size_t>(pulse)];
  const auto now = g_get_monotonic_time();
  if (pulse == OcfPulse::kFrame || pulse == OcfPulse::kInput) {
    gint64 empty = 0;
    target.compare_exchange_strong(empty, now);
  } else {
    target.store(now);
  }
}

void ocf_stall_stop() {
  {
    std::lock_guard<std::mutex> lock(mutex);
    stopping = true;
  }
  wake.notify_one();
  if (worker.joinable()) worker.join();
}
