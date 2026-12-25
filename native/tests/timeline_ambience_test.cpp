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
  assert(argc == 3);
  constexpr auto r = Stream::rate;
  constexpr std::uint64_t boundary = 9*r + 173, total = 25*r + 107;
  const ocf_timeline_block blocks[] = {
      {nullptr, boundary, nullptr, 0, 0, 0.f},
      {nullptr, total-boundary, nullptr, 0, 0, 0.f},
  };
  for (int i = 1; i < argc; ++i) {
    const auto cfg = ma_decoder_config_init(ma_format_f32, 2, r);
    ma_decoder asset{};
    assert(ocf::open_decoder(argv[i], &cfg, &asset) == MA_SUCCESS);
    ma_uint64 length = 0, got = 0;
    assert(ma_decoder_get_length_in_pcm_frames(&asset, &length) == MA_SUCCESS);
    assert(length > boundary && length < total);
    std::vector<Stereo> original(length);
    assert(ma_decoder_read_pcm_frames(&asset, original.data(), length, &got) == MA_SUCCESS && got == length);
    ma_decoder_uninit(&asset);
    Stream::OptionalMix mix{std::nullopt, Stream::TransitionCue::none, argv[i]};
    ma_result result{};
    auto offline = ocf::open_timeline_mix(blocks, 2, result, nullptr, 0, 0, nullptr, true,
        nullptr, 0, std::nullopt, mix);
    assert(offline && result == MA_SUCCESS && offline->length() == total);
    auto expected = read(*offline, total, true);
    bool stereo = false;
    for (std::uint64_t j = 0; j < total; ++j) {
      const float edge = std::min({1.f, j/(r*.15f), (total-j)/(r*.15f)});
      const auto sample = original[j % length];
      // Existing bundled assets must stay within the reserve; the renderer
      // must not change the samples or insert silence at block or loop seams.
      assert(std::abs(sample.left) <= Stream::ambience_sample_cap);
      assert(std::abs(sample.right) <= Stream::ambience_sample_cap);
      assert(std::abs(expected[j].left - sample.left*Stream::ambience_gain*edge) < 1e-7f);
      assert(std::abs(expected[j].right - sample.right*Stream::ambience_gain*edge) < 1e-7f);
      stereo |= expected[j].left != expected[j].right;
    }
    assert(stereo);
    const auto plan = offline->plan();
    for (auto at : std::array<std::uint64_t, 5>{boundary-23, boundary+19,
        static_cast<std::uint64_t>(length-12), static_cast<std::uint64_t>(length+99), total-1000}) {
      auto seek = Stream::reopen(plan, at, result);
      assert(seek && result == MA_SUCCESS);
      const auto frames = read(*seek, std::min<std::uint64_t>(2048, total-at), false);
      for (std::size_t j = 0; j < frames.size(); ++j) {
        assert(frames[j].left == expected[at+j].left && frames[j].right == expected[at+j].right);
      }
    }
    auto live = ocf::open_timeline_mix(blocks, 2, result, nullptr, 0, 0, nullptr, false,
        nullptr, 0, std::nullopt, mix);
    assert(live && result == MA_SUCCESS);
    const auto realtime = read(*live, total, false);
    for (std::size_t j = 0; j < realtime.size(); ++j) {
      assert(realtime[j].left == expected[j].left && realtime[j].right == expected[j].right);
    }
    mix.noise = ocf::NoiseKind::pink;
    assert(!ocf::open_timeline_mix(blocks, 2, result, nullptr, 0, 0, nullptr, true,
        nullptr, 0, std::nullopt, mix) && result == MA_INVALID_ARGS);
    mix.noise.reset(); mix.ambience = "/ocf-test-missing-ambience-file";
    assert(!ocf::open_timeline_mix(blocks, 2, result, nullptr, 0, 0, nullptr, true,
        nullptr, 0, std::nullopt, mix) && result != MA_SUCCESS);
  }
  std::cout << "Existing rain and ocean: sample-exact loop, block continuity, seek and live/offline parity.\n";
}
