// SPDX-License-Identifier: Apache-2.0
#include "mega_folder_session.h"
#include "mega_folder_protocol.h"
#include <megaapi.h>
#include <chrono>
#include <condition_variable>
#include <map>
#include <mutex>
#include <random>
#include <regex>
#include <set>
#include <sstream>
namespace ocf::audio_sources {
namespace {
using namespace mega;
using namespace std::chrono_literals;
constexpr std::int64_t kDecodeReserve = 512LL*1024*1024;
constexpr int kMaxChildren = 100000;
constexpr int kMaxDepth = 4096;
const char* error_code(int code, const char* otherwise) {
 switch (code) {
 case MegaError::API_EACCESS: case MegaError::API_EKEY: return "ACCESS";
 case MegaError::API_ENOENT: return "REVOKED";
 case MegaError::API_EOVERQUOTA: return "QUOTA";
 case MegaError::API_EINCOMPLETE: return "CANCELLED";
 default: return otherwise;
 }
}
using protocol::id_of;
using protocol::handle_of;
std::string revision_of(MegaNode& node) {
 return protocol::revision_of(node.getModificationTime(),node.getSize(),node.getFingerprint());
}
std::string utf8_path(const std::filesystem::path& value) {
 auto data=value.u8string();
 return std::string(reinterpret_cast<const char*>(data.data()),data.size());
}
std::string random_token() {
 std::random_device entropy; static constexpr char hex[]="0123456789abcdef";
 std::string out(32,'0');for(auto& c:out)c=hex[entropy()&15];return out;
}
struct Request final : MegaRequestListener {
 std::mutex mutex; std::condition_variable done; bool finished=false;
 int error=MegaError::API_EINTERNAL;std::string text;
 bool read_text=false, reject_flag=false;
 Request(bool text_result,bool flag_check):read_text(text_result),reject_flag(flag_check){}
 void onRequestFinish(MegaApi*,MegaRequest* req,MegaError* result) override {
  std::lock_guard<std::mutex> guard(mutex);error=result->getErrorCode();
  if(read_text&&req->getText())text=req->getText();
  if(reject_flag&&error==MegaError::API_OK&&req->getFlag())error=MegaError::API_EKEY;
  finished=true;done.notify_one();
 }
};
struct Transfer final : MegaTransferListener {
 std::mutex mutex;std::condition_variable done;bool finished=false;
 int error=MegaError::API_EINTERNAL, temporary=MegaError::API_OK;
 Progress progress;MegaCancelToken* token;
 Transfer(Progress p,MegaCancelToken* t):progress(std::move(p)),token(t){}
 void onTransferUpdate(MegaApi*,MegaTransfer* transfer) override {
  const auto received=transfer->getTransferredBytes(), total=transfer->getTotalBytes();
  try {if(progress&&received>=0&&total>=received)progress(received,total);}catch(...){token->cancel();}
 }
 void onTransferTemporaryError(MegaApi*,MegaTransfer*,MegaError* result) override {
  std::lock_guard<std::mutex> guard(mutex);temporary=result->getErrorCode();
  if(temporary==MegaError::API_EOVERQUOTA||temporary==MegaError::API_EACCESS||temporary==MegaError::API_ENOENT)token->cancel();
 }
 void onTransferFinish(MegaApi*,MegaTransfer*,MegaError* result) override {
  std::lock_guard<std::mutex> guard(mutex);error=result->getErrorCode();finished=true;done.notify_one();
 }
};
}
struct MegaFolderSession::Impl {
 std::filesystem::path directory;
 std::unique_ptr<mega::MegaApi> api;
 std::optional<mega::MegaHandle> root;
 std::mutex cancel_mutex;
 std::unique_ptr<mega::MegaCancelToken> token;
 protocol::CancellationLatch cancellation;bool closed=false;
 std::map<std::string,std::filesystem::path> files;
 explicit Impl(std::filesystem::path path):directory(std::move(path)) {
  if(!directory.is_absolute()||std::filesystem::is_symlink(directory)||!std::filesystem::is_directory(directory)||!std::filesystem::is_empty(directory))throw Failure("UNAVAILABLE");
  const auto index=directory/"sdk-index";
  if(!std::filesystem::create_directory(index))throw Failure("UNAVAILABLE");
  // Pinned official SDK same dedicated read-only public folder constructor as Android.
  mega::MegaApi::setLogToConsole(false);mega::MegaApi::setLogLevel(mega::MegaApi::LOG_LEVEL_FATAL);
  mega::MegaApi::setLogJSON(mega::MegaApi::JSON_LOG_NONE);
  if(mega::MegaApi::getLogJSON()!=mega::MegaApi::JSON_LOG_NONE)throw Failure("UNAVAILABLE");
  api=std::make_unique<mega::MegaApi>(nullptr,utf8_path(index).c_str(),"OCF Private Audio Sources");
  api->setLogExtraForModules(false,false);
  if(mega::MegaApi::getLogJSON()!=mega::MegaApi::JSON_LOG_NONE)throw Failure("UNAVAILABLE");
 }
 template<class Start> std::string request(Start start,const char* fallback,bool text_result=false,bool flag_check=false) {
  if(!api||closed)throw Failure("CLOSED");
  Request listener(text_result,flag_check);
  try{start(&listener);}catch(...){api.reset();root.reset();throw Failure("UNAVAILABLE");}
  std::unique_lock<std::mutex> lock(listener.mutex);
  if(!listener.done.wait_for(lock,90s,[&]{return listener.finished;})) {
   lock.unlock();api.reset();root.reset();throw Failure("OFFLINE");
  }
  const auto error=listener.error;auto text=std::move(listener.text);lock.unlock();
  // Pinned SDK removal takes its SDK mutex: synchronize terminal callback
  // return before stack listener destruction, even if not globally registered.
  api->removeRequestListener(&listener);
  if(error!=mega::MegaError::API_OK)throw Failure(error_code(error,fallback));
  return text;
 }
 std::unique_ptr<mega::MegaNode> live_root() {
  if(closed||!api||!root)throw Failure("CLOSED");
  std::unique_ptr<mega::MegaNode> n(api->getRootNode());
  if(!n||n->getHandle()!=*root||!n->isFolder()||!n->isNodeKeyDecrypted())throw Failure("REVOKED");
  return n;
 }
 std::unique_ptr<mega::MegaNode> node(const std::string& id) {
  live_root();std::unique_ptr<mega::MegaNode> n(api->getNodeByHandle(handle_of(*root,id)));
  if(!n||!n->isNodeKeyDecrypted())throw Failure("ACCESS");
  std::unique_ptr<mega::MegaNode> ancestor(n->copy());std::set<mega::MegaHandle> visited;
  for(int depth=0;ancestor&&depth<kMaxDepth;++depth) {
   auto h=ancestor->getHandle();if(h==*root)return n;
   if(!visited.insert(h).second)break;
   ancestor.reset(api->getParentNode(ancestor.get()));
  }
  throw Failure("ACCESS");
 }
 void cancel() noexcept {std::lock_guard<std::mutex> guard(cancel_mutex);cancellation.cancel();if(token&&cancellation.cancelled())token->cancel();}
 void finish_transfer() noexcept{std::lock_guard<std::mutex> guard(cancel_mutex);token.reset();cancellation.finish();}
 void check_cancelled(){std::lock_guard<std::mutex> guard(cancel_mutex);if(cancellation.cancelled())throw Failure("CANCELLED");}
 struct TransferScope {Impl& session;~TransferScope(){session.finish_transfer();}};
};
MegaFolderSession::MegaFolderSession(std::filesystem::path p):impl_(std::make_unique<Impl>(std::move(p))){}
MegaFolderSession::~MegaFolderSession(){close();}
void MegaFolderSession::open(const std::string& link,const std::optional<std::string>& key,const std::optional<std::string>& password) {
 auto& s=*impl_;if(s.root||s.closed)throw Failure("BUSY");
 if(link.size()>8192||(key&&password))throw Failure("INVALID_INPUT");
 auto full=link;
 if(password){
  if(password->empty()||password->size()>4096||!protocol::wrapped_link(link))throw Failure("INVALID_INPUT");
  full=s.request([&](auto* listener){s.api->decryptPasswordProtectedLink(link.c_str(),password->c_str(),listener);},"ACCESS",true);
  full=protocol::complete_link(full,std::nullopt);
 }else full=protocol::complete_link(link,key);
 s.request([&](auto* listener){s.api->loginToFolder(full.c_str(),listener);},"ACCESS");
 s.request([&](auto* listener){s.api->fetchNodes(listener);},"OFFLINE",false,true);
 std::unique_ptr<mega::MegaNode> n(s.api->getRootNode());
 if(!n||!n->isFolder()||!n->isNodeKeyDecrypted())throw Failure("ACCESS");
 s.root=n->getHandle();
}
void MegaFolderSession::refresh(){auto& s=*impl_;s.live_root();s.request([&](auto* listener){s.api->fetchNodes(listener);},"OFFLINE",false,true);s.live_root();}
std::vector<Item> MegaFolderSession::list(const std::optional<std::string>& parent){
 auto& s=*impl_;auto n=parent?s.node(*parent):s.live_root();if(!n->isFolder())throw Failure("INVALID_INPUT");
 const auto expected=s.api->getNumChildren(n.get());if(expected<0||expected>kMaxChildren)throw Failure("UNAVAILABLE");
 std::unique_ptr<mega::MegaNodeList> children(s.api->getChildren(n.get(),mega::MegaApi::ORDER_DEFAULT_ASC));
 if(!children||children->size()!=expected)throw Failure("UNAVAILABLE");
 std::vector<Item> out;out.reserve(expected);
 for(int i=0;i<expected;++i){auto* child=children->get(i);if(!child||!child->isNodeKeyDecrypted()||child->getParentHandle()!=n->getHandle()||(!child->isFolder()&&!child->isFile())||!child->getName())throw Failure("ACCESS");const auto bytes=child->isFolder()?0:child->getSize();if(bytes<0)throw Failure("UNAVAILABLE");out.push_back({id_of(*s.root,child->getHandle()),revision_of(*child),child->getName(),child->isFolder(),bytes});}
 return out;
}
void MegaFolderSession::prepare_download(){
 auto& s=*impl_;s.live_root();std::lock_guard<std::mutex> guard(s.cancel_mutex);s.cancellation.prepare();
}
SelectedFile MegaFolderSession::download(const std::string& item,const std::string& revision,Progress progress){
 auto& s=*impl_;
 {std::lock_guard<std::mutex> guard(s.cancel_mutex);if(!s.cancellation.prepared())throw Failure("INVALID_INPUT");}
 Impl::TransferScope cleanup{s};s.check_cancelled();auto n=s.node(item);if(!n->isFile())throw Failure("INVALID_INPUT");if(revision_of(*n)!=revision)throw Failure("CHANGED");
 const auto bytes=n->getSize();const auto free=std::filesystem::space(s.directory).available;
 if(bytes<0||static_cast<std::uint64_t>(bytes)>free||kDecodeReserve>free-static_cast<std::uint64_t>(bytes))throw Failure("LOW_SPACE");
 auto receipt=random_token();auto dir=s.directory/receipt;if(!std::filesystem::create_directory(dir))throw Failure("TRANSFER");auto part=dir/"selected.part", final=dir/"selected.audio";
 try {
  {std::lock_guard<std::mutex> guard(s.cancel_mutex);if(s.cancellation.cancelled())throw Failure("CANCELLED");s.token.reset(mega::MegaCancelToken::createInstance());if(!s.token)throw Failure("TRANSFER");}
  Transfer listener(std::move(progress),s.token.get());
  try{s.api->startDownload(n.get(),utf8_path(part).c_str(),nullptr,nullptr,false,s.token.get(),mega::MegaTransfer::COLLISION_CHECK_ALWAYSERROR,mega::MegaTransfer::COLLISION_RESOLUTION_NEW_WITH_N,false,&listener);}
  catch(...){s.cancel();s.api.reset();s.root.reset();throw Failure("TRANSFER");}
  std::unique_lock<std::mutex> lock(listener.mutex);
  if(!listener.done.wait_for(lock,2h,[&]{return listener.finished;})){
   lock.unlock();s.cancel();s.api.reset();s.root.reset();throw Failure("TRANSFER");
  }
  const auto err=listener.error, temporary=listener.temporary;lock.unlock();
  s.api->removeTransferListener(&listener);
  {std::lock_guard<std::mutex> guard(s.cancel_mutex);s.token.reset();if(s.cancellation.cancelled())throw Failure("CANCELLED");}
  if(err!=mega::MegaError::API_OK)throw Failure(error_code(temporary==mega::MegaError::API_EOVERQUOTA||temporary==mega::MegaError::API_EACCESS||temporary==mega::MegaError::API_ENOENT?temporary:err,"TRANSFER"));
  if(std::filesystem::is_symlink(part)||!std::filesystem::is_regular_file(part)||std::filesystem::file_size(part)!=static_cast<uint64_t>(bytes))throw Failure("TRANSFER");
  if(revision_of(*s.node(item))!=revision)throw Failure("CHANGED");
  {std::lock_guard<std::mutex> guard(s.cancel_mutex);
   if(s.cancellation.cancelled())throw Failure("CANCELLED");
   // Linearize successful receipt publication against concurrent cancellation.
   // A cancel before this boundary removes the partial; after it, the adapter
   // can dispose the completed receipt rather than losing a pending cancel.
   std::filesystem::rename(part,final);s.files.emplace(receipt,final);s.cancellation.finish();
  }
  return {receipt,final,bytes};
 }catch(...){std::error_code ec;std::filesystem::remove_all(dir,ec);throw;}
}
void MegaFolderSession::cancel() noexcept{if(impl_)impl_->cancel();}
void MegaFolderSession::dispose(const std::string& token){auto& s=*impl_;auto it=s.files.find(token);if(it==s.files.end())throw Failure("INVALID_INPUT");std::error_code ec;std::filesystem::remove_all(it->second.parent_path(),ec);if(ec)throw Failure("TRANSFER");s.files.erase(it);}
void MegaFolderSession::close() noexcept{if(!impl_||impl_->closed)return;auto& s=*impl_;s.cancel();s.closed=true;s.api.reset();s.root.reset();std::error_code ec;std::filesystem::remove_all(s.directory,ec);s.files.clear();}
}
