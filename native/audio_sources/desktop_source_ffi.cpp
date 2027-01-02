// SPDX-License-Identifier: Apache-2.0
#include "desktop_private_storage.h"
#include "desktop_source_registry.h"
#include <cstdlib>
#include <cstring>
#include <mutex>
#include <openssl/crypto.h>
#include <set>
#include <sstream>
#ifdef _WIN32
#define OCF_EXPORT extern "C" __declspec(dllexport)
#else
#define OCF_EXPORT extern "C" __attribute__((visibility("default")))
#endif
namespace ocf::audio_sources {
namespace {
// Only a bounded closed protocol is exported. Source credentials travel in
// the process's FFI memory, not process arguments, logs or an external helper.
std::string quote(const std::string& text){
 std::string out="\"";constexpr char hex[]="0123456789abcdef";
 for(unsigned char c:text){if(c=='"'||c=='\\'){out+='\\';out+=static_cast<char>(c);}else if(c<0x20){out+="\\u00";out+=hex[c>>4];out+=hex[c&15];}else out+=static_cast<char>(c);}return out+'"';
}
std::string hex_bytes(const Bytes& bytes){std::string out;out.reserve(bytes.size()*2);constexpr char hex[]="0123456789abcdef";for(auto byte:bytes){out+=hex[byte>>4];out+=hex[byte&15];}return out;}
std::string string_arg(const char* raw){if(!raw)throw Failure("INVALID_INPUT");std::string value(raw);if(value.empty()||value.size()>8192)throw Failure("INVALID_INPUT");return value;}
std::optional<std::string> optional_arg(const char* raw){return raw?std::optional<std::string>(string_arg(raw)):std::nullopt;}
Bytes buffer(const std::uint8_t* data,std::size_t bytes){if(!data||bytes==0||bytes>4*1024*1024+52)throw Failure("INVALID_INPUT");return Bytes(data,data+bytes);}
struct Sensitive {Bytes bytes;~Sensitive(){if(!bytes.empty())OPENSSL_cleanse(bytes.data(),bytes.size());}};
struct Runtime {DesktopPrivateStorage storage;DesktopSourceRegistry sources{storage.transfer_root()};};
Runtime& runtime(){static std::mutex mutex;static std::unique_ptr<Runtime> instance;std::lock_guard<std::mutex> guard(mutex);if(!instance)instance=std::make_unique<Runtime>();return *instance;}
std::string result(const std::string& value){return "{\"value\":"+value+"}";}
std::string error(const std::string& code){static const std::set<std::string> closed={"INVALID_INPUT","ACCESS","REVOKED","QUOTA","OFFLINE","LOW_SPACE","CANCELLED","BUSY","CLOSED","CHANGED","TRANSFER","UNAVAILABLE"};return "{\"error\":"+quote(closed.count(code)?code:"UNAVAILABLE")+"}";}
std::string path_text(const std::filesystem::path& path){auto raw=path.u8string();return std::string(reinterpret_cast<const char*>(raw.data()),raw.size());}
char* owned_response(const std::string& value){auto* data=static_cast<char*>(std::malloc(value.size()+1));if(!data)return nullptr;std::memcpy(data,value.c_str(),value.size()+1);return data;}
std::string invoke(const std::string& method,const char* a,const char* b,const char* c,const char* d,const std::uint8_t* bytes,std::size_t size){
 if(method=="capabilities"){
  try{runtime();return result("{\"protocol\":1,\"provider\":\"mega\",\"available\":true}");}
  catch(...){return result("{\"protocol\":1,\"provider\":\"mega\",\"available\":false}");}
 }
 auto& r=runtime();
 if(method=="open")return result(quote(r.sources.open(string_arg(a),optional_arg(b),optional_arg(c))));
 if(method=="list"){
  auto items=r.sources.list(string_arg(a),optional_arg(b));std::string out="[";bool first=true;
  for(auto& item:items){if(!first)out+=',';first=false;out+="{\"id\":"+quote(item.id)+",\"revision\":"+quote(item.revision)+",\"name\":"+quote(item.name)+",\"folder\":"+(item.folder?"true":"false")+",\"bytes\":"+std::to_string(item.bytes)+"}";if(out.size()>16*1024*1024)throw Failure("UNAVAILABLE");}
  return result(out+"]");
 }
 if(method=="refresh"){r.sources.refresh(string_arg(a));return result("null");}
 if(method=="download"){
  auto file=r.sources.download(string_arg(a),string_arg(b),string_arg(c),string_arg(d));
  return result("{\"token\":"+quote(file.token)+",\"path\":"+quote(path_text(file.path))+",\"bytes\":"+std::to_string(file.bytes)+"}");
 }
 if(method=="cancel"){r.sources.cancel(string_arg(a),string_arg(b));return result("null");}
 if(method=="progress"){
  auto counts=r.sources.progress(string_arg(a),string_arg(b));if(!counts)return result("null");
  return result("{\"session\":"+quote(string_arg(a))+",\"transfer\":"+quote(string_arg(b))+",\"received\":"+std::to_string(counts->first)+",\"total\":"+std::to_string(counts->second)+"}");
 }
 if(method=="dispose"){r.sources.dispose(string_arg(a),string_arg(b));return result("null");}
 if(method=="close"){r.sources.close(string_arg(a));return result("null");}
 if(method=="read") {auto value=r.storage.read();if(!value)return result("null");Sensitive data{std::move(*value)};return result(quote(hex_bytes(data.bytes)));}
 if(method=="replace"){Sensitive data{buffer(bytes,size)};r.storage.replace(data.bytes);return result("null");}
 if(method=="sealBackup"||method=="openBackup") {
  Sensitive data{buffer(bytes,size)};auto password=string_arg(a);struct Clean{std::string& text;~Clean(){OPENSSL_cleanse(text.data(),text.size());}} clean{password};
  Sensitive output{method=="sealBackup"?seal_backup(data.bytes,password):open_backup(data.bytes,password)};return result(quote(hex_bytes(output.bytes)));
 }
 throw Failure("INVALID_INPUT");
}
}
}
OCF_EXPORT char* ocf_sources_invoke(const char* method,const char* a,const char* b,const char* c,const char* d,const std::uint8_t* bytes,std::size_t size) noexcept {
 using namespace ocf::audio_sources;
 try {auto output=invoke(string_arg(method),a,b,c,d,bytes,size);auto* response=owned_response(output);OPENSSL_cleanse(output.data(),output.size());return response;}
 catch(const Failure& failure){return owned_response(error(failure.what()));}
 catch(...){return owned_response(error("UNAVAILABLE"));}
}
OCF_EXPORT void ocf_sources_free_response(char* data) noexcept{if(data){OPENSSL_cleanse(data,std::strlen(data));std::free(data);}}
