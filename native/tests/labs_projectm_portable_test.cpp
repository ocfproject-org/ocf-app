// SPDX-License-Identifier: Apache-2.0
// Actual pinned C ABI version and pure contract checks. No GL context here.
#include "../labs_projectm_portable.hpp"
#include <cmath>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <limits>
#include <stdexcept>

namespace fs=std::filesystem;
using namespace ocf::labs;
namespace { void Check(bool value,const char* message){if(!value)throw std::runtime_error(message);} }
int main(int argc,char** argv){
  try{
    Check(argc==2,"Pass a new temporary directory");
    Check(PortableProjectM::PinnedRuntimeVersion(),"not exact linked ProjectM 4.1.8");
    const auto fit=TextureExtent::Fit(1080,540);Check(fit&&fit->width==480&&fit->height==240,"fit extent");
    Check(!TextureExtent::Fit(-1,100)&&!TextureExtent::Fit(10000,100),"extent bounds");
    Check(TextureExtent::Fit(1,1080)->width==1,"small extent");
    Check(ValidStereoInput(nullptr,0)&&!ValidStereoInput(nullptr,2),"stereo null contract");
    float values[]={.3f,-.4f,std::numeric_limits<float>::quiet_NaN(),0.f};
    Check(ValidStereoInput(values,2)&&!ValidStereoInput(values,3)&&!ValidStereoInput(values,4)&&!ValidStereoInput(values,1026),"stereo bounds");
    std::vector<uint8_t> raw{1,2,3,4,5,6,7,8},rgba;
    Check(CopyReadback({1,2},raw,rgba)&&rgba==std::vector<uint8_t>({5,6,7,255,1,2,3,255}),"actual RGBA row copy");
    Check(!CopyReadback({2,2},raw,rgba)&&!CopyReadback({1,2},raw,raw),"bad readback buffer");
    // No GL context or engine creation: invalid requests must fail before it.
    PortableProjectM host;Check(!host.Open({0,1},"square")&&!host.Open({1,1},"not-a-preset")&&!host.Render(values,2)&&host.Close(),"closed engine fails safely");
    const auto root=fs::absolute(fs::path(argv[1]));
    Check(!fs::exists(root),"test root already exists");fs::create_directories(root/".milkdrop-active-v1"/"Milkdrop-Original");fs::create_directory(root/".milkdrop-active-v1"/"textures");
    const auto active=fs::canonical(root/".milkdrop-active-v1");const auto file=active/"Milkdrop-Original"/"fixture.milk";
    {std::ofstream out(file,std::ios::binary);out<<"synthetic test fixture, never loaded";}
    auto preset=OriginalPresetPaths::FromVerifiedCatalog(active,{"fixture.milk"},"fixture.milk");
    Check(preset&&preset->file()==file,"catalog resolves exact local path");
    Check(!OriginalPresetPaths::FromVerifiedCatalog(active,{"other.milk"},"fixture.milk"),"unlisted preset rejected");
    Check(!OriginalPresetPaths::FromVerifiedCatalog(active,{"fixture.milk","fixture.milk"},"fixture.milk"),"duplicate identity rejected");
    Check(!OriginalPresetPaths::FromVerifiedCatalog(active,{"../fixture.milk"},"../fixture.milk"),"traversal rejected");
    Check(!OriginalPresetPaths::FromVerifiedCatalog(active,{"fixture.milk:stream"},"fixture.milk:stream"),"alternate stream rejected");
    Check(!OriginalPresetPaths::FromVerifiedCatalog(active,{"https://example.invalid/fixture.milk"},"https://example.invalid/fixture.milk"),"URL rejected");
    {std::ofstream out(file,std::ios::binary|std::ios::trunc);out<<std::string(131073,'x');}
    Check(!OriginalPresetPaths::FromVerifiedCatalog(active,{"fixture.milk"},"fixture.milk"),"oversized preset rejected");
    fs::remove_all(root);std::cout<<"PORTABLE_PROJECTM_PINNED_ABI_AND_CONTRACT_PASS no graphics context\n";return 0;
  }catch(const std::exception& e){std::cerr<<e.what()<<'\n';return 1;}
}
