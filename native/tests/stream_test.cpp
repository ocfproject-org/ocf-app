// SPDX-License-Identifier: Apache-2.0
#include "../stream.hpp"

#include <cassert>
#include <cmath>
#include <iostream>

int main(int argc, char** argv) {
  assert(argc == 5);
  constexpr double tau = 6.28318530717958647693;
  constexpr std::uint32_t rate = 48000;
  std::array<ocf::Stereo, 256> frames{};
  for (int f = 1; f <= 3; ++f) {
    ma_result result = MA_ERROR;
    auto stream = ocf::PcmStream::open(argv[f], false, rate, result);
    assert(stream && result == MA_SUCCESS);
    std::uint32_t count = 0;
    double stereo_delta = 0;
    for (int spin = 0; spin < 10000 && !stream->drained(); ++spin) {
      const auto n = stream->read(frames.data(), frames.size());
      for (std::uint32_t i = 0; i < n; ++i) {
        const auto v = frames[i];
        assert(std::isfinite(v.left) && std::isfinite(v.right));
        stereo_delta += std::abs(v.left - v.right);
        if (f < 3) {
          const auto t = (count + i) / static_cast<double>(rate);
          assert(std::abs(v.left - .1 * std::sin(tau * 503 * t + .3)) < .00004);
          assert(std::abs(v.right - .1 * std::sin(tau * 509 * t - .2)) < .00004);
        }
      }
      count += n;
      if (!n) std::this_thread::sleep_for(std::chrono::milliseconds(1));
    }
    assert(stream->drained() && stream->failure() == MA_SUCCESS);
    assert((f < 3 && count == rate) || (f == 3 && count >= rate && count < rate + 2500));
    assert(stereo_delta > 100);
  }

  ma_result result = MA_ERROR;
  auto looping = ocf::PcmStream::open(argv[1], true, rate, result);
  assert(looping && result == MA_SUCCESS);
  std::uint32_t at = 0;
  for (int spin = 0; spin < 20000 && at < 3 * rate + 512; ++spin) {
    const auto n = looping->read(frames.data(), frames.size());
    for (std::uint32_t i = 0; i < n; ++i) {
      const auto t = ((at + i) % rate) / static_cast<double>(rate);
      assert(std::abs(frames[i].left - .1 * std::sin(tau * 503 * t + .3)) < .00004);
      assert(std::abs(frames[i].right - .1 * std::sin(tau * 509 * t - .2)) < .00004);
    }
    at += n;
    if (!n) std::this_thread::sleep_for(std::chrono::milliseconds(1));
  }
  assert(at >= 3 * rate + 512);
  assert(looping->failure() == MA_SUCCESS);

  const std::uint32_t fade = 480;
  auto blended = ocf::PcmStream::open(argv[1], true, rate, result, fade);
  assert(blended && result == MA_SUCCESS);
  auto waveform = [&](std::uint32_t i, int ch) {
    return .1 * std::sin(tau * (ch == 0 ? 503 : 509) * i / rate +
                         (ch == 0 ? .3 : -.2));
  };
  at = 0;
  for (int spin = 0; spin < 20000 && at < rate + 1024; ++spin) {
    const auto n = blended->read(frames.data(), frames.size());
    for (std::uint32_t j = 0; j < n; ++j) {
      auto t = at + j;
      if (t >= rate) t = fade + (t - rate) % (rate - fade);
      for (int channel = 0; channel < 2; ++channel) {
        auto expected = waveform(t, channel);
        if (t >= rate - fade) {
          const auto x = t - (rate - fade);
          const auto weight = x / static_cast<double>(fade - 1);
          expected = expected * (1 - weight) + waveform(x, channel) * weight;
        }
        assert(std::abs((channel == 0 ? frames[j].left : frames[j].right) - expected) < .00004);
      }
    }
    at += n;
    if (!n) std::this_thread::sleep_for(std::chrono::milliseconds(1));
  }
  assert(at >= rate + 1024 && blended->failure() == MA_SUCCESS);

  // Compare a seeked decoder to sequential decode of the same file. MP3
  // comparison uses decoded audio, not the pre-encoding sine generator.
  for (int f = 1; f <= 3; ++f) {
    constexpr auto target = 24317u;
    auto sequential = ocf::PcmStream::open(argv[f], false, rate, result);
    auto seeked = ocf::PcmStream::open(argv[f], false, rate, result, 0, target);
    assert(sequential && seeked && result == MA_SUCCESS);
    unsigned skipped = 0;
    while (skipped < target) {
      const auto n = sequential->read(
          frames.data(), std::min<unsigned>(frames.size(), target - skipped));
      skipped += n;
      if (!n) {
        assert(!sequential->drained());
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
      }
    }
    std::array<ocf::Stereo, 256> expected{};
    unsigned ready = 0;
    while (ready < expected.size()) {
      const auto n = sequential->read(expected.data() + ready, expected.size() - ready);
      ready += n;
      if (!n) {
        assert(!sequential->drained());
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
      }
    }
    assert(seeked->read(frames.data(), frames.size()) == frames.size());
    for (unsigned i = 0; i < frames.size(); ++i) {
      assert(std::abs(frames[i].left - expected[i].left) < .00004);
      assert(std::abs(frames[i].right - expected[i].right) < .00004);
    }
  }

  auto bad = ocf::PcmStream::open(argv[4], false, rate, result);
  assert(!bad && result != MA_SUCCESS);
  std::cout << "Native stream WAV, FLAC, MP3, three exact WAV loops, crossfade, PCM seek comparison, and invalid-file rejection passed\n";
}
