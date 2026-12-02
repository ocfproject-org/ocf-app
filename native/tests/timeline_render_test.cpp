// SPDX-License-Identifier: Apache-2.0
#include "../timeline_render.hpp"

#include <cassert>
#include <iostream>

using namespace std::chrono_literals;

int main(int argc, char** argv) {
  assert(argc == 4);
  // Exactly two authored blocks, an alternating stereo sweep at their join,
  // overlapping local speech, and a global timed ending.
  const ocf_timeline_voice voice[] = {{argv[2], 781, .66f}};
  const ocf_timeline_block blocks[] = {
      {argv[1], 31 * 48000 + 19, nullptr, 0, 1, .55f},
      {argv[2], 6 * 48000 + 31, voice, 1, 1, .8f}};
  const ocf_timeline_sweep sweeps[] = {
      {argv[3], blocks[0].frames - ocf::TimelineStream::sweep_before}};
  constexpr std::uint64_t stop = 36 * 48000 + 7;
  constexpr std::uint64_t fade = 24001;
  constexpr float master = .83f;

  ma_result status = MA_ERROR;
  auto playback = ocf::open_timeline_mix(blocks, 2, status, sweeps, 1, stop, nullptr);
  assert(playback && status == MA_SUCCESS && playback->length() == stop);
  assert(playback->read_offline(nullptr, 0) == 0);
  std::array<ocf::Stereo, 512> reference{}, unused{};
  std::uint64_t offset = 0;
  bool different = false;
  auto compare = [&](const ocf::Stereo* frames, std::uint32_t count,
                     std::uint64_t first, std::uint64_t total) {
    assert(first == offset && total == stop && count <= reference.size());
    std::uint32_t got = 0;
    unsigned retries = 0;
    while (got < count) {
      const auto n = playback->read(reference.data() + got, count - got);
      got += n;
      assert(playback->error() == MA_SUCCESS);
      if (!n) {
        assert(++retries < 1000 && !playback->drained());
        std::this_thread::sleep_for(1ms);
      }
    }
    for (std::uint32_t i = 0; i < count; ++i) {
      const auto left = total - first - i - 1;
      const auto g = left >= fade ? master : master * (float(left) / float(fade));
      assert(frames[i].left == reference[i].left * g);
      assert(frames[i].right == reference[i].right * g);
      different |= frames[i].left != frames[i].right;
    }
    offset += count;
    return MA_SUCCESS;
  };
  assert(ocf::render_timeline_pcm(blocks, 2, sweeps, 1, stop, fade,
                                 nullptr, master, compare, [] { return false; }) == MA_SUCCESS);
  assert(offset == stop && different);
  assert(playback->read_offline(unused.data(), unused.size()) == 0);

  std::uint64_t partial = 0;
  const auto accept = [&](const ocf::Stereo*, std::uint32_t size,
                          std::uint64_t first, std::uint64_t) {
    assert(first == partial);
    partial += size;
    return MA_SUCCESS;
  };
  assert(ocf::render_timeline_pcm(blocks, 2, nullptr, 0, stop, 0, nullptr,
                                 master, accept, [] { return true; }) == MA_CANCELLED);
  assert(partial == 0);
  assert(ocf::render_timeline_pcm(blocks, 2, nullptr, 0, stop, 0, nullptr,
                                 master, accept, [&] { return partial >= 1024; }) == MA_CANCELLED);
  assert(partial == 1024);
  const auto disk_failure = [](const ocf::Stereo*, std::uint32_t,
                              std::uint64_t, std::uint64_t) { return MA_IO_ERROR; };
  assert(ocf::render_timeline_pcm(blocks, 2, nullptr, 0, stop, 0, nullptr,
                                 master, disk_failure, [] { return false; }) == MA_IO_ERROR);
  assert(ocf::render_timeline_pcm(blocks, 2, nullptr, 0, stop, stop + 1, nullptr,
                                 master, accept, [] { return false; }) == MA_INVALID_ARGS);
  std::cout << "Offline render matches production PCM through stereo join, voice and timer on "
            << offset << " frames; bounded cancellation and output failure passed.\n";
}
