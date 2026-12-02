// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "third_party/miniaudio.h"

#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <string>
#endif

namespace ocf {
#ifdef _WIN32
// Flutter FFI supplies UTF-8. Passing that to the Windows narrow CRT path
// historically uses the process code page, not UTF-8.
inline std::wstring widen_path(const char* path) {
  if (!path || !*path) return {};
  const int size = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path,
                                      -1, nullptr, 0);
  if (size <= 1) return {};
  std::wstring wide(static_cast<std::size_t>(size), L'\0');
  if (MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, path, -1,
                          wide.data(), size) != size) return {};
  return wide;
}
#endif

inline ma_result open_decoder(const char* path, const ma_decoder_config* config,
                              ma_decoder* decoder) {
#ifdef _WIN32
  const auto wide = widen_path(path);
  if (wide.empty()) return MA_INVALID_ARGS;
  return ma_decoder_init_file_w(wide.c_str(), config, decoder);
#else
  return ma_decoder_init_file(path, config, decoder);
#endif
}

inline ma_result open_encoder(const char* path, const ma_encoder_config* config,
                              ma_encoder* encoder) {
#ifdef _WIN32
  const auto wide = widen_path(path);
  if (wide.empty()) return MA_INVALID_ARGS;
  return ma_encoder_init_file_w(wide.c_str(), config, encoder);
#else
  return ma_encoder_init_file(path, config, encoder);
#endif
}
}  // namespace ocf
