// SPDX-License-Identifier: Apache-2.0
#ifdef NDEBUG
#undef NDEBUG
#endif
#include "../stream.hpp"
#include "../timeline_render.hpp"
#include <cassert>
#include <string>
#include <vector>

// Consume faster than the device clock to exercise the actual 20-minute
// boundary without waiting for wall time or storing a full session.
static void check_hold(bool repeat) {
  constexpr std::size_t end = 1200ull * 48000;
  ma_result result{};
  auto stream = ocf::PcmStream::open_farfield("focus-10", repeat, 48000, result);
  assert(stream && result == MA_SUCCESS);
  std::size_t frames = 0;
  ocf::Stereo buf[4096];
  bool audible_after_hold = false;
  while (!stream->drained() && frames < end + 48000) {
    const auto n = stream->read(buf, 4096);
    if (!n) std::this_thread::sleep_for(std::chrono::microseconds(250));
    for (std::size_t i = 0; i < n; ++i) {
      assert(std::abs(buf[i].left) <= .50001f && std::abs(buf[i].right) <= .50001f);
      if (frames + i >= end) audible_after_hold |= std::abs(buf[i].left) > 1e-6f;
    }
    frames += n;
  }
  assert(stream->failure() == MA_SUCCESS);
  if (repeat) {
    assert(audible_after_hold && !stream->drained());
  } else {
    assert(frames == end && stream->drained());
  }
}

// Live and export must agree through two generated beds, a scheduled voice,
// an overlapping join and a non-integral number of PCM batches.
static void check_timeline() {
  using ocf::TimelineStream;
  ma_result result{};
  constexpr auto source = "ocf-farfield:focus-10";
  const ocf_timeline_voice voice{"ocf-farfield:focus-12?frames=12000", 4800, .25f};
  const ocf_timeline_block blocks[] = {
      {source, 96007, &voice, 1, 0, .65f},
      {"ocf-farfield:focus-15", 48013, nullptr, 0, 1, .7f}};
  auto live = ocf::open_timeline_mix(blocks, 2, result, nullptr, 0, 0, nullptr);
  assert(live && result == MA_SUCCESS);
  const auto total = blocks[0].frames + blocks[1].frames;
  assert(live->length() == total);
  auto sought = TimelineStream::reopen(live->plan(), 5120, result);
  assert(sought && result == MA_SUCCESS);
  std::array<ocf::Stereo, TimelineStream::batch> pcm{};
  std::uint64_t at = 0;
  bool audible[2] = {};
  auto compare = [&](const ocf::Stereo* exported, std::uint32_t count,
                     std::uint64_t first, std::uint64_t length) {
    assert(first == at && length == total);
    std::uint32_t got = 0;
    for (unsigned spin = 0; got < count && spin < 3000; ++spin) {
      const auto n = live->read(pcm.data() + got, count - got);
      if (!n) std::this_thread::sleep_for(std::chrono::milliseconds(1));
      got += n;
    }
    assert(got == count && live->error() == MA_SUCCESS);
    for (std::uint32_t i = 0; i < count; ++i) {
      assert(exported[i].left == pcm[i].left && exported[i].right == pcm[i].right);
      audible[first + i >= blocks[0].frames] |= std::abs(pcm[i].left) > 1e-6f;
    }
    if (first == 5120) {
      assert(sought->read(pcm.data(), count) == count);
      for (std::uint32_t i = 0; i < count; ++i) {
        assert(std::abs(exported[i].left - pcm[i].left) < 1e-6f);
        assert(std::abs(exported[i].right - pcm[i].right) < 1e-6f);
      }
    }
    at += count;
    return MA_SUCCESS;
  };
  assert(ocf::render_timeline_pcm(blocks, 2, nullptr, 0, 0, 0, nullptr, 1.f,
      compare, [] { return false; }) == MA_SUCCESS);
  assert(at == total && audible[0] && audible[1]);

  // A bare bed spans its whole block even when "repeat" is disabled.
  // Inspect PCM on both sides of the old 20-minute one-shot boundary.
  const ocf_timeline_block long_block{source, 7200ull * 48000, nullptr, 0, 0, .8f};
  auto session = ocf::open_timeline_mix(&long_block, 1, result, nullptr, 0, 0, nullptr);
  assert(session && result == MA_SUCCESS);
  auto crossing = TimelineStream::reopen(session->plan(), 1200ull * 48000 - 3072, result);
  assert(crossing && result == MA_SUCCESS);
  for (int read = 0; read < 12; ++read) {
    assert(crossing->read(pcm.data(), pcm.size()) == pcm.size());
    assert(std::any_of(pcm.begin(), pcm.end(), [](const auto& frame) {
      return std::abs(frame.left) > 1e-6f;
    }));
  }
}

