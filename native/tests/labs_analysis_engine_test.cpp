// SPDX-License-Identifier: Apache-2.0
#include "../engine.h"

#include <cassert>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <thread>

using namespace std::chrono_literals;

template <class Predicate>
static bool wait_for(Predicate predicate) {
  for (int attempt = 0; attempt < 800; ++attempt) {
    if (predicate()) return true;
    std::this_thread::sleep_for(10ms);
  }
  return false;
}

int main(int argc, char** argv) {
  assert(argc == 2);
  auto* e = ocf_engine_new();
  assert(e);
  std::uint64_t first = 0;
  double left = 0, right = 0;
  auto result = [&] { return ocf_labs_analysis_latest(e, &first, &left, &right); };
  ocf_labs_spectrum spectrum{};
  auto spectrum_ready = [&] { return ocf_labs_analysis_spectrum(e, &spectrum); };
  auto exact_pair = [&] {
    assert(spectrum_ready() && spectrum.sample_rate == 48000 && spectrum.pair_count == 1);
    assert(std::abs(spectrum.left_hz[0] - 201) < .075);
    assert(std::abs(spectrum.right_hz[0] - 205) < .075);
    assert(spectrum.modulation_count == 0 && !spectrum.ambiguous);
  };
  ocf_master(e, 1);
  assert(ocf_play_recording(e, argv[1], 0, 0, 0) == 0);
  assert(wait_for([&] { return ocf_track_elapsed(e) > .15; }));
  assert(!result());
  assert(ocf_labs_analysis_enable(e, 1) == 0);
  assert(!result());
  assert(wait_for(result));
  exact_pair();
  assert(left > right * 1.98 && left < right * 2.02 && right > .05);
  const auto first_result = first;
  assert(ocf_pause(e) == 0 && !result() && !spectrum_ready());
  const auto paused = ocf_track_elapsed(e);
  assert(paused > 4.0);
  assert(ocf_track_seek(e, 0.5) == 0);
  assert(wait_for([&] { return ocf_track_seek_state(e) == OCF_SEEK_IDLE; }));
  assert(!result() && ocf_track_elapsed(e) == .5);
  assert(ocf_resume(e) == 0 && !result() && !spectrum_ready());
  assert(wait_for(result));
  exact_pair();
  assert(first >= 24000 && first != first_result && left > right * 1.98);
  assert(ocf_labs_analysis_enable(e, 0) == 0 && !result() && !spectrum_ready());
  assert(ocf_state(e) == OCF_PLAYING && ocf_track_elapsed(e) > 4.0);
  std::this_thread::sleep_for(160ms);
  assert(!result() && !spectrum_ready());
  assert(ocf_labs_analysis_enable(e, 1) == 0 && !result() && !spectrum_ready());
  assert(wait_for(result));
  exact_pair();
  assert(ocf_track_elapsed(e) > 8.0);
  assert(ocf_stop(e) == 0 && !result());
  ocf_engine_free(e);
  std::puts("Paced-null output: contiguous diagnostics reset across pause, seek and resume.");
}
