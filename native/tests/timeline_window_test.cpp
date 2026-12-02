// SPDX-License-Identifier: Apache-2.0
#include "../timeline.hpp"

#include <cassert>
#include <cstring>
#include <iostream>

using namespace std::chrono_literals;

static std::vector<ocf::Stereo> render(const ocf_timeline_block* blocks,
                                       std::size_t count) {
  ma_result code{};
  auto player = ocf::TimelineStream::open(blocks, count, code);
  assert(player && code == MA_SUCCESS);
  std::array<ocf::Stereo, 197> buf{};
  std::vector<ocf::Stereo> frames;
  unsigned waits = 0;
  while (!player->drained()) {
    const auto got = player->read(buf.data(), buf.size());
    if (got) {
      frames.insert(frames.end(), buf.begin(), buf.begin() + got);
      waits = 0;
    } else {
      assert(++waits < 1000);
      std::this_thread::sleep_for(1ms);
    }
    assert(player->error() == MA_SUCCESS);
  }
  return frames;
}

static void equal(const std::vector<ocf::Stereo>& a,
                  const std::vector<ocf::Stereo>& b) {
  assert(a.size() == b.size());
  assert(std::memcmp(a.data(), b.data(), a.size() * sizeof(a.front())) == 0);
}

int main(int argc, char** argv) {
  assert(argc == 2);
  const std::string root = argv[1];
  const auto original = root + "/test.flac";
  const auto first = root + "/timeline-window-first.wav";
  const auto last = root + "/timeline-window-last.wav";
  // One clip covers two overlapping source ranges. The second clip is
  // disjoint and includes the real source end, where an end fade is due.
  assert(ocf_extract_timeline_window(original.c_str(), first.c_str(), 1150, 11000, 48000) == MA_SUCCESS);
  assert(ocf_extract_timeline_window(original.c_str(), last.c_str(), 42001, 48000, 48000) == MA_SUCCESS);
  const ocf_timeline_block full[] = {
    {original.c_str(), 4900, nullptr, 0, 1, .8f, 1150, 0, 0},
    {original.c_str(), 6601, nullptr, 0, 0, .4f, 4399, 0, 0},
    {original.c_str(), 7400, nullptr, 0, 0, 1.f, 42001, 0, 0},
    {original.c_str(), 4900, nullptr, 0, 1, .8f, 1150, 0, 0},
  };
  const ocf_timeline_block compact[] = {
    {first.c_str(), 4900, nullptr, 0, 1, .8f, 0, 1150, 48000},
    {first.c_str(), 6601, nullptr, 0, 0, .4f, 3249, 1150, 48000},
    {last.c_str(), 7400, nullptr, 0, 0, 1.f, 0, 42001, 48000},
    {first.c_str(), 4900, nullptr, 0, 1, .8f, 0, 1150, 48000},
  };
  const auto reference = render(full, 4);
  assert(reference.size() == 4900 + 6601 + 7400 + 4900);
  equal(reference, render(compact, 4));
  // The final 1401 frames of the third block are silence in both versions.
  for (std::size_t i = 4900 + 6601 + 5999; i < 4900 + 6601 + 7400; ++i) {
    assert(reference[i].left == 0 && reference[i].right == 0);
  }
  ma_result code{};
  auto invalid = compact[1];
  ++invalid.frames;
  assert(!ocf::TimelineStream::open(&invalid, 1, code) && code == MA_OUT_OF_RANGE);
  invalid = compact[2];
  invalid.bed_repeat = 1;
  assert(!ocf::TimelineStream::open(&invalid, 1, code) && code == MA_OUT_OF_RANGE);
  auto wrap = full[2];
  wrap.bed_repeat = 1;
  const auto wrapped = render(&wrap, 1);
  const auto quiet = render(&full[2], 1);
  assert(wrapped[5999 + 510].left != quiet[5999 + 510].left);
  std::cout << "Full FLAC versus two portable source windows: bit-identical stereo "
               "over 23801 frames, including overlap, repeat, nonzero offset, "
               "original fade, and tail silence; truncated windows reject edits.\n";
}
