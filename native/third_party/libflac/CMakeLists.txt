# SPDX-License-Identifier: Apache-2.0
# Build the BSD codec only. No applications, examples, Ogg or network fetches.
project(OCF_FLAC VERSION 1.5.0 LANGUAGES C)
include(CheckFunctionExists)
include(CheckIncludeFile)
include(TestBigEndian)
check_include_file(inttypes.h HAVE_INTTYPES_H)
check_include_file(stdint.h HAVE_STDINT_H)
check_include_file(stdlib.h HAVE_STDLIB_H)
check_include_file(byteswap.h HAVE_BYTESWAP_H)
check_function_exists(fseeko HAVE_FSEEKO)
test_big_endian(CPU_IS_BIG_ENDIAN)
set(ENABLE_64_BIT_WORDS ON)
configure_file(config.cmake.h.in config.h @ONLY)

set(codec src/libFLAC)
add_library(ocf_flac STATIC
  ${codec}/bitmath.c ${codec}/bitreader.c ${codec}/bitwriter.c ${codec}/cpu.c
  ${codec}/crc.c ${codec}/fixed.c ${codec}/float.c ${codec}/format.c
  ${codec}/lpc.c ${codec}/md5.c ${codec}/memory.c ${codec}/metadata_iterators.c
  ${codec}/metadata_object.c ${codec}/stream_decoder.c ${codec}/stream_encoder.c
  ${codec}/stream_encoder_framing.c ${codec}/window.c)
set_target_properties(ocf_flac PROPERTIES POSITION_INDEPENDENT_CODE ON
  C_VISIBILITY_PRESET hidden)
target_include_directories(ocf_flac PUBLIC include PRIVATE
  "${CMAKE_CURRENT_BINARY_DIR}" "${codec}/include")
target_compile_definitions(ocf_flac PUBLIC FLAC__NO_DLL PRIVATE
  HAVE_CONFIG_H FLAC__NO_ASM)
if(WIN32)
  target_sources(ocf_flac PRIVATE src/share/win_utf8_io/win_utf8_io.c)
endif()
if(MSVC)
  target_compile_definitions(ocf_flac PRIVATE _CRT_SECURE_NO_WARNINGS _USE_MATH_DEFINES)
else()
  target_link_libraries(ocf_flac PRIVATE m)
endif()
