// SPDX-License-Identifier: Apache-2.0
#include "../timeline.hpp"

#include <cassert>
#include <iostream>

using namespace std::chrono_literals;
using Stream = ocf::TimelineStream;
using ocf::Stereo;

static std::vector<Stereo> read(Stream& source, std::size_t size) {
  std::vector<Stereo> out(size);
  std::size_t at = 0;
  while (at < size) {
    assert(source.error() == MA_SUCCESS);
    const auto got = source.read(out.data() + at, std::min<std::size_t>(527, size-at));
    at += got;
    if (!got) {
      assert(!source.drained() && source.error() == MA_SUCCESS);
      std::this_thread::sleep_for(1ms);
    }
  }
  return out;
}

static float peak(const std::vector<Stereo>& audio, std::size_t at,
                  std::size_t end) {
  float p = 0.f;
  for (; at < end; ++at) {
    p = std::max({p, std::abs(audio[at].left), std::abs(audio[at].right)});
  }
  return p;
}

int main(int argc, char** argv) {
  assert(argc == 5);
  constexpr std::uint64_t r = Stream::rate, t = 35*r + r/2;
  const ocf_timeline_voice voice{argv[3], r/10 + 7, .68f};
  constexpr std::uint64_t overlap = 3ull * r / 4;
  const ocf_timeline_block blocks[] {
      {argv[1], t, nullptr, 0, 1, .65f, 0, 0, 0},
      {argv[2], 5*r, &voice, 1, 1, .60f, r/10, 0, 0},
  };
  const ocf_timeline_sweep sweep{argv[4], t - Stream::sweep_before};
  ma_result code{};
  auto overlap_live = Stream::open(blocks, 2, code, &sweep, 1, 0, nullptr, true);
  assert(overlap_live && code == MA_SUCCESS);
  const auto mixed = read(*overlap_live, t + 5*r);
  assert(overlap_live->drained());
  auto seek = Stream::reopen(overlap_live->plan(), t + overlap/4, code);
  assert(seek && code == MA_SUCCESS);
  const auto from_seek = read(*seek, overlap);
  for (std::size_t i = 0; i < from_seek.size(); ++i) {
    assert(from_seek[i].left == mixed[t + overlap/4 + i].left);
    assert(from_seek[i].right == mixed[t + overlap/4 + i].right);
  }

  auto no_smooth = Stream::open(blocks, 2, code, &sweep, 1);
  auto ordinary = Stream::open(blocks, 2, code);
  assert(no_smooth && ordinary);
  const auto with_sweep = read(*no_smooth, t + 5*r);
  const auto without_sweep = read(*ordinary, t + 5*r);

  auto continued = blocks[0];
  continued.frames += 2*r;
  auto prev = Stream::open(&continued, 1, code);
  auto next = blocks[1];
  next.voices = nullptr;
  next.voice_count = 0;
  auto subsequent = Stream::open(&next, 1, code);
  const ocf_timeline_block just_voice{nullptr, next.frames, &voice, 1, 0, 0, 0, 0, 0};
  auto spoken = Stream::open(&just_voice, 1, code);
  assert(prev && subsequent && spoken);
  const auto left = read(*prev, t + overlap + 1);
  const auto right = read(*subsequent, 5*r);
  const auto words = read(*spoken, 5*r);
  for (std::uint64_t j = 0; j <= overlap; ++j) {
    const auto pos = t + j;
    const auto x = static_cast<float>(j) / overlap;
    const auto weight = x*x*(3.f - 2.f*x);
    // The standalone incoming track applies a 10 ms block-edge ramp.
    // Its original PCM is identical after this ramp, and the true mix
    // must start from exactly the old bed at frame zero.
    if (j != 0 && j < Stream::join) continue;
    const auto a = left[pos], b = right[j], v = words[j];
    assert(std::abs(mixed[pos].left - (a.left*(1-weight) + b.left*weight +
        v.left + with_sweep[pos].left - without_sweep[pos].left)) < 1e-6f);
    assert(std::abs(mixed[pos].right - (a.right*(1-weight) + b.right*weight +
        v.right + with_sweep[pos].right - without_sweep[pos].right)) < 1e-6f);
  }
  assert(peak(mixed, t-20, t+20) > .007f);
  for (auto pos = t + overlap + 1; pos < t + 5*r - 1; ++pos) {
    assert(std::abs(mixed[pos].left - with_sweep[pos].left) < 1e-6f);
    assert(std::abs(mixed[pos].right - with_sweep[pos].right) < 1e-6f);
  }

  // A non-looping outgoing bed ends exactly at the join. It cannot be
  // extended. The fallback must leave the first incoming sample untouched
  // by old audio and soften each side without changing block length.
  constexpr std::uint64_t hard = 35*r;
  const ocf_timeline_block hard_end[]{
      {argv[1], 34*r, nullptr, 0, 1, .65f, 0, 0, 0},
      {argv[1], r, nullptr, 0, 0, .65f, 0, 0, 0},
      {argv[2], 5*r, nullptr, 0, 1, .60f, r/10, 0, 0},
  };
  const ocf_timeline_sweep soft_sweep{argv[4], hard - Stream::sweep_before};
  auto hard_live = Stream::open(hard_end, 3, code, &soft_sweep, 1, 0, nullptr, true);
  auto hard_plain = Stream::open(hard_end, 3, code, &soft_sweep, 1);
  auto hard_bg = Stream::open(hard_end, 3, code);
  assert(hard_live && hard_plain && hard_bg);
  const auto soft = read(*hard_live, hard + 5*r);
  const auto unsoftened = read(*hard_plain, hard + 5*r);
  const auto bg = read(*hard_bg, hard + 5*r);
  assert(hard_live->drained());
  assert(std::abs(soft[hard].left - unsoftened[hard].left) < 1e-7f);
  assert(std::abs(soft[hard].right - unsoftened[hard].right) < 1e-7f);
  for (auto delta : {-7200, 7200}) {
    const auto at = hard + delta;
    assert(std::abs(soft[at].left - (unsoftened[at].left - bg[at].left))
        <= std::abs(bg[at].left));
  }
  // A source ending or wrapping exactly at a boundary used to dip in
  // both ears. Compare the real production path to the old taper, and
  // require the new bed already audible before the exact join.
  for (std::uint32_t loop : {0u, 1u}) {
    const ocf_timeline_block exact[]{
        {argv[1], r, nullptr, 0, loop, .65f, 0, 0, 0},
        {argv[2], 2*r, nullptr, 0, 1, .6f, 0, 0, 0},
    };
    auto live = Stream::open(exact, 2, code, nullptr, 0, 0, nullptr, true, false, true);
    auto old = Stream::open(exact, 2, code);
    assert(live && old);
    const auto hot = read(*live, 3*r), quiet = read(*old, 3*r);
    assert(hot.size() == quiet.size());
    for (bool right : {false, true}) {
      const auto rms = [right](const std::vector<Stereo>& a, std::size_t lo, std::size_t hi) {
        double sum = 0;
        for (auto i = lo; i < hi; ++i) {
          const auto v = right ? a[i].right : a[i].left;
          sum += v*v;
        }
        return std::sqrt(sum/(hi-lo));
      };
      const auto before = rms(hot, r/8, r/4);
      assert(before / rms(quiet, r/8, r/4) > 2.7);
      assert(rms(hot, r-480, r) > .4*before);
      assert(rms(hot, r, r+480) > .4*before);
    }
    for (auto point : {r-4800ull, r+311ull}) {
      auto jump = Stream::reopen(live->plan(), point, code);
      assert(jump);
      const auto samples = read(*jump, 1400);
      for (std::size_t j = 0; j < samples.size(); ++j) {
        assert(samples[j].left == hot[point+j].left);
        assert(samples[j].right == hot[point+j].right);
      }
    }
  }
  std::cout << "Production joins: no digital dip at hard end or loop wrap on either channel, seek PCM matches, and playback is over 2.7x louder with headroom.\n";
  std::cout << "Bed join: exact stereo blend weights, same block and spoken cue positions, seek into blend matches, and no source extension when looping is off.\n";
}
