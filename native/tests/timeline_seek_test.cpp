// SPDX-License-Identifier: Apache-2.0
#include "../timeline.hpp"

#include <cassert>
#include <cstdlib>
#include <iostream>

using namespace std::chrono_literals;
using Stream = ocf::TimelineStream;
using ocf::Stereo;

static std::vector<Stereo> read(Stream& source, std::uint64_t size) {
  std::vector<Stereo> out(size);
  std::size_t offset = 0;
  int retries = 0;
  while (offset < size) {
    const auto got = source.read(out.data() + offset,
        static_cast<std::uint32_t>(std::min<std::uint64_t>(773, size - offset)));
    assert(source.error() == MA_SUCCESS);
    offset += got;
    if (!got) {
      assert(!source.drained() && ++retries < 3000);
      std::this_thread::sleep_for(1ms);
    } else retries = 0;
  }
  return out;
}

int main(int argc, char** argv) {
  assert(argc == 4);
  constexpr std::uint64_t r = Stream::rate;
  constexpr std::uint64_t boundary = 35*r + 109;
  constexpr std::uint64_t wake = 42*r + 3;
  constexpr std::uint64_t last_word = 45*r + 83;
  constexpr std::uint64_t cutoff = 77*r + 95;
  const ocf_timeline_voice voices[]{{argv[1], 13131, .8f}};
  const ocf_timeline_block blocks[]{
      {argv[1], boundary, nullptr, 0, 1, .62f, 37, 0, 0},
      {argv[2], 4*r + 31, voices, 1, 0, .5f, 0, 0, 0},
      {argv[1], 40*r + 67, nullptr, 0, 1, .54f, 123, 0, 0},
  };
  const ocf_timeline_sweep fx{argv[3], boundary - 30*r};
  const ocf_timeline_c1 c1{wake, last_word};

  ma_result status{};
  auto base = Stream::open(blocks, 3, status, &fx, 1, cutoff, &c1);
  assert(base && status == MA_SUCCESS && base->length() == cutoff);
  const auto expected = read(*base, cutoff);
  auto plan = base->plan();
  base.reset();  // immutable seek context is safe even if the old stream retires
  const std::vector<std::uint64_t> points{
      0, r + 234, fx.start_frame, fx.start_frame + 19*r + 211,
      boundary - 9, boundary, boundary + 21, boundary + 13130,
      boundary + 13131, boundary + 13131 + r/2, boundary + 13131 + r,
      wake - 17, wake + 3797, last_word + 26*r, last_word + 30*r,
      cutoff - 213, cutoff - 1, boundary - 1,
  };
  for (auto target : points) {
    auto reopened = Stream::reopen(plan, target, status);
    assert(reopened && status == MA_SUCCESS);
    const auto copy = read(*reopened, std::min<std::uint64_t>(7103, cutoff - target));
    for (std::size_t i = 0; i < copy.size(); ++i) {
      assert(copy[i].left == expected[i + target].left);
      assert(copy[i].right == expected[i + target].right);
    }
  }
  assert(!Stream::reopen(plan, cutoff, status) && status == MA_OUT_OF_RANGE);

  std::cout << "Seek checks: bit-exact PCM at 18 targets through beds, wraps, voice offsets, stereo sweep and C1.\n";
  // The ending envelope affects the bed only and stays anchored to the
  // exact stop frame. A voice placed inside the fade is not attenuated.
  constexpr auto final_frames = 10*r;
  const ocf_timeline_voice close{argv[1], 8*r, .65f};
  const ocf_timeline_block layers{argv[1], final_frames, &close, 1, 1, .7f, 0, 0, 0};
  const ocf_timeline_block bed{argv[1], final_frames, nullptr, 0, 1, .7f, 0, 0, 0};
  auto ordinary_bed = Stream::open(&bed, 1, status);
  auto old_mix = Stream::open(&layers, 1, status);
  auto softened = Stream::open(&layers, 1, status, nullptr, 0, 0, nullptr, true, true);
  assert(ordinary_bed && old_mix && softened);
  const auto bed_pcm = read(*ordinary_bed, final_frames);
  const auto old_pcm = read(*old_mix, final_frames);
  const auto new_pcm = read(*softened, final_frames);
  assert(softened->drained() && new_pcm.back().left == 0.f && new_pcm.back().right == 0.f);
  for (std::uint64_t i = 0; i < final_frames; ++i) {
    const auto x = std::min(1.f, static_cast<float>(final_frames - 1 - i) / Stream::natural_fade);
    const auto g = x*x*(3.f - 2.f*x);
    const auto remaining = final_frames - 1 - i;
    const auto edge = std::min(1.f, static_cast<float>(remaining) / Stream::join);
    const auto fade_ratio = edge > 0.f ? std::min(g, edge)/edge : 0.f;
    assert(std::abs(new_pcm[i].left - (old_pcm[i].left - bed_pcm[i].left * (1.f-fade_ratio))) < 1e-6f);
    assert(std::abs(new_pcm[i].right - (old_pcm[i].right - bed_pcm[i].right * (1.f-fade_ratio))) < 1e-6f);
  }
  auto in_fade = Stream::reopen(softened->plan(), 8*r + 173, status);
  assert(in_fade && status == MA_SUCCESS);
  const auto compare = read(*in_fade, 2100);
  for (std::size_t i = 0; i < compare.size(); ++i) {
    assert(compare[i].left == new_pcm[8*r + 173 + i].left);
    assert(compare[i].right == new_pcm[8*r + 173 + i].right);
  }
  std::cout << "Natural bed ending: four-second fade, narration unchanged, exact end and seek PCM.\n";
  if (!std::getenv("OCF_TEST_DEVICE_SEEK")) return 0;

  auto* engine = ocf_engine_new();
  assert(engine);
  assert(ocf_play_timeline_effects(engine, blocks, 3,
      static_cast<double>(cutoff)/r, 1, &fx, 1, &c1) == MA_SUCCESS);
  assert(ocf_timeline_duration(engine) == static_cast<double>(cutoff)/r);
  assert(ocf_track_duration(engine) < 0 && ocf_track_seek(engine, 1.0) != MA_SUCCESS);
  assert(ocf_pause(engine) == MA_SUCCESS && ocf_state(engine) == OCF_PAUSED);
  const auto wait_seek = [&] {
    for (int i = 0; i < 300 && ocf_track_seek_state(engine) == OCF_SEEK_PENDING; ++i)
      std::this_thread::sleep_for(5ms);
    assert(ocf_track_seek_state(engine) == OCF_SEEK_IDLE);
  };
  const auto before = ocf_timeline_elapsed(engine);
  assert(ocf_timeline_seek(engine, 80.0) == MA_OUT_OF_RANGE);
  assert(ocf_timeline_elapsed(engine) == before);
  assert(ocf_timeline_seek(engine, 36.125) == MA_SUCCESS);
  wait_seek();
  assert(ocf_state(engine) == OCF_PAUSED && ocf_timeline_elapsed(engine) == 36.125);
  assert(ocf_remaining(engine) == static_cast<double>(cutoff - 36*r - r/8)/r);
  std::this_thread::sleep_for(50ms);
  assert(ocf_timeline_elapsed(engine) == 36.125);
  assert(ocf_resume(engine) == MA_SUCCESS);
  assert(ocf_timeline_seek(engine, 8.5) == MA_SUCCESS);
  wait_seek();
  assert(ocf_state(engine) == OCF_PLAYING);
  assert(ocf_timeline_elapsed(engine) >= 8.5 && ocf_timeline_elapsed(engine) < 9.5);
  assert(ocf_timeline_seek(engine, 76.5) == MA_SUCCESS);
  wait_seek();
  for (int i = 0; i < 1000 && ocf_state(engine) == OCF_PLAYING; ++i)
    std::this_thread::sleep_for(5ms);
  if (ocf_state(engine) != OCF_EXPIRED)
    std::cerr << "Cutoff state=" << ocf_state(engine) << ", elapsed="
              << ocf_timeline_elapsed(engine) << ", remaining="
              << ocf_remaining(engine) << '\n';
  assert(ocf_state(engine) == OCF_EXPIRED);
  assert(ocf_stop(engine) == MA_SUCCESS && ocf_timeline_duration(engine) < 0);
  ocf_engine_free(engine);
  std::cout << "Device transport seeks in both pause and play, then honors the original cutoff.\n";
}
