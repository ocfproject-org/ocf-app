// SPDX-License-Identifier: Apache-2.0
// Runs only in the dedicated disposable standard-user hosted Windows rehearsal.
#include "../../../native/windows_reminders/reminder_toasts.h"
#include "../../../native/windows_reminders/reminder_executor.h"
#include <atomic>
#include <future>
#include <chrono>
#include <iostream>
#include <wrl/client.h>
#include <notificationactivationcallback.h>
#include <winrt/Windows.UI.Notifications.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <windows.h>
#include <roapi.h>

using namespace ocf::windows_reminders;
int64_t NowMs() {
  return std::chrono::duration_cast<std::chrono::milliseconds>(
      std::chrono::system_clock::now().time_since_epoch()).count();
}
Request Row(std::string action, int64_t epoch) {
  return {Id(action, epoch), std::move(action), epoch, "device"};
}
int wmain(int argc, wchar_t** argv) {
  // Match the installed runner's lasting UI-thread apartment so projected
  // WinRT activation factories outlive sequential native API calls.
  struct WinRtScope {
    HRESULT hr = RoInitialize(RO_INIT_SINGLETHREADED);
    ~WinRtScope() { if (SUCCEEDED(hr)) RoUninitialize(); }
  } apartment;
  if (FAILED(apartment.hr)) return 19;
  if (argc != 2) return 1;
  const std::wstring_view command(argv[1]);
  ToastQueue queue{std::wstring(kAumid)};
  if (command == L"worker") {
    // Exercise the same bounded FIFO used by Flutter, including an occupied
    // worker while the submitting thread makes progress, then actual native
    // registration/scheduling/readback/cancellation on the worker STA.
    std::promise<void> started, release;
    std::promise<bool> complete;
    auto started_signal = started.get_future();
    auto release_signal = release.get_future().share();
    auto result = complete.get_future();
    std::atomic<int> phase{0};
    QueueExecutor worker;
    if (!worker.Submit([&] { phase = 1; started.set_value(); release_signal.wait(); phase = 2; })) return 20;
    if (started_signal.wait_for(std::chrono::seconds(5)) != std::future_status::ready) {
      release.set_value(); return 21;
    }
    const bool second = worker.Submit([&] {
      const bool ordered = phase.load() == 2;
      const auto status = queue.RegisterIfMissing();
      const auto epoch = NowMs() + 900000;
      const bool scheduled = status.available && status.enabled &&
          queue.Replace({Row("morning", epoch)}, "es") && queue.Read().scheduled == 1;
      const bool canceled = queue.Cancel() && queue.Read().scheduled == 0;
      // Exercise the genuine native capacity boundary, but all synthetic
      // records are far in the future and are removed before the probe exits.
      std::vector<Request> bulk;
      for (size_t i = 0; i < kLimit; ++i) bulk.push_back(Row("reality", epoch + static_cast<int64_t>(i) * 60000));
      const auto start = std::chrono::steady_clock::now();
      const bool whole = queue.Replace(bulk, "en") && queue.Read().scheduled == static_cast<int>(kLimit);
      const bool cleared = queue.Cancel() && queue.Read().scheduled == 0;
      std::cerr << "WINDOWS_REMINDER_NATIVE_WORKER_BULK count=" << kLimit << " ms="
                << std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-start).count()
                << " exact=" << whole << " cleared=" << cleared << "\n";
      complete.set_value(ordered && scheduled && canceled && whole && cleared);
    });
    const bool caller_progress = phase.load() == 1;
    release.set_value();
    if (!second || !caller_progress || result.wait_for(std::chrono::seconds(90)) != std::future_status::ready || !result.get()) return 22;
  } else if (command == L"schedule") {
    std::cerr << "WINDOWS_REMINDER_NATIVE_STAGE fresh-status\n";
    const auto status_before = queue.Read();
    if (!status_before.available) { std::cerr << "OS status unavailable before explicit registration\n"; return 17; }
    std::cerr << "WINDOWS_REMINDER_NATIVE_STAGE explicit-registration\n";
    const auto registered = queue.RegisterIfMissing();
    if (!(registered.available && registered.enabled)) {
      const auto failure = LastFailure();
      std::cerr << "OS explicit native registration not admitted stage=" << failure.stage
                << " code=0x" << std::hex << static_cast<uint32_t>(failure.code) << "\n"; return 18;
    }
    const auto now = NowMs();
    if (!queue.Replace({Row("morning", now + 900000), Row("bedtime", now + 900000)}, "fr")) {
      const auto failure = LastFailure();
      std::cerr << "OS rejected native scheduling (not admitted) stage=" << failure.stage
                << " code=0x" << std::hex << static_cast<uint32_t>(failure.code) << "\n"; return 2;
    }
    const auto status = queue.Read();
    if (!(status.available && status.enabled && status.scheduled == 2)) return 3;
  } else if (command == L"verify") {
    if (queue.Read().scheduled != 2) return 4;
    // Replacement guard must not affect intact old queue on invalid input.
    const auto now = NowMs();
    if (queue.Replace({Row("invalid", now + 900000)}, "en") || queue.Read().scheduled != 2) return 5;
    if (!queue.Cancel(true) || queue.Read().scheduled != 1) return 6;
    if (!queue.Cancel() || !queue.Read().available || queue.Read().scheduled != 0) return 7;
  } else if (command == L"schedule-delivery") {
    const auto epoch = NowMs()+20000;
    if (!queue.Replace({Row("reality", epoch)}, "pt-BR") || queue.Read().scheduled != 1) return 8;
  } else if (command == L"verify-delivery") {
    try {
      winrt::init_apartment(winrt::apartment_type::single_threaded);
      bool delivered = false;
      const auto history = winrt::Windows::UI::Notifications::ToastNotificationManager::History();
      for (const auto& toast : history.GetHistory(winrt::hstring(kAumid))) {
        if (winrt::to_string(toast.Group()) == Group("reality") &&
            Owns(winrt::to_string(toast.Group()), winrt::to_string(toast.Tag()), false)) delivered = true;
      }
      winrt::uninit_apartment();
      if (!delivered) { std::cerr << "No actual delivered Windows history witness\n"; return 9; }
      if (!queue.Cancel() || queue.Read().scheduled != 0) return 10;
    } catch (...) { return 11; }
  } else if (command == L"activate") {
    if (FAILED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) return 12;
    GUID id{};
    if (FAILED(CLSIDFromString(kActivator.data(), &id))) { CoUninitialize(); return 13; }
    Microsoft::WRL::ComPtr<INotificationActivationCallback> callback;
    auto hr = CoCreateInstance(id, nullptr, CLSCTX_LOCAL_SERVER, IID_PPV_ARGS(&callback));
    std::cerr << "WINDOWS_REMINDER_NATIVE_ACTIVATION create=0x" << std::hex << static_cast<uint32_t>(hr) << "\n";
    if (SUCCEEDED(hr)) {
      // Direct activation ABI check of the actual installed server; NOT a
      // claim that a human tapped Action Center or that Dart opened the route.
      hr = callback->Activate(kAumid.data(), L"ocf.practice.open.morning", nullptr, 0);
      std::cerr << "WINDOWS_REMINDER_NATIVE_ACTIVATION callback=0x" << std::hex << static_cast<uint32_t>(hr) << "\n";
      if (SUCCEEDED(hr) && SUCCEEDED(callback->Activate(kAumid.data(), L"ocf.practice.open.morning/x", nullptr, 0))) hr = E_FAIL;
    }
    callback.Reset();
    CoUninitialize();
    if (FAILED(hr)) return 14;
  } else if (command == L"cleanup") {
    if (!queue.Cancel()) return 15;
  } else return 16;
  std::wcout << L"WINDOWS_REMINDER_NATIVE_PASS " << command << L"\n";
  return 0;
}
