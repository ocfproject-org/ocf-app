// SPDX-License-Identifier: Apache-2.0
#include "mega_folder_protocol.h"
#include <cassert>
using namespace ocf::audio_sources;
using namespace ocf::audio_sources::protocol;
template<class F> void rejected(F f){bool failed=false;try{f();}catch(const Failure&){failed=true;}assert(failed);}
int main(){
 CancellationLatch latch;assert(!latch.prepared());latch.cancel();assert(!latch.cancelled());
 latch.prepare();assert(latch.prepared());rejected([&]{latch.prepare();});
 // Cancel after publishing active ID but before SDK token attachment.
 latch.cancel();assert(latch.cancelled());latch.finish();assert(!latch.cancelled()&&!latch.prepared());
 latch.cancel();latch.prepare();assert(!latch.cancelled());latch.finish();
 const std::string base="https://mega.nz/folder/ABCDEFGH", key="abcdefghijklmnopqrstuv";
 const std::string full=base+"#"+key;
 assert(complete_link(full,std::nullopt)==full);
 assert(complete_link(base,key)==full);
 rejected([&]{complete_link(full,key);});rejected([&]{complete_link(base,std::nullopt);});
 rejected([&]{complete_link("https://mega.nz/file/ABCDEFGH#"+key,std::nullopt);});
 rejected([&]{complete_link("https://mega.nz.evil.example/folder/ABCDEFGH#"+key,std::nullopt);});
 rejected([&]{complete_link(base+"?query",key);});rejected([&]{complete_link(base,"short");});
 assert(wrapped_link("https://mega.nz/#P!synthetic-test"));assert(!wrapped_link("https://mega.nz/#P!bad?"));
 assert(id_of(0x12,0xabcdef)=="12:abcdef");assert(handle_of(0x12,"12:abcdef")==0xabcdef);
 rejected([]{handle_of(0x12,"13:abcdef");});rejected([]{handle_of(0x12,"12:0abcdef");});rejected([]{handle_of(0x12,"12:ABCDEF");});
 assert(handle_of(UINT64_MAX,id_of(UINT64_MAX,UINT64_MAX))==UINT64_MAX);
 assert(revision_of(1,20,"synthetic") == "1:20:synthetic");assert(revision_of(1,20,nullptr)=="1:20:null");
}
