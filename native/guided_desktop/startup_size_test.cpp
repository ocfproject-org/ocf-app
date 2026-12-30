// SPDX-License-Identifier: Apache-2.0
#include "startup_size.h"
#include <cassert>
int main(){
 using ocf::guided::StartupSize;
 assert(StartupSize(640,360)==std::make_pair(640u,360u));
 assert(StartupSize(480,360)==std::make_pair(480u,360u));
 assert(StartupSize(1280,720)==std::make_pair(640u,360u));
 assert(StartupSize(1200,900)==std::make_pair(480u,360u));
 assert(StartupSize(720,1080)==std::make_pair(240u,360u));
 assert(StartupSize(1920,2)==std::make_pair(640u,2u));
 assert(StartupSize(2,1080)==std::make_pair(2u,360u));
 for(unsigned w=2;w<=1920;w+=19)for(unsigned h=2;h<=1080;h+=13){
   auto [a,b]=StartupSize(w,h);assert(a>=2&&a<=640&&b>=2&&b<=360&&a<=w&&b<=h);
 }
}
