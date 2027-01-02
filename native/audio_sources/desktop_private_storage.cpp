// SPDX-License-Identifier: Apache-2.0
#include "desktop_private_storage.h"
#include "mega_folder_session.h"
#include <fstream>
#include <mutex>
#include <openssl/crypto.h>
#include <openssl/rand.h>
#include <regex>
#include <system_error>
#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <aclapi.h>
#include <sddl.h>
#include <shlobj.h>
#include <wincrypt.h>
#else
#include <cerrno>
#include <cstdlib>
#include <fcntl.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <unistd.h>
#ifdef OCF_HAVE_LIBSECRET
#include <libsecret/secret.h>
#endif
#endif
namespace ocf::audio_sources {
namespace fs=std::filesystem;
namespace {
constexpr std::size_t kLimit=4*1024*1024+4096;
void require(bool value){if(!value)throw Failure("UNAVAILABLE");}
struct Secret {Bytes bytes;~Secret(){if(!bytes.empty())OPENSSL_cleanse(bytes.data(),bytes.size());}};
std::string hex(const Bytes& bytes){constexpr char alphabet[]="0123456789abcdef";std::string out;out.reserve(bytes.size()*2);for(auto b:bytes){out+=alphabet[b>>4];out+=alphabet[b&15];}return out;}
Bytes unhex(const std::string& data){require(data.size()==64);Bytes key;key.reserve(32);for(std::size_t i=0;i<data.size();i+=2){auto digit=[](char c){if(c>='0'&&c<='9')return c-'0';if(c>='a'&&c<='f')return c-'a'+10;throw Failure("UNAVAILABLE");};key.push_back(static_cast<std::uint8_t>(digit(data[i])*16+digit(data[i+1])));}return key;}
Bytes random_key(){Bytes key(32);require(RAND_bytes(key.data(),static_cast<int>(key.size()))==1);return key;}
std::string temporary(){Bytes value(16);require(RAND_bytes(value.data(),static_cast<int>(value.size()))==1);return "pending-"+hex(value);}
#ifdef _WIN32
struct LocalMemory {HLOCAL ptr=nullptr;~LocalMemory(){if(ptr)LocalFree(ptr);}};
struct Handle {HANDLE ptr=INVALID_HANDLE_VALUE;~Handle(){if(ptr!=INVALID_HANDLE_VALUE)CloseHandle(ptr);}};
struct UserSid {std::vector<unsigned char> bytes;PSID get(){return reinterpret_cast<TOKEN_USER*>(bytes.data())->User.Sid;}};
UserSid user_sid(){HANDLE token=nullptr;require(OpenProcessToken(GetCurrentProcess(),TOKEN_QUERY,&token)!=0);Handle h{token};DWORD size=0;GetTokenInformation(token,TokenUser,nullptr,0,&size);require(size>0&&size<65536);UserSid sid;sid.bytes.resize(size);require(GetTokenInformation(token,TokenUser,sid.bytes.data(),size,&size)!=0);return sid;}
bool reparse(const fs::path& p){auto a=GetFileAttributesW(p.c_str());return a!=INVALID_FILE_ATTRIBUTES&&(a&FILE_ATTRIBUTE_REPARSE_POINT)!=0;}
void private_dir(const fs::path& p){
 auto user=user_sid();LPWSTR sid_string=nullptr;require(ConvertSidToStringSidW(user.get(),&sid_string)!=0);LocalMemory sid_mem{sid_string};
 std::wstring sddl=L"O:"+std::wstring(sid_string)+L"D:P(A;OICI;FA;;;"+std::wstring(sid_string)+L")(A;OICI;FA;;;SY)";
 PSECURITY_DESCRIPTOR descriptor=nullptr;require(ConvertStringSecurityDescriptorToSecurityDescriptorW(sddl.c_str(),SDDL_REVISION_1,&descriptor,nullptr)!=0);LocalMemory desc{descriptor};
 SECURITY_ATTRIBUTES attr{sizeof(SECURITY_ATTRIBUTES),descriptor,FALSE};
 if(!CreateDirectoryW(p.c_str(),&attr))require(GetLastError()==ERROR_ALREADY_EXISTS);
 require(!reparse(p)&&fs::is_directory(p));PSID owner=nullptr;PACL dacl=nullptr;PSECURITY_DESCRIPTOR actual=nullptr;
 require(GetNamedSecurityInfoW(const_cast<LPWSTR>(p.c_str()),SE_FILE_OBJECT,OWNER_SECURITY_INFORMATION|DACL_SECURITY_INFORMATION,&owner,nullptr,&dacl,nullptr,&actual)==ERROR_SUCCESS);LocalMemory actual_mem{actual};
 require(owner&&EqualSid(user.get(),owner)&&dacl);SID_IDENTIFIER_AUTHORITY nt=SECURITY_NT_AUTHORITY;PSID system=nullptr;require(AllocateAndInitializeSid(&nt,1,SECURITY_LOCAL_SYSTEM_RID,0,0,0,0,0,0,0,&system)!=0);
 struct SidEnd{PSID p;~SidEnd(){FreeSid(p);}} sid_end{system};
 for(DWORD i=0;i<dacl->AceCount;++i){void* entry=nullptr;require(GetAce(dacl,i,&entry)!=0);auto* header=static_cast<ACE_HEADER*>(entry);require(header->AceType==ACCESS_ALLOWED_ACE_TYPE);auto* ace=static_cast<ACCESS_ALLOWED_ACE*>(entry);auto* allowed=reinterpret_cast<PSID>(&ace->SidStart);require(EqualSid(allowed,user.get())||EqualSid(allowed,system));}
}
fs::path data_root(){PWSTR raw=nullptr;require(SHGetKnownFolderPath(FOLDERID_LocalAppData,KF_FLAG_CREATE,nullptr,&raw)==S_OK);struct Free{PWSTR ptr;~Free(){CoTaskMemFree(ptr);}} free{raw};return fs::path(raw)/L"OCF-private-audio-sources";}
void atomic_write(const fs::path& target,const Bytes& bytes){
 require(!reparse(target));auto temp=target.parent_path()/temporary();Handle file{CreateFileW(temp.c_str(),GENERIC_WRITE,0,nullptr,CREATE_NEW,FILE_ATTRIBUTE_NORMAL,nullptr)};require(file.ptr!=INVALID_HANDLE_VALUE);
 try{DWORD written=0;require(bytes.size()<=kLimit&&WriteFile(file.ptr,bytes.data(),static_cast<DWORD>(bytes.size()),&written,nullptr)!=0&&written==bytes.size()&&FlushFileBuffers(file.ptr)!=0);CloseHandle(file.ptr);file.ptr=INVALID_HANDLE_VALUE;require(MoveFileExW(temp.c_str(),target.c_str(),MOVEFILE_REPLACE_EXISTING|MOVEFILE_WRITE_THROUGH)!=0);}catch(...){if(file.ptr!=INVALID_HANDLE_VALUE){CloseHandle(file.ptr);file.ptr=INVALID_HANDLE_VALUE;}DeleteFileW(temp.c_str());throw;}
}
Bytes dpapi(const Bytes& input,bool protect){DATA_BLOB in{static_cast<DWORD>(input.size()),const_cast<BYTE*>(input.data())},out{};BOOL ok=protect?CryptProtectData(&in,L"OCF private audio Sources",nullptr,nullptr,nullptr,CRYPTPROTECT_UI_FORBIDDEN,&out):CryptUnprotectData(&in,nullptr,nullptr,nullptr,nullptr,CRYPTPROTECT_UI_FORBIDDEN,&out);require(ok!=0);LocalMemory free{out.pbData};Bytes result(out.pbData,out.pbData+out.cbData);SecureZeroMemory(out.pbData,out.cbData);return result;}
#else
bool reparse(const fs::path& p){return fs::is_symlink(fs::symlink_status(p));}
void private_dir(const fs::path& p){if(::mkdir(p.c_str(),0700)!=0)require(errno==EEXIST);struct stat value{};require(lstat(p.c_str(),&value)==0&&S_ISDIR(value.st_mode)&&value.st_uid==geteuid()&&(value.st_mode&077)==0);}
fs::path data_root(){const char* xdg=std::getenv("XDG_DATA_HOME");fs::path base=xdg?fs::path(xdg):fs::path();if(!base.is_absolute()){auto home=std::getenv("HOME");require(home&&fs::path(home).is_absolute());base=fs::path(home)/".local/share";}fs::create_directories(base);return base/"OCF-private-audio-sources";}
struct Fd{int value=-1;~Fd(){if(value>=0)::close(value);}};
void atomic_write(const fs::path& target,const Bytes& bytes){
 require(!reparse(target));auto tmp=target.parent_path()/temporary();Fd fd{::open(tmp.c_str(),O_CREAT|O_EXCL|O_WRONLY|O_CLOEXEC|O_NOFOLLOW,0600)};require(fd.value>=0);
 try{std::size_t offset=0;while(offset<bytes.size()){auto count=::write(fd.value,bytes.data()+offset,bytes.size()-offset);if(count<0&&errno==EINTR)continue;require(count>0);offset+=static_cast<std::size_t>(count);}require(fsync(fd.value)==0);require(::rename(tmp.c_str(),target.c_str())==0);Fd parent{::open(target.parent_path().c_str(),O_RDONLY|O_CLOEXEC|O_DIRECTORY|O_NOFOLLOW)};require(parent.value>=0&&fsync(parent.value)==0);}catch(...){::unlink(tmp.c_str());throw;}
}
#endif
std::optional<Bytes> read_file(const fs::path& path){if(!fs::exists(path)){require(!reparse(path));return std::nullopt;}require(!reparse(path)&&fs::is_regular_file(path));auto size=fs::file_size(path);require(size>0&&size<=kLimit);std::ifstream file(path,std::ios::binary);Bytes bytes(static_cast<std::size_t>(size));require(file.read(reinterpret_cast<char*>(bytes.data()),static_cast<std::streamsize>(bytes.size())).good()&&file.peek()==std::char_traits<char>::eof());return bytes;}
Bytes key_for(const fs::path& root,bool already_encrypted){
#ifdef _WIN32
 auto path=root/L"key.dpapi";auto stored=read_file(path);if(stored){auto key=dpapi(*stored,false);require(key.size()==32);return key;}require(!already_encrypted);Secret key{random_key()};auto encrypted=dpapi(key.bytes,true);atomic_write(path,encrypted);return std::move(key.bytes);
#elif defined(OCF_HAVE_LIBSECRET)
 (void)root;
 static const SecretSchema schema=[](){SecretSchema s{};s.name="org.ocfproject.ocf.private-audio-sources";s.flags=SECRET_SCHEMA_NONE;s.attributes[0]={"slot",SECRET_SCHEMA_ATTRIBUTE_STRING};return s;}();
 GError* err=nullptr;auto* stored=secret_password_lookup_sync(&schema,nullptr,&err,"slot","bookmark-key",nullptr);
 if(err){g_error_free(err);throw Failure("UNAVAILABLE");}if(stored){struct SecretString{gchar* ptr;~SecretString(){secret_password_free(ptr);}} cleanup{stored};return unhex(stored);}
 require(!already_encrypted);Secret key{random_key()};auto encoded=hex(key.bytes);auto ok=secret_password_store_sync(&schema,SECRET_COLLECTION_DEFAULT,"OCF private audio Sources",encoded.c_str(),nullptr,&err,"slot","bookmark-key",nullptr);OPENSSL_cleanse(encoded.data(),encoded.size());if(err)g_error_free(err);require(ok!=0);return std::move(key.bytes);
#else
 (void)root;(void)already_encrypted;throw Failure("UNAVAILABLE");
#endif
}
void recover_transfers(const fs::path& transfers){
 static const std::regex owned("^s-[0-9a-f]{32}$");
 for(const auto& entry:fs::directory_iterator(transfers)){
  require(std::regex_match(entry.path().filename().string(),owned)&&!reparse(entry.path())&&entry.is_directory());
  // Traversal is confined to the verified private root; recursive removal
  // does not follow symlinks, and no ordinary Library file is ever here.
  std::error_code ec;fs::remove_all(entry.path(),ec);require(!ec);
 }
}
}
struct DesktopPrivateStorage::Impl {
 fs::path root,transfers,record;Secret key;std::mutex mutex;
#ifdef _WIN32
 Handle lock;
#else
 Fd lock;
#endif
 Impl(){root=data_root();private_dir(root);record=root/"bookmarks.encrypted";transfers=root/"transfers";private_dir(transfers);auto lock_path=root/"owner.lock";require(!reparse(lock_path));
#ifdef _WIN32
  lock.ptr=CreateFileW(lock_path.c_str(),GENERIC_READ|GENERIC_WRITE,0,nullptr,OPEN_ALWAYS,FILE_FLAG_OPEN_REPARSE_POINT,nullptr);require(lock.ptr!=INVALID_HANDLE_VALUE);
#else
  lock.value=::open(lock_path.c_str(),O_CREAT|O_RDWR|O_CLOEXEC|O_NOFOLLOW,0600);require(lock.value>=0&&flock(lock.value,LOCK_EX|LOCK_NB)==0);struct stat value{};require(fstat(lock.value,&value)==0&&S_ISREG(value.st_mode)&&value.st_uid==geteuid()&&(value.st_mode&077)==0);
#endif
  recover_transfers(transfers);key.bytes=key_for(root,fs::exists(record));require(key.bytes.size()==32);
 }
};
DesktopPrivateStorage::DesktopPrivateStorage():impl_(std::make_unique<Impl>()){}
DesktopPrivateStorage::~DesktopPrivateStorage()=default;
fs::path DesktopPrivateStorage::transfer_root() const{return impl_->transfers;}
std::optional<Bytes> DesktopPrivateStorage::read(){auto& s=*impl_;std::lock_guard<std::mutex> guard(s.mutex);auto encrypted=read_file(s.record);if(!encrypted)return std::nullopt;return open_local_record(*encrypted,s.key.bytes);}
void DesktopPrivateStorage::replace(const Bytes& bytes){auto& s=*impl_;std::lock_guard<std::mutex> guard(s.mutex);atomic_write(s.record,seal_local_record(bytes,s.key.bytes));}
}
