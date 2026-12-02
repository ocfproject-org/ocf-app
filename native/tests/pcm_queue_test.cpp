// SPDX-License-Identifier: Apache-2.0
#include "../pcm_queue.hpp"

#include <array>
#include <cassert>
#include <iostream>
#include <thread>

int main() {
  ocf::PcmQueue<256> q;
  std::array<ocf::Stereo, 300> samples{};
  assert(q.pop(samples.data(), samples.size()) == 0);
  assert(q.push(samples.data(), samples.size()) == 256);
  assert(q.push(samples.data(), 1) == 0);
  assert(q.pop(samples.data(), samples.size()) == 256);

  constexpr auto total = 500000u;
  std::thread writer([&] {
    std::array<ocf::Stereo, 61> block{};
    for (std::uint32_t written = 0; written < total;) {
      const auto n = std::min<std::uint32_t>(block.size(), total - written);
      for (std::uint32_t i = 0; i < n; ++i) {
        const auto mark = static_cast<float>(written + i);
        block[i] = {mark, -mark};
      }
      const auto accepted = q.push(block.data(), n);
      if (!accepted) std::this_thread::yield();
      written += accepted;
    }
  });
  std::array<ocf::Stereo, 47> input{};
  for (std::uint32_t read = 0; read < total;) {
    const auto got = q.pop(input.data(), input.size());
    for (std::uint32_t i = 0; i < got; ++i) {
      const auto mark = static_cast<float>(read + i);
      assert(input[i].left == mark && input[i].right == -mark);
    }
    if (!got) std::this_thread::yield();
    read += got;
  }
  writer.join();
  assert(q.readable() == 0 && q.write_space() == 256);
  std::cout << "Bounded PCM queue: ordered stereo under concurrent load passed\n";
}
