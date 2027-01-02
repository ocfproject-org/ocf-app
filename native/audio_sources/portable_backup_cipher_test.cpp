// SPDX-License-Identifier: Apache-2.0
#include "portable_backup_cipher.h"
#include "mega_folder_session.h"
#include <cassert>
using namespace ocf::audio_sources;
template<class F> void reject(F f){bool failed=false;try{f();}catch(const Failure&){failed=true;}assert(failed);}
int main(){
 const Bytes data={0,1,2,3,255,0};const std::string password="synthetic-fixture-\xe2\x82\xac";
 auto backup=seal_backup(data,password);assert(open_backup(backup,password)==data);
 assert(seal_backup(data,password)!=backup);reject([&]{open_backup(backup,"wrong-password");});
 backup.back()^=1;reject([&]{open_backup(backup,password);});backup.back()^=1;
 backup[9]^=1;reject([&]{open_backup(backup,password);});
 reject([&]{seal_backup(data,"short");});reject([&]{seal_backup(data,"synthetic-invalid-\xc0\x80");});
 Bytes key(32,12);auto local=seal_local_record(data,key);assert(open_local_record(local,key)==data);local[0]^=1;reject([&]{open_local_record(local,key);});
}
