// SPDX-License-Identifier: Apache-2.0
#include "../timeline_render.hpp"

#include <cassert>
#include <iostream>

using namespace std::chrono_literals;
using ocf::Stereo;
using Stream = ocf::TimelineStream;
using Preference = std::optional<std::uint64_t>;
constexpr auto rate = std::uint64_t{Stream::rate};

static bool equal(Stereo a, Stereo b) {
  return a.left == b.left && a.right == b.right;
}
static bool same(const std::vector<Stereo>& a, const std::vector<Stereo>& b) {
  return a.size() == b.size() && std::equal(a.begin(), a.end(), b.begin(), equal);
}
static bool differs(const std::vector<Stereo>& a, const std::vector<Stereo>& b,
                    std::size_t at, std::size_t end) {
  assert(at < end && end <= a.size() && end <= b.size());
  return !std::equal(a.begin() + at, a.begin() + end, b.begin() + at, equal);
}

static std::vector<Stereo> render(const ocf_timeline_block* blocks,
                                  Preference preference = std::nullopt) {
  std::vector<Stereo> result;
  const auto sink = [&](const Stereo* samples, std::uint64_t count,
                        std::uint64_t at, std::uint64_t total) {
    assert(at == result.size() && count <= total - at);
    result.insert(result.end(), samples, samples + count);
    return MA_SUCCESS;
  };
  const auto status = ocf::render_timeline_pcm(
      blocks, 2, nullptr, 0, 0, 0, nullptr, 1.f, sink,
      [] { return false; }, nullptr, 1, preference);
  assert(status == MA_SUCCESS);
  assert(result.size() == blocks[0].frames + blocks[1].frames);
  return result;
}

int main(int argc, char** argv) {
  assert(argc == 3);
  constexpr auto boundary = 20 * rate;
  ocf_timeline_block blocks[] {
    {argv[1], boundary, nullptr, 0, 0, .6f, 0, 0, 0},
    {argv[2], boundary, nullptr, 0, 0, .6f, 0, 0, 0},
  };
  const auto automatic = render(blocks);
  const auto classic_cap = render(blocks, Stream::blend_max);
  assert(same(automatic, classic_cap));
  const auto short_fade = render(blocks, rate/4);
  const auto long_fade = render(blocks, 4*rate);
  assert(differs(short_fade, automatic, boundary + rate/4, boundary + rate/2));
  assert(differs(long_fade, automatic, boundary + 2*rate, boundary + 3*rate));
  assert(!differs(long_fade, automatic, boundary + 4*rate + 1, boundary + 5*rate));
  assert(!differs(long_fade, automatic, 0, boundary));

  ma_result status;
  const auto stream = ocf::open_timeline_mix(
      blocks, 2, status, nullptr, 0, 0, nullptr, true, nullptr, 1, 4*rate);
  assert(stream && status == MA_SUCCESS && stream->length() == 2*boundary);
  const auto where = boundary + 2*rate;
  std::vector<Stereo> direct(where + 511);
  for (std::size_t at = 0; at < direct.size();) {
    auto got = stream->read_offline(direct.data()+at,
                       std::min<std::size_t>(512, direct.size()-at));
    assert(got && stream->error() == MA_SUCCESS);
    at += got;
  }
  // Reopen uses the already resolved join, not a shorter default fade.
  auto seek = Stream::reopen(stream->plan(), where, status);
  assert(seek && status == MA_SUCCESS);
  std::vector<Stereo> resumed(511);
  for (std::size_t at = 0, attempts = 0; at < resumed.size();) {
    const auto got = seek->read(resumed.data()+at, resumed.size()-at);
    at += got;
    assert(seek->error() == MA_SUCCESS && ++attempts < 1000);
    if (!got) std::this_thread::sleep_for(1ms);
  }
  assert(std::equal(resumed.begin(), resumed.end(), direct.begin()+where, equal));
  for (const auto invalid : {std::uint64_t{0}, rate/4-1, 10*rate+1}) {
    assert(!ocf::open_timeline_mix(
        blocks, 2, status, nullptr, 0, 0, nullptr, true, nullptr, 1, invalid));
    assert(status == MA_INVALID_ARGS);
    assert(ocf::render_timeline_pcm(
        blocks, 2, nullptr, 0, 0, 0, nullptr, 1.f,
        [](const Stereo*, auto, auto, auto) {
          assert(false && "invalid fade wrote output");
          return MA_ERROR;
        }, [] { return false; }, nullptr, 1, invalid) == MA_INVALID_ARGS);
  }
  // Short blocks clamp requested duration; no change to block timing.
  blocks[0].frames = blocks[1].frames = rate;
  assert(same(render(blocks, 10*rate), render(blocks, rate/4)));
  // Source ends exactly at the join: use earlier overlap without borrowing
  // samples after the allowed end or shifting the timeline boundary.
  blocks[0].frames = blocks[1].frames = boundary;
  blocks[0].bed_offset = 14*rate; // fixture bed has exactly 34 seconds
  const auto hard_auto = render(blocks);
  const auto hard_long = render(blocks, 4*rate);
  assert(differs(hard_long, hard_auto, boundary - 3*rate, boundary - 2*rate));
  assert(!differs(hard_long, hard_auto, 0, boundary - 4*rate));

  const ocf_timeline_voice voice{argv[2], 77, .5f};
  const ocf_timeline_block no_next_bed[]{
    {argv[1], 2*rate, nullptr, 0, 0, .6f, 0, 0, 0},
    {nullptr, Stream::sweep_frames + 77, &voice, 1, 0, 0, 0, 0, 0},
  };
  assert(same(render(no_next_bed), render(no_next_bed, 4*rate)));
  std::cout << "Timeline bed transition: short/long PCM, hard-end and short-block limits, legacy default and seek parity passed.\n";
}
