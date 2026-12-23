// SPDX-License-Identifier: Apache-2.0
#include "ocf_linux_pack_channel.h"
#include "ocf_linux_original_pack.h"

#include <algorithm>
#include <cstring>
#include <fcntl.h>
#include <unistd.h>
#include <atomic>
#include <fstream>
#include <mutex>
#include <thread>
#include <sys/stat.h>

namespace fs = std::filesystem;
namespace {
constexpr char kChannel[] = "org.ocfproject.ocf.labs/milkdrop";
constexpr size_t kTotal=4912582;
constexpr char kActive[]=".milkdrop-active-v1";
constexpr char kSettings[]="visualizer-state";
bool rotation_ok(int value) { return value==0 || value==30 || value==60 || value==120; }

struct Store : std::enable_shared_from_this<Store> {
  explicit Store(fs::path directory): root(std::move(directory)) {}
  const fs::path root;
  std::mutex mutex;
  std::string state="working";
  std::vector<std::string> names;
  std::string last;
  int seconds=-1;
  std::atomic<size_t> bytes{0};
  std::atomic<bool> stopping{false};

  void Restore() {
    auto self=shared_from_this();
    std::thread([self]{
      auto &store=*self;
      try {
        std::string last;
        int seconds=-1;
        const auto prefs=store.root/kSettings;
        if (fs::symlink_status(prefs).type()==fs::file_type::regular &&
            fs::file_size(prefs)<=1024) {
          std::ifstream settings(prefs);
          std::getline(settings,last);
          if (!(settings>>seconds) || !rotation_ok(seconds)) seconds=-1;
        }
        auto paths=fs::exists(store.root/kActive)?ocf::linux_original::Reopen(store.root):
            std::vector<std::string>{};
        std::lock_guard guard(store.mutex);
        store.last=std::move(last); store.seconds=seconds;
        store.names=std::move(paths);
        store.state=store.names.empty()?"missing":"ready";
        if (!store.names.empty()) store.bytes=kTotal;
      } catch (...) {
        std::lock_guard guard(store.mutex);
        store.state="error";
      }
    }).detach();
  }
  bool HasLocked(const std::string& name) const {
    return state=="ready" && std::binary_search(names.begin(),names.end(),name);
  }
  bool Download() {
    {
      std::lock_guard guard(mutex);
      if (state=="working" || state=="ready") return false;
      state="working"; bytes=0;
    }
    auto self=shared_from_this();
    std::thread([self]{
      auto& store=*self;
      try {
        // GTK and audio tasks never wait on HTTPS/unzip. A process quit can
        // leave a bounded stage; a later download cleans only our own stages.
        const auto directory=store.root.parent_path();
        if (g_mkdir_with_parents(directory.c_str(),0700)!=0)
          throw std::runtime_error("app-private directory");
        if (!fs::exists(store.root) && mkdir(store.root.c_str(),0700)!=0)
          throw std::runtime_error("pack directory");
        if (fs::symlink_status(store.root).type()!=fs::file_type::directory)
          throw std::runtime_error("pack root symlink");
        auto paths=ocf::linux_original::Install(store.root,
            [&](size_t n){store.bytes=n;},
            [&]{return store.stopping.load();});
        std::lock_guard guard(store.mutex);
        store.names=std::move(paths);
        store.state="ready";
        store.bytes=kTotal;
      } catch (...) {
        std::lock_guard guard(store.mutex);
        store.state="error";
      }
    }).detach();
    return true;
  }
  void PersistLocked() {
    // Tiny bounded local metadata only. Pack files never move with prefs.
    try {
      const auto tmp=root/"visualizer-state.tmp";
      if (fs::is_symlink(fs::symlink_status(tmp))) return;
      std::ofstream out(tmp);
      out<<last<<"\n"<<seconds<<"\n";
      out.close();
      if (out.good()) fs::rename(tmp,root/kSettings);
    } catch (...) {}
  }
};

FlValue* Arg(FlMethodCall* call,const char* key, FlValueType type) {
  auto* args=fl_method_call_get_args(call);
  if (!args || fl_value_get_type(args)!=FL_VALUE_TYPE_MAP) return nullptr;
  auto* val=fl_value_lookup_string(args,key);
  return val && fl_value_get_type(val)==type?val:nullptr;
}
void Method(FlMethodChannel*,FlMethodCall* call,gpointer userdata) {
  auto& store=**static_cast<std::shared_ptr<Store>*>(userdata);
  const std::string method=fl_method_call_get_name(call);
  auto reply=[&](FlValue* value=nullptr){fl_method_call_respond_success(call,value,nullptr);if(value)fl_value_unref(value);};
  if (method=="downloadOriginal") return reply(fl_value_new_bool(store.Download()));
  std::lock_guard guard(store.mutex);
  if(method=="status"){
    auto* result=fl_value_new_map();
    auto* names=fl_value_new_list();
    for(const auto& name:store.names)fl_value_append_take(names,fl_value_new_string(name.c_str()));
    fl_value_set_string_take(result,"state",fl_value_new_string(store.state.c_str()));
    fl_value_set_string_take(result,"names",names);
    fl_value_set_string_take(result,"completedBytes",fl_value_new_int(store.bytes));
    fl_value_set_string_take(result,"totalBytes",fl_value_new_int(kTotal));
    return reply(result);
  }
  if(method=="lastOriginal")return reply(store.HasLocked(store.last)?fl_value_new_string(store.last.c_str()):nullptr);
  if(method=="originalRotation")return reply(rotation_ok(store.seconds)?fl_value_new_int(store.seconds):nullptr);
  if(method=="rememberOriginal"){
    auto* name=Arg(call,"name",FL_VALUE_TYPE_STRING);
    if(name && store.HasLocked(fl_value_get_string(name))){
      store.last=fl_value_get_string(name);store.PersistLocked();
    }
    return reply();
  }
  if(method=="rememberOriginalRotation"){
    auto* seconds=Arg(call,"seconds",FL_VALUE_TYPE_INT);
    if(seconds && rotation_ok(fl_value_get_int(seconds))){
      store.seconds=fl_value_get_int(seconds);store.PersistLocked();
    }
    return reply();
  }
  fl_method_call_respond_not_implemented(call,nullptr);
}
std::weak_ptr<Store> g_store;
}

