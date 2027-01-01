// SPDX-License-Identifier: Apache-2.0
#include "portable_backup_cipher.h"
#include "mega_folder_session.h"
#include <algorithm>
#include <array>
#include <memory>
#include <openssl/crypto.h>
#include <openssl/evp.h>
#include <openssl/rand.h>
namespace ocf::audio_sources {
namespace {
constexpr std::size_t kMaxPayload=4*1024*1024,kSalt=16,kNonce=12,kTag=16,kKey=32;
constexpr std::array<std::uint8_t,8> kBackupMagic={'O','C','F','S','R','C','0','1'};
constexpr std::array<std::uint8_t,8> kLocalMagic={'O','C','F','S','L','O','C','1'};
constexpr std::size_t kBackupHeader=kBackupMagic.size()+kSalt+kNonce,kLocalHeader=kLocalMagic.size()+kNonce;
struct Key {std::array<std::uint8_t,kKey> bytes{};~Key(){OPENSSL_cleanse(bytes.data(),bytes.size());}};
struct CleansedBytes {Bytes bytes;~CleansedBytes(){if(!bytes.empty())OPENSSL_cleanse(bytes.data(),bytes.size());}};
using Context=std::unique_ptr<EVP_CIPHER_CTX,decltype(&EVP_CIPHER_CTX_free)>;
void require(bool valid){if(!valid)throw Failure("INVALID_INPUT");}
void password_length(const std::string& s){
 // Android/Swift law is UTF-16 code units, not UTF-8 bytes. Reject malformed
 // UTF-8, surrogates, oversized code points and noncanonical byte sequences.
 require(s.size()<=1024);std::size_t units=0;
 for(std::size_t i=0;i<s.size();){auto lead=static_cast<unsigned char>(s[i++]);std::uint32_t cp=0;int more=0;
  if(lead<=0x7f)cp=lead;else if(lead>=0xc2&&lead<=0xdf){cp=lead&0x1f;more=1;}else if(lead>=0xe0&&lead<=0xef){cp=lead&0x0f;more=2;}else if(lead>=0xf0&&lead<=0xf4){cp=lead&7;more=3;}else require(false);
  const auto original=more;require(i+more<=s.size());while(more--){auto ch=static_cast<unsigned char>(s[i++]);require((ch&0xc0)==0x80);cp=(cp<<6)|(ch&0x3f);}
  require((original==0||cp>=(original==1?0x80u:original==2?0x800u:0x10000u))&&cp<=0x10ffffu&&!(cp>=0xd800u&&cp<=0xdfffu));units+=cp>0xffffu?2:1;
 }
 require(units>=12&&units<=256);
}
void random(std::uint8_t* p,std::size_t n){if(RAND_bytes(p,static_cast<int>(n))!=1)throw Failure("UNAVAILABLE");}
void derive(const std::string& password,const std::uint8_t* salt,Key& key){password_length(password);require(PKCS5_PBKDF2_HMAC(password.data(),static_cast<int>(password.size()),salt,kSalt,600000,EVP_sha256(),kKey,key.bytes.data())==1);}
Bytes seal(const Bytes& plain,Bytes header,const std::uint8_t* key){
 require(!plain.empty()&&plain.size()<=kMaxPayload);Context context(EVP_CIPHER_CTX_new(),EVP_CIPHER_CTX_free);require(context!=nullptr);
 auto* ctx=context.get();const auto header_size=header.size();const auto* iv=header.data()+header_size-kNonce;
 Bytes out(header_size+plain.size()+kTag);std::copy(header.begin(),header.end(),out.begin());int count=0,tail=0;
 require(EVP_EncryptInit_ex(ctx,EVP_aes_256_gcm(),nullptr,nullptr,nullptr)==1&&EVP_CIPHER_CTX_ctrl(ctx,EVP_CTRL_GCM_SET_IVLEN,kNonce,nullptr)==1&&EVP_EncryptInit_ex(ctx,nullptr,nullptr,key,iv)==1);
 require(EVP_EncryptUpdate(ctx,nullptr,&count,header.data(),static_cast<int>(header_size))==1);
 require(EVP_EncryptUpdate(ctx,out.data()+header_size,&count,plain.data(),static_cast<int>(plain.size()))==1);
 require(EVP_EncryptFinal_ex(ctx,out.data()+header_size+count,&tail)==1&&static_cast<std::size_t>(count+tail)==plain.size());
 require(EVP_CIPHER_CTX_ctrl(ctx,EVP_CTRL_GCM_GET_TAG,kTag,out.data()+out.size()-kTag)==1);return out;
}
Bytes open(const Bytes& envelope,std::size_t header_size,const std::uint8_t* key){
 require(envelope.size()>header_size+kTag&&envelope.size()<=header_size+kTag+kMaxPayload);Context context(EVP_CIPHER_CTX_new(),EVP_CIPHER_CTX_free);require(context!=nullptr);
 auto* ctx=context.get();const auto* iv=envelope.data()+header_size-kNonce;const auto body=envelope.size()-header_size-kTag;CleansedBytes plain{Bytes(body)};int count=0,tail=0;
 require(EVP_DecryptInit_ex(ctx,EVP_aes_256_gcm(),nullptr,nullptr,nullptr)==1&&EVP_CIPHER_CTX_ctrl(ctx,EVP_CTRL_GCM_SET_IVLEN,kNonce,nullptr)==1&&EVP_DecryptInit_ex(ctx,nullptr,nullptr,key,iv)==1);
 require(EVP_DecryptUpdate(ctx,nullptr,&count,envelope.data(),static_cast<int>(header_size))==1);
 require(EVP_DecryptUpdate(ctx,plain.bytes.data(),&count,envelope.data()+header_size,static_cast<int>(body))==1);
 require(EVP_CIPHER_CTX_ctrl(ctx,EVP_CTRL_GCM_SET_TAG,kTag,const_cast<std::uint8_t*>(envelope.data()+envelope.size()-kTag))==1);
 require(EVP_DecryptFinal_ex(ctx,plain.bytes.data()+count,&tail)==1&&static_cast<std::size_t>(count+tail)==body);
 return std::move(plain.bytes);
}
template<std::size_t N> bool starts(const Bytes& v,const std::array<std::uint8_t,N>& magic){return v.size()>=N&&std::equal(magic.begin(),magic.end(),v.begin());}
}
Bytes seal_backup(const Bytes& plaintext,const std::string& password){
 Bytes header(kBackupHeader);std::copy(kBackupMagic.begin(),kBackupMagic.end(),header.begin());random(header.data()+kBackupMagic.size(),kSalt+kNonce);
 Key key;derive(password,header.data()+kBackupMagic.size(),key);return seal(plaintext,std::move(header),key.bytes.data());
}
Bytes open_backup(const Bytes& envelope,const std::string& password){
 require(starts(envelope,kBackupMagic)&&envelope.size()>kBackupHeader+kTag&&envelope.size()<=kBackupHeader+kTag+kMaxPayload);
 Key key;derive(password,envelope.data()+kBackupMagic.size(),key);return open(envelope,kBackupHeader,key.bytes.data());
}
Bytes seal_local_record(const Bytes& plaintext,const Bytes& key){
 require(key.size()==kKey);Bytes header(kLocalHeader);std::copy(kLocalMagic.begin(),kLocalMagic.end(),header.begin());random(header.data()+kLocalMagic.size(),kNonce);return seal(plaintext,std::move(header),key.data());
}
Bytes open_local_record(const Bytes& envelope,const Bytes& key){require(key.size()==kKey&&starts(envelope,kLocalMagic));return open(envelope,kLocalHeader,key.data());}
}
