# SPDX-License-Identifier: Apache-2.0
# Selected Xiph BSD sources only; no network, applications, URL decoder,
# optional neural enhancements, tests, encoders-as-apps or downloads.
project(OCF_SELECTED_OGG LANGUAGES C)
set(BUILD_SHARED_LIBS OFF)
set(BUILD_TESTING OFF)
set(OPUS_BUILD_SHARED_LIBRARY OFF CACHE BOOL "" FORCE)
set(OPUS_BUILD_FRAMEWORK OFF CACHE BOOL "" FORCE)
set(OPUS_BUILD_TESTING OFF CACHE BOOL "" FORCE)
set(OPUS_BUILD_PROGRAMS OFF CACHE BOOL "" FORCE)
set(OPUS_INSTALL_PKG_CONFIG_MODULE OFF CACHE BOOL "" FORCE)
set(OPUS_INSTALL_CMAKE_CONFIG_MODULE OFF CACHE BOOL "" FORCE)
set(OPUS_DRED OFF CACHE BOOL "" FORCE)
set(OPUS_OSCE OFF CACHE BOOL "" FORCE)
set(OPUS_DEEP_PLC OFF CACHE BOOL "" FORCE)
set(OPUS_ENABLE_FLOAT_API ON CACHE BOOL "" FORCE)
set(OPUS_FIXED_POINT OFF CACHE BOOL "" FORCE)
set(OPUS_FAST_MATH OFF CACHE BOOL "" FORCE)
set(OPUS_HARDENING ON CACHE BOOL "" FORCE)
# One generic CPU implementation also permits universal Apple builds.
set(OPUS_DISABLE_INTRINSICS ON CACHE BOOL "" FORCE)
set(OPUS_PACKAGE_VERSION 1.6.1)
add_subdirectory(opus EXCLUDE_FROM_ALL)
set_target_properties(opus PROPERTIES POSITION_INDEPENDENT_CODE ON C_VISIBILITY_PRESET hidden)

# libogg's public config types, equivalent to its upstream CMake configuration.
set(INCLUDE_INTTYPES_H 1)
set(INCLUDE_STDINT_H 1)
set(INCLUDE_SYS_TYPES_H 1)
set(SIZE16 int16_t)
set(USIZE16 uint16_t)
set(SIZE32 int32_t)
set(USIZE32 uint32_t)
set(SIZE64 int64_t)
set(USIZE64 uint64_t)
configure_file(ogg/include/ogg/config_types.h.in include/ogg/config_types.h @ONLY)

# Vorbis codec + vorbisfile source list from the upstream release;
# only the local-file opusfile library (never opusurl/http.c).
add_library(ocf_selected_ogg STATIC
  ogg/src/bitwise.c ogg/src/framing.c
  vorbis/lib/mdct.c vorbis/lib/smallft.c vorbis/lib/block.c
  vorbis/lib/envelope.c vorbis/lib/window.c vorbis/lib/lsp.c
  vorbis/lib/lpc.c vorbis/lib/analysis.c vorbis/lib/synthesis.c
  vorbis/lib/psy.c vorbis/lib/info.c vorbis/lib/floor1.c
  vorbis/lib/floor0.c vorbis/lib/res0.c vorbis/lib/mapping0.c
  vorbis/lib/registry.c vorbis/lib/codebook.c "${CMAKE_CURRENT_BINARY_DIR}/qualified-sharedbook.c"
  vorbis/lib/lookup.c vorbis/lib/bitrate.c vorbis/lib/vorbisfile.c
  opusfile/src/info.c opusfile/src/internal.c security/opusfile.c opusfile/src/stream.c)
# Verify the exact upstream security-backported translation units before
# compiling. Their original and patch bytes remain immutable in the inventory.
file(SHA256 "${CMAKE_CURRENT_SOURCE_DIR}/security/opusfile.c" opusfile_security_sha)
file(SHA256 "${CMAKE_CURRENT_SOURCE_DIR}/security/sharedbook.c" vorbis_security_sha)
if(NOT opusfile_security_sha STREQUAL "8e0e4653af41b664b47820dd01465f5c4c5b7e5f3fa57bb4e62baa3388addee2" OR
   NOT vorbis_security_sha STREQUAL "8655ee1d54f12ad24d5147703726f9dcf481f4bea92ed672d499e4fa63d80daf")
  message(FATAL_ERROR "Selected Ogg security source digest differs")
endif()
# Local qualification-only, explicitly unsigned codeword shift.
# Keep original release and upstream security backport exact and separately
# audited; a valid Vorbis fixture exposed signed shift UB in the latter.
file(READ "${CMAKE_CURRENT_SOURCE_DIR}/security/sharedbook.c" vorbis_qualified)
string(REPLACE "ogg_uint32_t word=i<<(32-c->dec_firsttablen);"
  "ogg_uint32_t word=(ogg_uint32_t)i<<(32-c->dec_firsttablen);"
  vorbis_qualified "${vorbis_qualified}")
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/qualified-sharedbook.c" "${vorbis_qualified}")
file(SHA256 "${CMAKE_CURRENT_BINARY_DIR}/qualified-sharedbook.c" vorbis_qualified_sha)
if(NOT vorbis_qualified_sha STREQUAL "528a85788b79c4477b3204c8ea8fefcb833007cb857fffcd7d953a207d747708")
  message(FATAL_ERROR "Unexpected local Vorbis qualification source")
endif()
target_include_directories(ocf_selected_ogg PRIVATE opusfile/src vorbis/lib)
target_include_directories(ocf_selected_ogg PUBLIC ogg/include
  "${CMAKE_CURRENT_BINARY_DIR}/include" vorbis/include opusfile/include)
target_link_libraries(ocf_selected_ogg PUBLIC Opus::opus)
set_target_properties(ocf_selected_ogg PROPERTIES POSITION_INDEPENDENT_CODE ON C_VISIBILITY_PRESET hidden)
if(MSVC)
  target_compile_definitions(ocf_selected_ogg PRIVATE _CRT_SECURE_NO_WARNINGS
    _CRT_SECURE_NO_DEPRECATE _CRT_NONSTDC_NO_DEPRECATE)
else()
  target_link_libraries(ocf_selected_ogg PRIVATE m)
endif()
