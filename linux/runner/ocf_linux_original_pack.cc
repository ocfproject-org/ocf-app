// SPDX-License-Identifier: Apache-2.0
// Linux Original acquisition prototype. The caller owns a private, exclusive cache root.
#include <archive.h>
#include <archive_entry.h>
#include <curl/curl.h>
#include <glib.h>
#include <algorithm>
#include <cstdio>
#include <array>
#include <filesystem>
#include <fstream>
#include <functional>
#include <memory>
#include "ocf_linux_original_pack.h"
#include <iostream>
#include <map>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>
#include <sys/stat.h>
#include <fcntl.h>
#include <sys/file.h>
#include <unistd.h>

namespace ocf::linux_original {
namespace {
namespace fs = std::filesystem;
constexpr size_t kExpanded = 16u << 20;
struct Source {
  const char *repo, *revision, *sha, *folder;
  size_t bytes, count, max_entry;
  std::set<std::string> extensions;
};
const Source kPresets{
  "presets-milkdrop-original", "e03b83e3338d8f1ed6cbcf908c719f249ef24288",
  "4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d",
  "Milkdrop-Original", 1422296, 552, 128u << 10, {".milk"}};
const Source kTextures{
  "presets-milkdrop-texture-pack", "6368812f27bc747b517218fbf89d21d59afce4d9",
  "38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a",
  "textures", 3490286, 67, 4u << 20, {".bmp",".dds",".jpg",".jpeg",".png",".tga",".webp"}};
void require(bool ok, const char* msg) { if (!ok) throw std::runtime_error(msg); }
using Bytes = std::vector<unsigned char>;
std::string digest(const Bytes& bytes) {
  char* sha = g_compute_checksum_for_data(G_CHECKSUM_SHA256, bytes.data(), bytes.size());
  require(sha != nullptr, "checksum failure");
  std::string out(sha);
  g_free(sha);
  return out;
}
struct Transfer {
  const Source& source;
  Bytes bytes;
  const std::function<void(size_t)>& progress;
  const std::function<bool()>& canceled;
};
int abort_download(void* user, curl_off_t, curl_off_t, curl_off_t, curl_off_t) noexcept {
  return static_cast<Transfer*>(user)->canceled() ? 1 : 0;
}
size_t receive(char* data, size_t size, size_t count, void* p) noexcept {
  auto& transfer = *static_cast<Transfer*>(p);
  if (!size || count > (transfer.source.bytes-transfer.bytes.size())/size) return 0;
  try { transfer.bytes.insert(transfer.bytes.end(),data,data+size*count); transfer.progress(transfer.bytes.size()); }
  catch (...) { return 0; }
  return size*count;
}
Bytes acquire(const Source& source, const std::function<void(size_t)>& progress,
              const std::function<bool()>& canceled) {
  const std::string url = std::string("https://codeload.github.com/projectM-visualizer/") +
                          source.repo + "/zip/" + source.revision;
  std::unique_ptr<CURL, decltype(&curl_easy_cleanup)> request(curl_easy_init(),curl_easy_cleanup);
  require(bool(request),"HTTPS client failure");
  Transfer transfer{source,{},progress,canceled};
  transfer.bytes.reserve(source.bytes);
  curl_easy_setopt(request.get(),CURLOPT_URL,url.c_str());
  curl_easy_setopt(request.get(),CURLOPT_PROTOCOLS_STR,"https");
  curl_easy_setopt(request.get(),CURLOPT_FOLLOWLOCATION,0L);
  curl_easy_setopt(request.get(),CURLOPT_CONNECTTIMEOUT,12L);
  curl_easy_setopt(request.get(),CURLOPT_TIMEOUT,45L);
  curl_easy_setopt(request.get(),CURLOPT_LOW_SPEED_LIMIT,1L);
  curl_easy_setopt(request.get(),CURLOPT_LOW_SPEED_TIME,8L);
  curl_easy_setopt(request.get(),CURLOPT_NOSIGNAL,1L);
  curl_easy_setopt(request.get(),CURLOPT_NOPROGRESS,0L);
  curl_easy_setopt(request.get(),CURLOPT_XFERINFOFUNCTION,abort_download);
  curl_easy_setopt(request.get(),CURLOPT_XFERINFODATA,&transfer);
  curl_easy_setopt(request.get(),CURLOPT_MAXFILESIZE_LARGE,curl_off_t(source.bytes));
  curl_easy_setopt(request.get(),CURLOPT_ACCEPT_ENCODING,"identity");
  curl_easy_setopt(request.get(),CURLOPT_HTTP_CONTENT_DECODING,0L);
  curl_easy_setopt(request.get(),CURLOPT_WRITEFUNCTION,receive);
  curl_easy_setopt(request.get(),CURLOPT_WRITEDATA,&transfer);
  const auto status = curl_easy_perform(request.get());
  if (status != CURLE_OK) throw std::runtime_error(curl_easy_strerror(status));
  long code=0; curl_off_t length=-1;
  curl_easy_getinfo(request.get(),CURLINFO_RESPONSE_CODE,&code);
  curl_easy_getinfo(request.get(),CURLINFO_CONTENT_LENGTH_DOWNLOAD_T,&length);
  require(code==200 && (length<0 || size_t(length)==source.bytes),"HTTPS size/status mismatch");
  require(transfer.bytes.size()==source.bytes && digest(transfer.bytes)==source.sha,
          "upstream SHA-256/byte count mismatch");
  return std::move(transfer.bytes);
}
std::string fold(const std::string& name) {
  auto* key = g_utf8_casefold(name.c_str(),name.size());
  require(key != nullptr,"asset folding error");
  std::string out(key); g_free(key); return out;
}
bool valid_name(const std::string& name,const Source& source) {
  if (name.empty() || name.size()>255 || name.find_first_of("/\\:")!=name.npos ||
      !g_utf8_validate(name.c_str(),name.size(),nullptr)) return false;
  for (const char* c=name.c_str();*c;c=g_utf8_next_char(c))
    if (g_unichar_iscntrl(g_utf8_get_char(c))) return false;
  return source.extensions.count(fold(fs::path(name).extension().string()));
}
using Manifest = std::map<std::string,std::string>;
void extract(const Source& source,const Bytes& input,const fs::path& stage,Manifest& manifest) {
  require(input.size()==source.bytes && digest(input)==source.sha,"unverified archive passed to extractor");
  const fs::path folder=stage/source.folder;
  require(fs::create_directory(folder),"stage directory unavailable");
  const std::string prefix=std::string(source.repo)+"-"+source.revision+"/"+source.folder+"/";
  std::unique_ptr<archive,decltype(&archive_read_free)> zip(archive_read_new(),archive_read_free);
  require(bool(zip),"archive reader unavailable");
  require(archive_read_support_format_zip(zip.get())==ARCHIVE_OK &&
          archive_read_open_memory(zip.get(),input.data(),input.size())==ARCHIVE_OK,
          "invalid ZIP");
  archive_entry* entry=nullptr;
  std::set<std::string> names;
  unsigned entries=0;
  size_t expanded=0;
  for (;;) {
    int status=archive_read_next_header(zip.get(),&entry);
    if (status==ARCHIVE_EOF) break;
    require(status==ARCHIVE_OK && ++entries<=source.count+32,"invalid or oversized ZIP directory");
    const auto* path=archive_entry_pathname_utf8(entry);
    require(path!=nullptr,"invalid ZIP path encoding");
    const std::string full(path);
    if (archive_entry_filetype(entry)==AE_IFDIR || full.rfind(prefix,0)!=0) continue;
    const std::string name=full.substr(prefix.size());
    if (!source.extensions.count(fold(fs::path(name).extension().string()))) continue;
    require(valid_name(name,source) && names.insert(fold(name)).second &&
            names.size()<=source.count && archive_entry_filetype(entry)==AE_IFREG &&
            !archive_entry_symlink(entry) && !archive_entry_hardlink(entry) &&
            !archive_entry_is_encrypted(entry),"unsafe or duplicate ZIP asset");
    const auto size=archive_entry_size(entry);
    require(size>0 && size_t(size)<=source.max_entry &&
            size_t(size)<=kExpanded-expanded,"expanded asset exceeds bounds");
    Bytes bytes(size_t(size)+1);
    size_t filled=0;
    while (filled<bytes.size()) {
      const auto n=archive_read_data(zip.get(),bytes.data()+filled,bytes.size()-filled);
      require(n>=0,"ZIP decompression failure");
      if (!n) break;
      filled+=n;
    }
    require(filled==size_t(size),"ZIP asset size mismatch");
    bytes.resize(filled);
    std::ofstream file(folder/name,std::ios::binary|std::ios::out);
    file.write(reinterpret_cast<const char*>(bytes.data()),bytes.size());
    file.close();
    require(file.good(),"asset write failure");
    expanded+=filled;
    manifest.emplace(std::string(source.folder)+"/"+name,digest(bytes));
  }
  require(names.size()==source.count,"incomplete ZIP pack");
}
std::vector<std::string> inspect(const fs::path& active) {
  require(fs::symlink_status(active).type()==fs::file_type::directory,"cache unavailable");
  const auto manifest_file=active/"manifest";
  require(fs::symlink_status(manifest_file).type()==fs::file_type::regular &&
          fs::file_size(manifest_file)<=222000,"invalid local manifest");
  std::ifstream manifest(manifest_file);
  std::string line;
  require(bool(std::getline(manifest,line)) &&
          line==std::string(kPresets.sha)+" "+kTextures.sha,"wrong pack identity");
  Manifest expected;
  while (std::getline(manifest,line)) {
    require(line.size()>65 && line[64]==' ' && expected.size()<kPresets.count+kTextures.count &&
            expected.emplace(line.substr(65),line.substr(0,64)).second,"invalid local manifest");
  }
  require(manifest.eof() && expected.size()==kPresets.count+kTextures.count,"incomplete local manifest");
  std::vector<std::string> presets;
  for (const auto* source : {&kPresets,&kTextures}) {
    const auto directory=active/source->folder;
    require(fs::symlink_status(directory).type()==fs::file_type::directory,"cache folder unavailable");
    size_t count=0, total=0;
    std::set<std::string> names;
    for (const auto& file:fs::directory_iterator(directory)) {
      const auto name=file.path().filename().string();
      require(++count<=source->count && valid_name(name,*source) &&
              names.insert(fold(name)).second &&
              file.symlink_status().type()==fs::file_type::regular,"unexpected cache asset");
      const auto length=file.file_size();
      require(length>0 && length<=source->max_entry && length<=kExpanded-total,
              "local cache size bounds");
      Bytes bytes(length);
      std::ifstream input(file.path(),std::ios::binary);
      require(bool(input.read(reinterpret_cast<char*>(bytes.data()),bytes.size())) &&
              input.peek()==std::ifstream::traits_type::eof(),"local asset read failure");
      const auto hash=expected.find(std::string(source->folder)+"/"+name);
      require(hash!=expected.end() && hash->second==digest(bytes),"cached asset digest mismatch");
      total+=length;
      if (source==&kPresets) presets.push_back(name);
    }
    require(count==source->count,"cached catalog incomplete");
  }
  std::sort(presets.begin(),presets.end());
  return presets;
}
}
std::vector<std::string> Reopen(const fs::path& root) {
  return inspect(root/".milkdrop-active-v1");
}
std::vector<std::string> Install(const fs::path& root,
    const std::function<void(size_t)>& progress, const std::function<bool()>& canceled) {
  struct Lock {
    int fd;
    ~Lock() { if (fd >= 0) close(fd); }
  } lock{open((root/".milkdrop.lock").c_str(),O_CREAT|O_NOFOLLOW|O_CLOEXEC|O_RDWR,0600)};
  require(lock.fd>=0 && flock(lock.fd,LOCK_EX|LOCK_NB)==0,"pack writer already active");
  const auto active=root/".milkdrop-active-v1";
  const auto existing=fs::symlink_status(active).type()!=fs::file_type::not_found;
  if (existing) {
    try { return inspect(active); }
    catch (...) { /* Keep invalid bytes in place until a replacement is verified. */ }
  }
  for (const auto& item:fs::directory_iterator(root))
    if (item.path().filename().string().rfind(".milkdrop-stage.",0)==0 &&
        item.symlink_status().type()==fs::file_type::directory)
      fs::remove_all(item.path());
  require(!canceled(),"preset acquisition canceled");
  std::string pattern=(root/".milkdrop-stage.XXXXXXXX").string();
  require(mkdtemp(pattern.data())!=nullptr,"stage creation failed");
  const fs::path stage(pattern);
  try {
    Manifest manifest;
    extract(kPresets,acquire(kPresets,progress,canceled),stage,manifest);
    require(!canceled(),"preset acquisition canceled");
    extract(kTextures,acquire(kTextures,[&](size_t bytes){
      progress(kPresets.bytes+bytes);
    },canceled),stage,manifest);
    std::ofstream saved(stage/"manifest");
    saved<<kPresets.sha<<" "<<kTextures.sha<<"\n";
    for (const auto& file:manifest) saved<<file.second<<" "<<file.first<<"\n";
    saved.close();
    require(saved.good(),"manifest write failure");
    auto names=inspect(stage);
    require(!canceled(),"preset acquisition canceled");
    if (existing) {
      // Atomically replace only this private pack after rechecking all bytes.
      // Keep the previous tree if the target filesystem cannot exchange.
      require(renameat2(AT_FDCWD, stage.c_str(), AT_FDCWD, active.c_str(),
                        RENAME_EXCHANGE)==0,"pack atomic replacement unavailable");
      std::error_code ignored;
      fs::remove_all(stage,ignored);
    } else {
      fs::rename(stage,active);
    }
    return names;
  } catch (...) {
    std::error_code error;
    fs::remove_all(stage,error);
    throw;
  }
}

}  // namespace ocf::linux_original
