// SPDX-License-Identifier: Apache-2.0
#include "desktop_source_registry.h"
#include <map>
#include <mutex>
#include <random>
namespace ocf::audio_sources {
namespace {
std::string receipt_id(){std::random_device rnd;constexpr char hex[]="0123456789abcdef";std::string id(32,'0');for(auto& c:id)c=hex[rnd()&15];return id;}
struct Session {
 explicit Session(const std::filesystem::path& dir):folder(dir){}
 MegaFolderSession folder;
 std::mutex operations,state;
 bool closing=false,cancelled=false;
 std::optional<std::string> transfer;
 std::optional<std::pair<std::int64_t,std::int64_t>> counts;
 void check(){std::lock_guard<std::mutex> guard(state);if(closing)throw Failure("CLOSED");}
 void finish() noexcept{std::lock_guard<std::mutex> guard(state);transfer.reset();counts.reset();cancelled=false;}
 struct Terminal {Session& session;~Terminal(){session.finish();}};
};
}
struct DesktopSourceRegistry::Impl {
 std::filesystem::path root;
 std::mutex mutex;
 std::map<std::string,std::shared_ptr<Session>> sessions;
 std::size_t opening=0;
 explicit Impl(std::filesystem::path value):root(std::move(value)){
  if(!root.is_absolute()||std::filesystem::is_symlink(root)||!std::filesystem::is_directory(root))throw Failure("UNAVAILABLE");
 }
 std::shared_ptr<Session> find(const std::string& id){std::lock_guard<std::mutex> guard(mutex);auto it=sessions.find(id);if(it==sessions.end())throw Failure("CLOSED");return it->second;}
 struct Opening {Impl& owner;~Opening(){std::lock_guard<std::mutex> guard(owner.mutex);--owner.opening;}};
};
DesktopSourceRegistry::DesktopSourceRegistry(std::filesystem::path path):impl_(std::make_unique<Impl>(std::move(path))){}
DesktopSourceRegistry::~DesktopSourceRegistry(){
 // Platform host shuts down IPC before destroying the registry; do not retain
 // sessions or private unclaimed receipt files beyond that ownership boundary.
 for(auto& entry:impl_->sessions){entry.second->folder.cancel();std::lock_guard<std::mutex> lock(entry.second->operations);entry.second->folder.close();}
}
std::string DesktopSourceRegistry::open(const std::string& link,const std::optional<std::string>& key,const std::optional<std::string>& password){
 auto& impl=*impl_;{std::lock_guard<std::mutex> guard(impl.mutex);if(impl.sessions.size()+impl.opening>=8)throw Failure("BUSY");++impl.opening;}
 Impl::Opening opening{impl};auto id=receipt_id();auto dir=impl.root/("s-"+id);
 if(!std::filesystem::create_directory(dir))throw Failure("UNAVAILABLE");
 try{
#ifndef _WIN32
  std::filesystem::permissions(dir,std::filesystem::perms::owner_all,std::filesystem::perm_options::replace);
#endif
  auto session=std::make_shared<Session>(dir);session->folder.open(link,key,password);
  std::lock_guard<std::mutex> guard(impl.mutex);if(!impl.sessions.emplace(id,session).second)throw Failure("UNAVAILABLE");return id;
 }catch(...){std::error_code ignored;std::filesystem::remove_all(dir,ignored);throw;}
}
std::vector<Item> DesktopSourceRegistry::list(const std::string& id,const std::optional<std::string>& parent){auto s=impl_->find(id);std::lock_guard<std::mutex> op(s->operations);s->check();return s->folder.list(parent);}
void DesktopSourceRegistry::refresh(const std::string& id){auto s=impl_->find(id);std::lock_guard<std::mutex> op(s->operations);s->check();s->folder.refresh();}
SelectedFile DesktopSourceRegistry::download(const std::string& id,const std::string& item,const std::string& revision,const std::string& transfer){
 if(transfer.empty()||transfer.size()>128)throw Failure("INVALID_INPUT");
 auto s=impl_->find(id);std::unique_lock<std::mutex> op(s->operations,std::try_to_lock);if(!op.owns_lock())throw Failure("BUSY");
 {
  std::lock_guard<std::mutex> state(s->state);if(s->closing)throw Failure("CLOSED");if(s->transfer)throw Failure("BUSY");
  // Publish active ID only after preparing core token cancellation mailbox.
  s->folder.prepare_download();s->transfer=transfer;s->cancelled=false;s->counts.reset();
 }
 Session::Terminal terminal{*s};
 auto file=s->folder.download(item,revision,[&](std::int64_t received,std::int64_t total){std::lock_guard<std::mutex> state(s->state);if(!s->cancelled&&!s->closing)s->counts=std::make_pair(received,total);});
 {
  std::lock_guard<std::mutex> state(s->state);
  if(s->cancelled||s->closing){s->folder.dispose(file.token);throw Failure("CANCELLED");}
  // Terminal receipt returned to the Dart private lease. Later cancellation
  // is its owner's responsibility to dispose via the issued token.
  s->transfer.reset();s->counts.reset();
 }
 return file;
}
void DesktopSourceRegistry::cancel(const std::string& id,const std::string& transfer){auto s=impl_->find(id);std::lock_guard<std::mutex> state(s->state);if(s->transfer&&*s->transfer==transfer){s->cancelled=true;s->folder.cancel();}}
std::optional<std::pair<std::int64_t,std::int64_t>> DesktopSourceRegistry::progress(const std::string& id,const std::string& transfer){auto s=impl_->find(id);std::lock_guard<std::mutex> state(s->state);return s->transfer&&*s->transfer==transfer?s->counts:std::nullopt;}
void DesktopSourceRegistry::dispose(const std::string& id,const std::string& token){auto s=impl_->find(id);std::lock_guard<std::mutex> op(s->operations);s->folder.dispose(token);}
void DesktopSourceRegistry::close(const std::string& id){
 auto s=impl_->find(id);{std::lock_guard<std::mutex> state(s->state);s->closing=true;if(s->transfer){s->cancelled=true;s->folder.cancel();}}
 std::lock_guard<std::mutex> op(s->operations);s->folder.close();std::lock_guard<std::mutex> guard(impl_->mutex);impl_->sessions.erase(id);
}
}
