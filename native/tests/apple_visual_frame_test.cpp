// SPDX-License-Identifier: Apache-2.0
#include "../apple_visual_frame.hpp"

#include <array>
#include <cassert>
#include <limits>
#include <vector>

int main() {
  using ocf::apple::copyVisualFrame;
  // GL's bottom row first, with deliberately different output alpha and stride.
  const std::array<std::uint8_t, 16> input =
      {1,2,3,4, 5,6,7,8, 9,10,11,12, 13,14,15,16};
  std::array<std::uint8_t, 24> out{};
  assert(copyVisualFrame(input.data(), input.size(), 2, 2, out.data(), 12, out.size()));
  const decltype(out) expected =
      {11,10,9,255, 15,14,13,255, 0,0,0,0,
       3,2,1,255, 7,6,5,255, 0,0,0,0};
  assert(out == expected);
  const auto bad = [&](std::size_t size, unsigned width, unsigned height,
                       std::size_t stride, std::size_t cap) {
    assert(!copyVisualFrame(input.data(), size, width, height, out.data(), stride, cap));
    assert(out == expected);
  };
  bad(15, 2, 2, 12, 24);
  bad(17, 2, 2, 12, 24);
  bad(16, 0, 2, 12, 24);
  bad(16, 2, 0, 12, 24);
  bad(16, 1081, 2, 12, 24);
  bad(16, 2, 1081, 12, 24);
  bad(16, 2, 2, 7, 24);
  bad(16, 2, 2, 12, 19);
  bad(16, 2, 2, std::numeric_limits<std::size_t>::max(), 24);
  assert(!copyVisualFrame(out.data(), 16, 2, 2, out.data(), 12, 24));
  constexpr unsigned side = 1080;
  const std::size_t transfer = side * side * 4u;
  std::vector<std::uint8_t> full(transfer, 61), dst(transfer, 0);
  assert(copyVisualFrame(full.data(), full.size(), side, side,
                         dst.data(), side * 4u, dst.size()));
  for (std::size_t i = 0; i < dst.size(); i += 4) {
    assert(dst[i] == 61 && dst[i + 1] == 61 && dst[i + 2] == 61 && dst[i + 3] == 255);
  }
}