FlMethodChannel* ocf_linux_attach_pack(FlEngine* engine) {
  auto store=g_store.lock();
  if(!store || store->stopping.load()){
    store=std::make_shared<Store>(fs::path(g_get_user_data_dir())/
        "ocf-preview"/"visualizer-pack");
    g_store=store;
    store->Restore();
  }
  g_autoptr(FlStandardMethodCodec) codec=fl_standard_method_codec_new();
  auto* channel=fl_method_channel_new(fl_engine_get_binary_messenger(engine),
      kChannel,FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel,Method,
      new std::shared_ptr<Store>(std::move(store)),
      [](gpointer data){
        auto* binding=static_cast<std::shared_ptr<Store>*>(data);
        (*binding)->stopping.store(true);
        delete binding;
      });
  return channel;
}
std::optional<OcfLinuxPreset> ocf_linux_find_preset(const std::string& name) {
  auto store=g_store.lock();
  if(!store)return std::nullopt;
  std::lock_guard guard(store->mutex);
  if(!store->HasLocked(name))return std::nullopt;
  const auto parent=store->root/kActive;
  return OcfLinuxPreset{(parent/"Milkdrop-Original"/name).string(),(parent/"textures").string()};
}

namespace {
constexpr char kMotionChannel[] = "org.ocfproject.ocf.labs/original-motion";
constexpr char kMotionAccepted[] = "accepted-v1\n";

fs::path motion_marker() {
  // A pack cache, preset name, rotation choice, or backup must never be the
  // source of this versioned decision.
  return fs::path(g_get_user_data_dir()) / "ocf-preview" /
         "visualizer-consent" / "original-motion-v1";
}

bool has_motion_acceptance(const fs::path& marker) {
  if (fs::symlink_status(marker.parent_path()).type() != fs::file_type::directory)
    return false;
  const int fd = open(marker.c_str(), O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK);
  if (fd < 0) return false;
  struct stat metadata {};
  char value[sizeof kMotionAccepted] {};
  const bool accepted = fstat(fd, &metadata) == 0 && S_ISREG(metadata.st_mode) &&
      metadata.st_size == static_cast<off_t>(sizeof kMotionAccepted - 1) &&
      read(fd, value, sizeof value) == static_cast<ssize_t>(sizeof kMotionAccepted - 1) &&
      std::memcmp(value, kMotionAccepted, sizeof kMotionAccepted - 1) == 0;
  close(fd);
  return accepted;
}

bool remember_motion_acceptance(const fs::path& marker) {
  const auto directory = marker.parent_path();
  if (g_mkdir_with_parents(directory.c_str(), 0700) != 0 ||
      fs::symlink_status(directory).type() != fs::file_type::directory)
    return false;
  return g_file_set_contents_full(marker.c_str(), kMotionAccepted,
      sizeof kMotionAccepted - 1,
      static_cast<GFileSetContentsFlags>(G_FILE_SET_CONTENTS_CONSISTENT |
                                        G_FILE_SET_CONTENTS_DURABLE), 0600, nullptr);
}

void motion_method(FlMethodChannel*, FlMethodCall* call, gpointer) {
  const std::string name = fl_method_call_get_name(call);
  if (name == "accepted") {
    bool accepted = false;
    try { accepted = has_motion_acceptance(motion_marker()); } catch (...) {}
    g_autoptr(FlValue) value = fl_value_new_bool(accepted);
    fl_method_call_respond_success(call, value, nullptr);
  } else if (name == "accept") {
    bool saved = false;
    try { saved = remember_motion_acceptance(motion_marker()); } catch (...) {}
    if (saved)
      fl_method_call_respond_success(call, nullptr, nullptr);
    else
      fl_method_call_respond_error(call, "motion-choice-not-saved",
          "Could not retain the Eyes Open motion choice.", nullptr, nullptr);
  } else {
    fl_method_call_respond_not_implemented(call, nullptr);
  }
}
}

FlMethodChannel* ocf_linux_attach_motion_choice(FlEngine* engine) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  auto* channel = fl_method_channel_new(fl_engine_get_binary_messenger(engine),
      kMotionChannel, FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, motion_method, nullptr, nullptr);
  return channel;
}
