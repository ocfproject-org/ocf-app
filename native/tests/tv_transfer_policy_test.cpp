// SPDX-License-Identifier: Apache-2.0
#include "../tv_transfer_policy.h"
#include <cassert>
#include <cstring>
#include <iostream>
#include <string>
int main(){
    const char* token="0123456789abcdef0123456789abcdef";uint64_t length=0,next=0;
    auto parse=[&](const std::string& header){return ocf_tv_transfer_review(reinterpret_cast<const uint8_t*>(header.data()),header.size(),token,&length);};
    std::string get=std::string("GET /")+token+" HTTP/1.1\r\nHost: 192.168.1.5";
    std::string post=std::string("POST /")+token+" HTTP/1.1\r\nContent-Type: application/octet-stream\r\nContent-Length: 120";
    assert(parse(get)==1&&length==0);assert(parse(post)==2&&length==120);
    assert(parse("GET /wrong-token HTTP/1.1")==0);assert(parse(std::string("GET /")+token+"/../private HTTP/1.1")==0);
    assert(parse(get+"\nInjected: value")==0);
    assert(parse(post+"\r\nTransfer-Encoding: chunked")==0);assert(parse(post+"\r\ncontent-length: 100")==0);
    assert(parse(std::string("POST /")+token+" HTTP/1.1\r\nContent-Type: application/octet-stream\r\nContent-Length: -1")==0);
    assert(parse(std::string("POST /")+token+" HTTP/1.1\r\nContent-Type: application/octet-stream\r\nContent-Length: 18446744073709551616")==0);
    assert(ocf_tv_transfer_claim(100,200,0,0));assert(!ocf_tv_transfer_claim(200,200,0,0));assert(!ocf_tv_transfer_claim(100,200,1,0));assert(!ocf_tv_transfer_claim(100,200,0,1));
    assert(ocf_tv_transfer_length(120,200));assert(!ocf_tv_transfer_length(201,200));assert(!ocf_tv_transfer_length(52,200));
    assert(ocf_tv_transfer_chunk(0,60,120,0,&next)&&next==60);assert(!ocf_tv_transfer_chunk(0,60,120,1,&next));assert(!ocf_tv_transfer_chunk(60,61,120,0,&next));assert(!ocf_tv_transfer_chunk(121,1,120,0,&next));assert(ocf_tv_transfer_chunk(60,60,120,1,&next)&&next==120);
    std::cout<<"PASS actual TV local transfer policy: wrong token, path traversal, chunked/duplicate headers, overflow, expired/reused/closed, oversized and truncated requests rejected.\n";
}
