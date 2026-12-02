// SPDX-License-Identifier: Apache-2.0
#include "../timeline.hpp"

#include <cassert>
#include <iostream>

using namespace std::chrono_literals;
using ocf::Stereo;
using Stream = ocf::TimelineStream;

static std::vector<Stereo> read(Stream& stream) {
  std::array<Stereo, 733> buffer{};
  std::vector<Stereo> audio;
  unsigned waits = 0;
  while (!stream.drained()) {
    const auto count = stream.read(buffer.data(), buffer.size());
    assert(stream.error() == MA_SUCCESS);
    if (count) {
      audio.insert(audio.end(), buffer.begin(), buffer.begin() + count);
      waits = 0;
    } else {
      assert(++waits < 1000);
      std::this_thread::sleep_for(1ms);
    }
  }
  return audio;
}

static std::vector<Stereo> asset(const char* path) {
  ma_decoder d{};
  const auto config = ma_decoder_config_init(ma_format_f32, 2, Stream::rate);
  assert(ocf::open_decoder(path, &config, &d) == MA_SUCCESS);
  std::vector<Stereo> audio(Stream::sweep_frames);
  ma_uint64 count = 0;
  assert(ma_decoder_read_pcm_frames(&d, audio.data(), audio.size(), &count) == MA_SUCCESS);
  assert(count == audio.size());
  ma_decoder_uninit(&d);
  return audio;
}

static double power(const std::vector<Stereo>& clip, unsigned channel,
                    int begin, int end) {
  double sum = 0;
  for (auto i = begin * Stream::rate; i < end * Stream::rate; ++i) {
    const double s = channel ? clip[i].right : clip[i].left;
    sum += s * s;
  }
  return sum / ((end - begin) * Stream::rate);
}

int main(int argc, char** argv) {
  assert(argc == 5);
  constexpr auto r = Stream::rate;
  // Same asset on the first join, a different one on the second. Durations
  // deliberately misalign both joins with decode/read buffer boundaries.
  constexpr std::uint64_t j1 = 35ull*r + 109;
  constexpr std::uint64_t j2 = j1 + 37ull*r + 183;
  const ocf_timeline_block blocks[]{
    {argv[1], j1, nullptr, 0, 1, .64f, 0, 0, 0},
    {argv[1], j2 - j1, nullptr, 0, 1, .64f, 0, 0, 0},
    {argv[2], 5ull*r + 29, nullptr, 0, 1, .31f, 0, 0, 0},
  };
  const ocf_timeline_sweep overlays[]{
    {argv[3], j1 - 30*r},
    {argv[4], j2 - 30*r},
  };
  ma_result result{};
  auto off = Stream::open(blocks, 3, result);
  assert(off && result == MA_SUCCESS);
  auto on = Stream::open(blocks, 3, result, overlays, 2);
  assert(on && result == MA_SUCCESS);
  const auto base = read(*off), mixed = read(*on);
  const auto up = asset(argv[3]), down = asset(argv[4]);
  assert(base.size() == mixed.size() && base.size() == j2 + 5*r + 29);
  for (std::size_t i = 0; i < base.size(); i++) {
    Stereo fx{};
    if (i >= overlays[0].start_frame && i < j1 + 4*r)
      fx = up[i - overlays[0].start_frame];
    if (i >= overlays[1].start_frame && i < j2 + 4*r)
      fx = down[i - overlays[1].start_frame];
    assert(mixed[i].left == base[i].left + fx.left);
    assert(mixed[i].right == base[i].right + fx.right);
  }
  for (const auto& a : {up, down}) {
    assert(a.front().left == 0 && a.front().right == 0);
    assert(a.back().left == 0 && a.back().right == 0);
  }
  assert(power(up, 0, 4, 5) > 15*power(up, 1, 4, 5));
  assert(power(up, 1, 29, 30) > 15*power(up, 0, 29, 30));
  assert(power(down, 1, 4, 5) > 15*power(down, 0, 4, 5));
  assert(power(down, 0, 29, 30) > 15*power(down, 1, 29, 30));
  assert(power(up, 0, 0, 1) < .2*power(up, 0, 4, 5));
  assert(power(up, 1, 33, 34) < .2*power(up, 1, 29, 30));
  assert(!Stream::open(blocks, 3, result, overlays, 2, j2 + 2*r) && result != MA_SUCCESS);
  auto overlap = overlays[1];
  overlap.start_frame = overlays[0].start_frame + 1;
  const ocf_timeline_sweep colliding[]{overlays[0], overlap};
  assert(!Stream::open(blocks, 3, result, colliding, 2) && result != MA_SUCCESS);
  std::cout << "Sweep delta matches authored stereo exactly across every native frame: "
            << base.size() << "; preserved baseline, fades, both pan directions, same/different beds, overlap and short-cap rejection.\n";
}
