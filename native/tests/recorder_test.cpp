// SPDX-License-Identifier: Apache-2.0
#include "../recorder.cpp"

#include <cassert>
#include <iostream>

int main(int argc, char** argv) {
  assert(argc == 2);
  {
    ocf_recorder rec;
    const auto cfg = ma_encoder_config_init(ma_encoding_format_wav, ma_format_s16, 2, 48000);
    assert(ma_encoder_init_file(argv[1], &cfg, &rec.encoder) == MA_SUCCESS);
    rec.opened_encoder = true;
    rec.device.pUserData = &rec;
    rec.worker = std::thread([&] { encode(rec); });
    float buffer[256]{};
    for (std::size_t i = 0; i < 128; ++i) {
      buffer[2*i] = .25f;
      buffer[2*i+1] = -.125f;
    }
    for (int i = 0; i < 30; ++i) capture(&rec.device, nullptr, buffer, 128);
    rec.finished.store(true, std::memory_order_release);
    rec.worker.join();
    assert(rec.captured == 3840);
    assert(rec.error.load() == MA_SUCCESS);
  }  // Closes and finalizes the WAV file.
  ma_decoder decode{};
  const auto cfg = ma_decoder_config_init(ma_format_f32, 2, 48000);
  assert(ma_decoder_init_file(argv[1], &cfg, &decode) == MA_SUCCESS);
  ma_uint64 frames = 0;
  assert(ma_decoder_get_length_in_pcm_frames(&decode, &frames) == MA_SUCCESS && frames == 3840);
  float check[16]{};
  assert(ma_decoder_read_pcm_frames(&decode, check, 8, &frames) == MA_SUCCESS && frames == 8);
  assert(std::abs(check[0] - .25f) < .0001f);
  assert(std::abs(check[1] + .125f) < .0001f);
  ma_decoder_uninit(&decode);
  std::cout << "Record callback and worker created durable, decodable stereo WAV\n";
}