// Splitting a personal recording into editable sections must not restart
// either the underlying generator or the session-wide ambient layer.
static void check_continuous_sections() {
  constexpr auto source = "ocf-farfield:focus-10";
  constexpr std::uint64_t a = 21007, b = 64891, c = 384013;
  const ocf_timeline_block whole{source, a + b + c, nullptr, 0, 1, .65f};
  ocf_timeline_block parts[] = {
      {source, a, nullptr, 0, 1, .65f},
      {source, b, nullptr, 0, 1, .65f},
      {source, c, nullptr, 0, 1, .65f}};
  auto render = [](const ocf_timeline_block* blocks, std::size_t n, bool ambience) {
    ocf::TimelineStream::OptionalMix mix;
    if (ambience) mix.ambience = "ocf-farfield:focus-12";
    ma_result result{};
    auto stream = ocf::open_timeline_mix(blocks, n, result, nullptr, 0, 0, nullptr,
        true, nullptr, 0, std::nullopt, mix);
    assert(stream && result == MA_SUCCESS);
    std::vector<ocf::Stereo> samples(stream->length());
    for (std::size_t i = 0; i < samples.size();) {
      const auto count = std::min<std::size_t>(512, samples.size() - i);
      const auto read = stream->read_offline(samples.data() + i, count);
      assert(read && stream->error() == MA_SUCCESS);
      i += read;
    }
    return samples;
  };
  const auto reference = render(&whole, 1, true);
  const auto split = render(parts, 3, true);
  assert(reference.size() == split.size());
  for (std::size_t i = 0; i < split.size(); ++i) {
    assert(std::abs(reference[i].left - split[i].left) < 1e-6f);
    assert(std::abs(reference[i].right - split[i].right) < 1e-6f);
  }

  // Even a silent section advances the oscillator. Gains follow the same
  // smooth, quarter-block-capped transition as independent sources.
  parts[1].bed_gain = 0;
  const auto dry = render(&whole, 1, false);
  const auto muted = render(parts, 3, false);
  auto ramp = [](std::uint64_t frame, std::uint64_t length) {
    const auto x = std::min(1.f, static_cast<float>(frame) / length);
    return x*x*(3.f - 2.f*x);
  };
  for (std::size_t i = 0; i < muted.size(); ++i) {
    const auto gain = i < a ? 1.f : i < a+b ? 1.f - ramp(i-a, a/4) : ramp(i-a-b, b/4);
    assert(std::abs(dry[i].left * gain - muted[i].left) < 1e-6f);
    assert(std::abs(dry[i].right * gain - muted[i].right) < 1e-6f);
  }
}

int main() {
  check_timeline();
  check_continuous_sections();
  constexpr auto id = "focus-10";
  ma_result status{};
  assert(!ocf::PcmStream::open_farfield(id, true, 44100, status));
  assert(status != MA_SUCCESS);
  for (auto key : ocf::farfield_ids) {
    const auto path = std::string("ocf-farfield:") + key;
    auto stream = ocf::PcmStream::open(path.c_str(), false, 48000, status, 0, 0, 4093);
    assert(stream && status == MA_SUCCESS);
    std::array<ocf::Stereo, 4096> frames{};
    assert(stream->read(frames.data(), frames.size()) == 4093 && stream->drained());
    assert(std::any_of(frames.begin(), frames.end(), [](const auto& frame) {
      return std::abs(frame.left) > 1e-6f || std::abs(frame.right) > 1e-6f;
    }));
  }
  const auto plan = ocf::farfield_plan(id);
  for (bool repeat : {false, true}) {
    // The optional file crossfade must never wrap or trim a live source.
    auto stream = ocf::PcmStream::open("ocf-farfield:focus-10", repeat, 48000,
        status, repeat ? 12000 : 0);
    assert(stream && status == MA_SUCCESS);
    auto* reference = ff_open_bed(plan.data, plan.size, 0);
    assert(reference);
    std::array<ocf::Stereo, 317> output{};
    std::array<float, 2 * output.size()> raw{};
    std::size_t count = 0;
    bool audible = false;
    // Cross both the prebuffer and a full queue wrap using irregular reads.
    for (int spin = 0; spin < 3000 && count < 48000; ++spin) {
      const auto n = stream->read(output.data(), output.size());
      if (!n) {
        std::this_thread::sleep_for(std::chrono::milliseconds(1));
        continue;
      }
      assert(ff_read_f32(reference, raw.data(), n) == n);
      for (std::size_t i = 0; i < n; ++i) {
        const float l = raw[2*i], r = raw[2*i+1];
        const float div = std::max(1.f / plan.gain, 2 * std::max(std::abs(l), std::abs(r)));
        assert(std::abs(output[i].left - l/div) < 1e-6f);
        assert(std::abs(output[i].right - r/div) < 1e-6f);
        audible |= std::abs(output[i].left) > 1e-6f;
      }
      count += n;
    }
    assert(count >= 48000 && audible && !stream->drained());
    assert(stream->failure() == MA_SUCCESS);
    ff_close(reference);
    stream.reset();
    check_hold(repeat);
  }
}
