// SPDX-License-Identifier: Apache-2.0
#include "../timeline_render.hpp"

#include <cassert>
#include <iostream>

using Stream = ocf::TimelineStream;
using ocf::Stereo;
using namespace std::chrono_literals;

static std::vector<Stereo> read(Stream& stream, std::uint64_t count, bool offline) {
  std::vector<Stereo> frames(count);
  std::size_t at = 0;
  int retries = 0;
  while (at < count) {
    const auto size = static_cast<std::uint32_t>(std::min<std::uint64_t>(512, count-at));
    const auto got = offline ? stream.read_offline(frames.data()+at, size)
                             : stream.read(frames.data()+at, size);
    assert(stream.error() == MA_SUCCESS);
    at += got;
    if (!got) {
      assert(!stream.drained() && ++retries < 3000);
      std::this_thread::sleep_for(1ms);
    } else retries = 0;
  }
  return frames;
}

int main(int argc, char** argv) {
  assert(argc == 3 || argc == 6);
  constexpr auto r = Stream::rate;
  constexpr std::uint64_t boundary = 9*r + 173, total = 25*r + 107;
  const ocf_timeline_block blocks[] = {
      {nullptr, boundary, nullptr, 0, 0, 0.f},
      {nullptr, total-boundary, nullptr, 0, 0, 0.f},
  };
  for (int i = 1; i < argc; ++i) {
    std::cerr << "Testing loop " << argv[i] << "\n";
    const auto cfg = ma_decoder_config_init(ma_format_f32, 2, r);
    ma_decoder asset{};
    assert(ocf::open_decoder(argv[i], &cfg, &asset) == MA_SUCCESS);
    ma_uint64 length = 0, got = 0;
    assert(ma_decoder_get_length_in_pcm_frames(&asset, &length) == MA_SUCCESS);
    assert(length > boundary);
    const auto test_total = std::max<std::uint64_t>(total, length + r + 107);
    const ocf_timeline_block asset_blocks[] = {
      {nullptr, boundary, nullptr, 0, 0, 0.f},
      {nullptr, test_total-boundary, nullptr, 0, 0, 0.f},
    };
    std::vector<Stereo> original(length);
    assert(ma_decoder_read_pcm_frames(&asset, original.data(), length, &got) == MA_SUCCESS && got == length);
    ma_decoder_uninit(&asset);
    Stream::OptionalMix mix{std::nullopt, Stream::TransitionCue::none, argv[i]};
    ma_result result{};
    auto offline = ocf::open_timeline_mix(asset_blocks, 2, result, nullptr, 0, 0, nullptr, true,
        nullptr, 0, std::nullopt, mix);
    assert(offline && result == MA_SUCCESS && offline->length() == test_total);
    auto expected = read(*offline, test_total, true);
    bool stereo = false;
    for (std::uint64_t j = 0; j < test_total; ++j) {
      const float edge = std::min({1.f, j/(r*.15f), (test_total-j)/(r*.15f)});
      const auto sample = original[j % length];
      // Existing bundled assets must stay within the reserve; the renderer
      // must not change the samples or insert silence at block or loop seams.
      assert(std::abs(sample.left) <= Stream::ambience_sample_cap);
      assert(std::abs(sample.right) <= Stream::ambience_sample_cap);
      assert(std::abs(expected[j].left - sample.left*Stream::ambience_gain*edge) < 1e-7f);
      assert(std::abs(expected[j].right - sample.right*Stream::ambience_gain*edge) < 1e-7f);
      stereo |= expected[j].left != expected[j].right;
    }
    assert(stereo == (i != 5));
    const auto plan = offline->plan();
    for (auto at : std::array<std::uint64_t, 5>{boundary-23, boundary+19,
        static_cast<std::uint64_t>(length-12), static_cast<std::uint64_t>(length+99), test_total-1000}) {
      auto seek = Stream::reopen(plan, at, result);
      assert(seek && result == MA_SUCCESS);
      const auto frames = read(*seek, std::min<std::uint64_t>(2048, test_total-at), false);
      for (std::size_t j = 0; j < frames.size(); ++j) {
        assert(frames[j].left == expected[at+j].left && frames[j].right == expected[at+j].right);
      }
    }
    auto live = ocf::open_timeline_mix(asset_blocks, 2, result, nullptr, 0, 0, nullptr, false,
        nullptr, 0, std::nullopt, mix);
    assert(live && result == MA_SUCCESS);
    const auto realtime = read(*live, test_total, false);
    for (std::size_t j = 0; j < realtime.size(); ++j) {
      assert(realtime[j].left == expected[j].left && realtime[j].right == expected[j].right);
    }
    mix.noise = ocf::NoiseKind::pink;
    assert(!ocf::open_timeline_mix(asset_blocks, 2, result, nullptr, 0, 0, nullptr, true,
        nullptr, 0, std::nullopt, mix) && result == MA_INVALID_ARGS);
    mix.noise.reset(); mix.ambience = "/ocf-test-missing-ambience-file";
    assert(!ocf::open_timeline_mix(asset_blocks, 2, result, nullptr, 0, 0, nullptr, true,
        nullptr, 0, std::nullopt, mix) && result != MA_SUCCESS);
  }
  // Code 4 is the new procedural sweep, never a bundled ambience file.
  // Both timeline paths share the same absolute phase even through block
  // boundaries and seek. Full PCM parity also covers the FLAC input path.
  const auto sweeping = ocf::decode_timeline_mix(4);
  assert(sweeping && sweeping->noise == ocf::NoiseKind::sweeping_pink && sweeping->ambience.empty());
  assert(!ocf::decode_timeline_mix(5));
  ma_result code{};
  auto offline = ocf::open_timeline_mix(blocks, 2, code, nullptr, 0, 0, nullptr,
      true, nullptr, 0, std::nullopt, *sweeping);
  assert(offline && code == MA_SUCCESS && offline->length() == total);
  const auto expected = read(*offline, total, true);
  auto live = ocf::open_timeline_mix(blocks, 2, code, nullptr, 0, 0, nullptr,
      false, nullptr, 0, std::nullopt, *sweeping);
  assert(live && code == MA_SUCCESS);
  const auto actual = read(*live, total, false);
  ocf::Noise nl(0xd8372309), nr(0x74a2bf19);
  std::array<double, 2> left_power{}, right_power{};
  for (std::uint64_t j = 0; j < total; ++j) {
    const auto edge = std::min({1.f, j/(r*.15f), (total-j)/(r*.15f)});
    const auto phase = 6.2831853071795864769 * (j % (20*r)) / (20*r);
    const auto p = .84 * std::sin(phase);
    const auto left = nl.sample(ocf::NoiseKind::pink) * std::sqrt((1-p)/2) * .055f * edge;
    const auto right = nr.sample(ocf::NoiseKind::pink) * std::sqrt((1+p)/2) * .055f * edge;
    assert(std::abs(expected[j].left-left) < 1e-7f);
    assert(std::abs(expected[j].right-right) < 1e-7f);
    assert(actual[j].left == expected[j].left && actual[j].right == expected[j].right);
    const auto slot = j >= 4*r && j < 6*r ? 0 : j >= 14*r && j < 16*r ? 1 : -1;
    if (slot != -1) {
      left_power[slot] += left * left;
      right_power[slot] += right * right;
    }
  }
  assert(right_power[0] > 4 * left_power[0] && left_power[1] > 4 * right_power[1]);
  auto seek = Stream::reopen(offline->plan(), 15*r, code);
  assert(seek && code == MA_SUCCESS);
  const auto after_seek = read(*seek, 2048, false);
  for (std::uint64_t j = 0; j < after_seek.size(); ++j) {
    assert(std::abs(after_seek[j].left - expected[15*r+j].left) < 1e-6f);
    assert(std::abs(after_seek[j].right - expected[15*r+j].right) < 1e-6f);
  }
  const auto result = ocf::render_timeline_pcm(blocks, 2, nullptr, 0, 0, 0, nullptr,
      1.f, [&](const Stereo* frames, std::uint32_t count, std::uint64_t at, std::uint64_t length) {
        assert(length == total);
        for (std::uint32_t i = 0; i < count; ++i)
          assert(frames[i].left == actual[at+i].left && frames[i].right == actual[at+i].right);
        return MA_SUCCESS;
      }, [] { return false; }, nullptr, 0, std::nullopt, *sweeping);
  assert(result == MA_SUCCESS);
  std::cout << "Sweeping pink: actual pink samples, slow pan, continuity, seek, live/FLAC PCM parity.\n";
  std::cout << "Existing rain and ocean: sample-exact loop, block continuity, seek and live/offline parity.\n";
}
