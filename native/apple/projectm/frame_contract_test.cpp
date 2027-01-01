// SPDX-License-Identifier: Apache-2.0
#include "frame_contract.hpp"
#include <cstdlib>
#define CHECK(expr) do { if (!(expr)) std::abort(); } while (false)
#include <limits>
using namespace ocf::apple::projectm;
int main() {
  Pcm p;
  std::array<float, 1024> stereo{};
  stereo[0] = -0.5f; stereo[1] = 0.25f;
  CHECK(p.copy(stereo.data(), sizeof(stereo)) && p.frames == 512);
  CHECK(p.samples[0] == -0.5f && p.samples[1] == 0.25f);
  stereo[0] = std::numeric_limits<float>::infinity();
  CHECK(!p.copy(stereo.data(), sizeof(stereo)) && p.frames == 0);
  stereo[0] = std::numeric_limits<float>::quiet_NaN();
  CHECK(!p.copy(stereo.data(), sizeof(stereo)));
  CHECK(!p.copy(nullptr, 8)); CHECK(!p.copy(stereo.data(), 4));
  CHECK(!p.copy(stereo.data(), sizeof(stereo) + 8));
  CHECK(p.copy(nullptr, 0) && p.frames == 0);
  CHECK(!validDimensions(0, 1) && !validDimensions(1081, 1));
  CHECK(validDimensions(1080, 1080));
  const uint8_t src[] = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16};
  const uint8_t expected[] = {11,10,9,255,15,14,13,255,0,0,0,0,3,2,1,255,7,6,5,255,0,0,0,0};
  uint8_t dst[24]{};
  CHECK(toBgra(src, sizeof(src), dst, sizeof(dst), 12, 2, 2));
  CHECK(std::memcmp(dst, expected, sizeof(dst)) == 0);
  CHECK(!toBgra(src, 15, dst, sizeof(dst), 12, 2, 2));
  CHECK(!toBgra(src, sizeof(src), dst, 23, 12, 2, 2));
  CHECK(!toBgra(src, sizeof(src), dst, sizeof(dst), 7, 2, 2));
  CHECK(!toBgra(src, sizeof(src), dst, sizeof(dst), SIZE_MAX, 2, 2));
}
