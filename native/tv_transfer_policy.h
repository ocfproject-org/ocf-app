// SPDX-License-Identifier: Apache-2.0
#pragma once
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
// Pure policy for one explicitly started, local single-file TV transfer.
// The caller supplies bounded request bytes without the terminal CRLFCRLF.
// Returns 1 (GET), 2 (POST), or 0 (reject); never returns paths or credentials.
int ocf_tv_transfer_review(const uint8_t* header,size_t size,const char* token,uint64_t* length);
int ocf_tv_transfer_claim(uint64_t now,uint64_t deadline,int claimed,int closed);
int ocf_tv_transfer_length(uint64_t length,uint64_t limit);
int ocf_tv_transfer_chunk(uint64_t received,uint64_t chunk,uint64_t total,int end_of_stream,uint64_t* next);
#ifdef __cplusplus
}
#endif
