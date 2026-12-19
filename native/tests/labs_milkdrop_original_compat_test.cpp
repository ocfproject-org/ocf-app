// SPDX-License-Identifier: Apache-2.0
#include "../labs_milkdrop_original_compat.h"

#include <cassert>
#include <string_view>

int main() {
  using ocf::labs::milkdrop_original::restoreEquationContinuations;
  constexpr std::string_view first =
      "[preset00]\r\nPSVERSION_COMP=3\r\ncomp_1=`shader_body\r\n"
      "per_frame_init_1=a0=0;\r\nper_frame_1=tmp=he\r\nper_frame_2=art; // note\r\n"
      "per_frame_3=foo=bar;\\\\comment\r\nper_pixel_1=warp=0;";
  const auto result = restoreEquationContinuations(first);
  assert(result && *result ==
      "[preset00]\r\nPSVERSION_COMP=3\r\ncomp_1=`shader_body\r\n"
      "per_frame_init_1=a0=0;\r\nper_frame_1=tmp=heart; foo=bar;\n"
      "per_pixel_1=warp=0;\n");
  assert(!restoreEquationContinuations("per_frame_1=x=0;\nper_frame_2=y=1;\n"));
  assert(!restoreEquationContinuations("per_frame_1=x=he\nper_frame_3=art;\n"));
  assert(!restoreEquationContinuations("per_frame_1=x=he\nper_frame_1=art;\n"));
  assert(!restoreEquationContinuations("per_frame_01=x=he\nper_frame_02=art;\n"));
  assert(!restoreEquationContinuations(std::string_view("a\0\n", 3)));
  assert(!restoreEquationContinuations(std::string(128 * 1024 + 1, 'a')));
  assert(!restoreEquationContinuations("comp_1=`return he\ncomp_2=`art;\n"));
}
