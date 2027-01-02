// SPDX-License-Identifier: Apache-2.0
#include "tv_transfer_policy.h"
#include <algorithm>
#include <cctype>
#include <charconv>
#include <cstring>
#include <map>
#include <string>
#include <string_view>

namespace {
std::string lower(std::string_view value) {std::string s(value);std::transform(s.begin(),s.end(),s.begin(),[](unsigned char c){return static_cast<char>(std::tolower(c));});return s;}
std::string_view trim(std::string_view value) {while(!value.empty()&&(value.front()==' '||value.front()=='\t'))value.remove_prefix(1);while(!value.empty()&&(value.back()==' '||value.back()=='\t'))value.remove_suffix(1);return value;}
}
int ocf_tv_transfer_review(const uint8_t* header,size_t size,const char* token,uint64_t* length){
    if(!header||!size||size>8192||!token||!*token||!length)return 0;
    std::string_view text(reinterpret_cast<const char*>(header),size);
    for(unsigned char c:text)if((c<32&&c!='\r'&&c!='\n'&&c!='\t')||c>126)return 0;
    for(size_t i=0;i<text.size();++i)if((text[i]=='\r'&&(i+1==text.size()||text[i+1]!='\n'))||(text[i]=='\n'&&(!i||text[i-1]!='\r')))return 0;
    auto boundary=text.find("\r\n");auto request=text.substr(0,boundary);std::string_view rest=boundary==text.npos?std::string_view{}:text.substr(boundary+2);
    auto first=request.find(' '),last=request.rfind(' ');if(first==request.npos||last==first)return 0;
    auto method=request.substr(0,first),path=request.substr(first+1,last-first-1),version=request.substr(last+1);
    if((method!="GET"&&method!="POST")||(version!="HTTP/1.1"&&version!="HTTP/1.0")||path.size()!=std::strlen(token)+1||path.front()!='/'||path.substr(1)!=token)return 0;
    std::map<std::string,std::string> headers;
    while(!rest.empty()){
        auto next=rest.find("\r\n");auto line=rest.substr(0,next);rest=next==rest.npos?std::string_view{}:rest.substr(next+2);
        auto sep=line.find(':');if(sep==line.npos||sep==0)return 0;auto key=lower(line.substr(0,sep));
        if(!std::all_of(key.begin(),key.end(),[](unsigned char c){return std::isalnum(c)||c=='-';})||!headers.emplace(key,std::string(trim(line.substr(sep+1)))).second)return 0;
    }
    if(headers.count("transfer-encoding"))return 0;
    uint64_t bytes=0;auto found=headers.find("content-length");if(found!=headers.end()){
        auto s=found->second;auto parsed=std::from_chars(s.data(),s.data()+s.size(),bytes);if(s.empty()||parsed.ec!=std::errc{}||parsed.ptr!=s.data()+s.size())return 0;
    }
    if(method=="GET"){if(bytes)return 0;*length=0;return 1;}
    auto type=headers.find("content-type");if(!bytes||type==headers.end()||lower(type->second)!="application/octet-stream")return 0;
    *length=bytes;return 2;
}
int ocf_tv_transfer_claim(uint64_t now,uint64_t deadline,int claimed,int closed){return !claimed&&!closed&&now<deadline;}
int ocf_tv_transfer_length(uint64_t length,uint64_t limit){return length>52&&length<=limit;}
int ocf_tv_transfer_chunk(uint64_t received,uint64_t chunk,uint64_t total,int end_of_stream,uint64_t* next){
    if(!next||received>total||!chunk||chunk>total-received)return 0;auto value=received+chunk;
    if(end_of_stream&&value!=total)return 0;*next=value;return 1;
}
