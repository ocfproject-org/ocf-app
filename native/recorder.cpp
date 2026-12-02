// SPDX-License-Identifier: Apache-2.0
#include "engine.h"
#include "pcm_queue.hpp"
#include "audio_file.hpp"
#include "third_party/miniaudio.h"

#include <chrono>
#include <cmath>
#include <memory>
#include <new>
#include <thread>

namespace {
constexpr ma_uint32 sample_rate = 48000;
constexpr ma_uint32 capture_limit = sample_rate * 60 * 60 * 2;
static_assert(std::atomic<ma_uint32>::is_always_lock_free);
}

struct ocf_recorder {
  ocf::PcmQueue<32768> queue;
  std::atomic<bool> finished{false};
  std::atomic<ma_result> error{MA_SUCCESS};
  ma_uint32 captured = 0;
  ma_device device{};
  ma_encoder encoder{};
  bool opened_device = false, opened_encoder = false;
  std::thread worker;

  ~ocf_recorder() {
    if (opened_device) ma_device_uninit(&device);
    finished.store(true, std::memory_order_release);
    if (worker.joinable()) worker.join();
    if (opened_encoder) ma_encoder_uninit(&encoder);
  }
};

namespace {
void capture(ma_device* dev, void*, const void* input, ma_uint32 frames) noexcept {
  auto& rec = *static_cast<ocf_recorder*>(dev->pUserData);
  if (!input || rec.error.load(std::memory_order_relaxed) != MA_SUCCESS) return;
  if (frames > capture_limit - rec.captured) {
    rec.error.store(MA_OUT_OF_RANGE, std::memory_order_relaxed);
    return;
  }
  const auto* src = static_cast<const float*>(input);
  std::array<ocf::Stereo, 256> buffer;
  for (ma_uint32 position = 0; position < frames;) {
    const auto n = std::min<ma_uint32>(frames - position, buffer.size());
    for (ma_uint32 i = 0; i < n; ++i) {
      const auto f = 2 * (position + i);
      buffer[i] = {src[f], src[f + 1]};
    }
    if (rec.queue.push(buffer.data(), n) != n) {
      rec.error.store(MA_OUT_OF_MEMORY, std::memory_order_relaxed);
      return;
    }
    position += n;
  }
  rec.captured += frames;
}
void encode(ocf_recorder& rec) noexcept {
  std::array<ocf::Stereo, 1024> buffer;
  std::array<ma_int16, 2048> pcm;
  auto i16 = [](float x) -> ma_int16 {
    if (!std::isfinite(x)) return 0;
    return static_cast<ma_int16>(std::lround(std::clamp(x, -1.0f, 1.0f) * 32767));
  };
  while (!rec.finished.load(std::memory_order_acquire) || rec.queue.readable() > 0) {
    const auto n = rec.queue.pop(buffer.data(), buffer.size());
    if (!n) {
      std::this_thread::sleep_for(std::chrono::milliseconds(3));
      continue;
    }
    for (ma_uint32 i = 0; i < n; ++i) {
      pcm[2 * i] = i16(buffer[i].left);
      pcm[2 * i + 1] = i16(buffer[i].right);
    }
    ma_uint64 actual = 0;
    const auto code = ma_encoder_write_pcm_frames(&rec.encoder, pcm.data(), n, &actual);
    if (code != MA_SUCCESS || actual != n) {
      rec.error.store(code != MA_SUCCESS ? code : MA_IO_ERROR, std::memory_order_relaxed);
      return;
    }
  }
}
}

int ocf_record_start(const char* path, ocf_recorder** out) {
  if (!path || !*path || !out) return MA_INVALID_ARGS;
  *out = nullptr;
  auto rec = std::unique_ptr<ocf_recorder>(new (std::nothrow) ocf_recorder);
  if (!rec) return MA_OUT_OF_MEMORY;
  const auto file_config = ma_encoder_config_init(ma_encoding_format_wav, ma_format_s16, 2, sample_rate);
  auto code = ocf::open_encoder(path, &file_config, &rec->encoder);
  if (code != MA_SUCCESS) return code;
  rec->opened_encoder = true;
  auto input_config = ma_device_config_init(ma_device_type_capture);
  input_config.capture.format = ma_format_f32;
  input_config.capture.channels = 2;
  input_config.sampleRate = sample_rate;
  input_config.dataCallback = capture;
  input_config.pUserData = rec.get();
  code = ma_device_init(nullptr, &input_config, &rec->device);
  if (code != MA_SUCCESS) return code;
  rec->opened_device = true;
  try {
    rec->worker = std::thread([ptr = rec.get()] { encode(*ptr); });
  } catch (...) {
    return MA_OUT_OF_MEMORY;
  }
  code = ma_device_start(&rec->device);
  if (code != MA_SUCCESS) return code;
  *out = rec.release();
  return MA_SUCCESS;
}

int ocf_record_finish(ocf_recorder* ptr) {
  if (!ptr) return MA_INVALID_ARGS;
  const auto rec = std::unique_ptr<ocf_recorder>(ptr);
  ma_device_uninit(&rec->device);
  rec->opened_device = false;
  rec->finished.store(true, std::memory_order_release);
  rec->worker.join();
  const auto result = rec->error.load(std::memory_order_relaxed);
  if (result != MA_SUCCESS) return result;
  return rec->captured > 0 ? MA_SUCCESS : MA_INVALID_FILE;
}
