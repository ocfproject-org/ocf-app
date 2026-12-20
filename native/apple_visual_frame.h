// SPDX-License-Identifier: Apache-2.0
#ifndef OCF_APPLE_VISUAL_FRAME_H_
#define OCF_APPLE_VISUAL_FRAME_H_

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

int ocf_apple_copy_visual_frame(const uint8_t* src, size_t src_size,
                                uint32_t width, uint32_t height, uint8_t* dst,
                                size_t dst_stride, size_t dst_size);

#ifdef __cplusplus
}
#endif
#endif
