// SPDX-License-Identifier: Apache-2.0
#ifndef OCF_WINDOWS_REMINDER_EXECUTOR_H_
#define OCF_WINDOWS_REMINDER_EXECUTOR_H_
#include <windows.h>
#include <roapi.h>
#include <condition_variable>
#include <deque>
#include <functional>
#include <mutex>
#include <thread>

namespace ocf::windows_reminders {
// A bounded FIFO thread for synchronous WinRT calls: scheduling hundreds of
// dated records or OS status queries must not block Flutter's platform thread.
// The STA lasts for the thread lifetime, as required for WinRT factory caches.
class QueueExecutor {
 public:
  QueueExecutor() : thread_([this] { Run(); }) {}
  ~QueueExecutor() {
    {
      std::lock_guard lock(mutex_);
      stopping_ = true;
    }
    changed_.notify_one();
    if (thread_.joinable()) thread_.join();
  }
  QueueExecutor(const QueueExecutor&) = delete;
  QueueExecutor& operator=(const QueueExecutor&) = delete;
  bool Submit(std::function<void()> job) noexcept {
    try {
      {
        std::lock_guard lock(mutex_);
        if (stopping_ || waiting_.size() >= 8 || !job) return false;
        waiting_.push_back(std::move(job));
      }
      changed_.notify_one();
      return true;
    } catch (...) { return false; }
  }
 private:
  void Run() noexcept {
    const HRESULT apartment = RoInitialize(RO_INIT_SINGLETHREADED);
    while (true) {
      std::function<void()> job;
      {
        std::unique_lock lock(mutex_);
        changed_.wait(lock, [this] { return stopping_ || !waiting_.empty(); });
        if (waiting_.empty()) break;
        job = std::move(waiting_.front());
        waiting_.pop_front();
      }
      // A job owns its reply and is responsible for reporting actual failure.
      // An unexpected exception must not terminate the scheduling thread.
      try { job(); } catch (...) {}
    }
    if (SUCCEEDED(apartment)) RoUninitialize();
  }
  std::mutex mutex_;
  std::condition_variable changed_;
  std::deque<std::function<void()>> waiting_;
  bool stopping_ = false;
  std::thread thread_;
};
}  // namespace ocf::windows_reminders
#endif
