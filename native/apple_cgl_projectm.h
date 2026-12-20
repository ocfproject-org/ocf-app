// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

// Calls for one instance must be serialized by one graphics worker queue.
// GL current context is scoped per call; Swift GCD may switch worker threads.
void* ocf_macos_projectm_open(uint32_t width, uint32_t height, const char* preset);
int ocf_macos_projectm_select(void* renderer, const char* preset);
// For an already verified, exact catalog lookup in the caller's app-private pack.
int ocf_macos_projectm_original(void* renderer, const char* preset,
                               const char* texture_directory);
int ocf_macos_projectm_frame(void* renderer, const float* stereo, uint32_t frames,
                            uint8_t* rgba, size_t capacity);
void ocf_macos_projectm_close(void* renderer);
#ifdef __cplusplus
}
#endif
