// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <stddef.h>
#include <stdint.h>
#if defined(__GNUC__)
#define OCF_TV_TRANSFER_API __attribute__((visibility("default")))
#else
#define OCF_TV_TRANSFER_API
#endif
#ifdef __cplusplus
extern "C" {
#endif
// Pure policy for one explicitly started, local single-file TV transfer.
// The caller supplies bounded request bytes without the terminal CRLFCRLF.
// Returns 1 (GET), 2 (POST), or 0 (reject); never returns paths or credentials.
OCF_TV_TRANSFER_API int ocf_tv_transfer_review(const uint8_t* header,size_t size,const char* token,uint64_t* length);
OCF_TV_TRANSFER_API int ocf_tv_transfer_claim(uint64_t now,uint64_t deadline,int claimed,int closed);
OCF_TV_TRANSFER_API int ocf_tv_transfer_length(uint64_t length,uint64_t limit);
OCF_TV_TRANSFER_API int ocf_tv_transfer_chunk(uint64_t received,uint64_t chunk,uint64_t total,int end_of_stream,uint64_t* next);
#ifdef __cplusplus
}
#endif
