// SPDX-License-Identifier: Apache-2.0
#pragma once
#include "mega_folder_session.h"
#include <regex>
#include <sstream>
namespace ocf::audio_sources::protocol {
// Serialize externally with the session's mutex. A platform adapter prepares
// before exposing its active transfer ID. Cancellation cannot be lost before
// the SDK token is attached, and a late cancel after finish cannot poison reuse.
class CancellationLatch {
 bool prepared_=false, cancelled_=false;
 public:
 void prepare(){if(prepared_)throw Failure("BUSY");prepared_=true;cancelled_=false;}
 bool prepared() const{return prepared_;}
 bool cancelled() const{return cancelled_;}
 void cancel(){if(prepared_)cancelled_=true;}
 void finish(){prepared_=false;cancelled_=false;}
};
inline bool folder_link(const std::string& value) {
 static const std::regex pattern(R"(^https://mega\.nz/folder/[A-Za-z0-9_-]{8}#[A-Za-z0-9_-]{22}$)");
 return value.size()<128&&std::regex_match(value,pattern);
}
inline bool wrapped_link(const std::string& value) {
 static const std::regex pattern(R"(^https://mega\.nz/#P![A-Za-z0-9_-]+$)");
 return value.size()<=8192&&std::regex_match(value,pattern);
}
inline std::string complete_link(const std::string& link,const std::optional<std::string>& key) {
 auto full=link;
 if(key){
  static const std::regex base(R"(^https://mega\.nz/folder/[A-Za-z0-9_-]{8}$)"), token("^[A-Za-z0-9_-]{22}$");
  if(link.size()>=128||key->size()!=22||!std::regex_match(link,base)||!std::regex_match(*key,token))throw Failure("INVALID_INPUT");
  full+="#"+*key;
 }
 if(!folder_link(full))throw Failure("INVALID_INPUT");
 return full;
}
inline std::string id_of(std::uint64_t root,std::uint64_t handle) {
 std::ostringstream text; text<<std::hex<<root<<':'<<handle; return text.str();
}
inline std::uint64_t handle_of(std::uint64_t root,const std::string& id) {
 static const std::regex pattern("^[0-9a-f]{1,16}:[0-9a-f]{1,16}$");
 if(id.size()>33||!std::regex_match(id,pattern))throw Failure("INVALID_INPUT");
 const auto handle=std::stoull(id.substr(id.find(':')+1),nullptr,16);
 if(id_of(root,handle)!=id)throw Failure("INVALID_INPUT");
 return handle;
}
inline std::string revision_of(std::int64_t modified,std::int64_t bytes,const char* fingerprint) {
 return std::to_string(modified)+":"+std::to_string(bytes)+":"+(fingerprint?fingerprint:"null");
}
}
