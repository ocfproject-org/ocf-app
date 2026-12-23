// SPDX-License-Identifier: Apache-2.0
#define OCF_LABS_ANALYSIS_TEST_HOOKS
#include "../labs_analysis_worker.hpp"

#include <array>
#include <cassert>
#include <cstdio>

using namespace std::chrono_literals;

template <class Test>
bool wait_for(Test test) {
  for (int i = 0; i < 500; ++i) {
    if (test()) return true;
    std::this_thread::sleep_for(2ms);
  }
  return false;
}

int main() {
  using ocf::LabsAnalysisWorker;
  auto* worker = new LabsAnalysisWorker;
  worker->set_enabled(true);
  assert(wait_for([&] { return worker->poll_count_for_test() >= 3; }));
  auto start = std::chrono::steady_clock::now();
  worker->set_enabled(false);
  const auto disable = std::chrono::steady_clock::now() - start;
  assert(!worker->feed.active());
  std::this_thread::sleep_for(20ms); // Permit one in-flight off-thread drain.
  auto count = worker->poll_count_for_test();
  std::this_thread::sleep_for(130ms);
  assert(worker->poll_count_for_test() == count);

  worker->fail_next_activation_for_test();
  worker->set_enabled(true);
  assert(wait_for([&] { return !worker->feed.active(); }));
  std::array<ocf::Stereo, 128> frames{};
  assert(!worker->feed.publish(frames.data(), frames.size(), 48000, 0, 1));
  LabsAnalysisWorker::Sample sample;
  assert(!worker->latest(sample));
  worker->set_enabled(true);
  assert(wait_for([&] { return worker->poll_count_for_test() > count; }));
  assert(worker->feed.publish(frames.data(), frames.size(), 48000, 0, 2));
  assert(!worker->latest(sample));  // New activation requires a fresh window.
  worker->set_enabled(false);
  std::this_thread::sleep_for(20ms);
  count = worker->poll_count_for_test();
  std::this_thread::sleep_for(130ms);
  assert(worker->poll_count_for_test() == count);

  start = std::chrono::steady_clock::now();
  delete worker;
  const auto join = std::chrono::steady_clock::now() - start;
  std::printf("disabled silent, failure recovers; disable %.3f us, idle destructor join %.3f us\n",
              std::chrono::duration<double, std::micro>(disable).count(),
              std::chrono::duration<double, std::micro>(join).count());
}
