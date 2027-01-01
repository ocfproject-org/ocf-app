// SPDX-License-Identifier: Apache-2.0
#include "labs_projectm_portable.hpp"
#include "labs_milkdrop_original_compat.h"
#include "labs_projectm_presets.h"

#include <algorithm>
#include <cmath>
#include <exception>
#include <fstream>
#include <system_error>

namespace ocf::labs {
namespace fs = std::filesystem;

std::optional<TextureExtent> TextureExtent::Fit(int64_t w, int64_t h) {
  if (w <= 0 || h <= 0 || w > 1080 || h > 1080) return std::nullopt;
  const auto maximum = std::max({int64_t{480}, w, h});
  return TextureExtent{static_cast<uint32_t>(std::max<int64_t>(1, w * 480 / maximum)),
                       static_cast<uint32_t>(std::max<int64_t>(1, h * 480 / maximum))};
}
bool TextureExtent::Valid() const noexcept {
  return width > 0 && height > 0 && width <= 480 && height <= 480;
}
bool ValidStereoInput(const float* samples, size_t count) noexcept {
  if (count > kPortablePcmSamples || count % 2 != 0 || (count && !samples)) return false;
  for (size_t i=0; i<count; ++i) if (!std::isfinite(samples[i])) return false;
  return true;
}

namespace {
bool CanonicalType(const fs::path& path, fs::file_type type) {
  std::error_code error;
  if (fs::symlink_status(path,error).type()!=type || error) return false;
  const auto canonical=fs::canonical(path,error);
  return !error && canonical == path;
}
}
std::optional<OriginalPresetPaths> OriginalPresetPaths::FromVerifiedCatalog(
    const fs::path& active_pack, const std::vector<std::string>& names,
    std::string_view name) {
  try {
    // Do not accept URL, path fragment, drive, alternate data stream, or
    // path traversal. Case-sensitive exact catalog identity is intentional.
    if (names.size()>552 || name.empty() || name.size()>4096 ||
        name.find_first_of("/\\:")!=std::string_view::npos ||
        std::any_of(name.begin(),name.end(),[](char c){return static_cast<unsigned char>(c)<32;})) return std::nullopt;
    if (std::count(names.begin(),names.end(),std::string(name))!=1 ||
        !active_pack.is_absolute() || active_pack.filename()!=".milkdrop-active-v1" ||
        !CanonicalType(active_pack,fs::file_type::directory)) return std::nullopt;
    const auto filename=fs::u8path(name.begin(),name.end());
    if (filename.has_parent_path() || filename.extension()!=".milk" || filename.filename()!=filename) return std::nullopt;
    const auto presets=active_pack/"Milkdrop-Original", textures=active_pack/"textures";
    const auto file=presets/filename;
    if (!CanonicalType(presets,fs::file_type::directory) ||
        !CanonicalType(textures,fs::file_type::directory) ||
        !CanonicalType(file,fs::file_type::regular)) return std::nullopt;
    std::error_code error;
    const auto bytes=fs::file_size(file,error);
    if (error || bytes==0 || bytes>milkdrop_original::kMaxPresetBytes) return std::nullopt;
    return OriginalPresetPaths(file,textures);
  } catch (...) { return std::nullopt; }
}

PortableProjectM::~PortableProjectM() {
  // A GL handle must die on its current-context owner. A caller violating
  // this invariant must not silently destroy it on another thread.
  if (engine_ && !OnOwner()) std::terminate();
  Close();
}
bool PortableProjectM::PinnedRuntimeVersion() noexcept {
  int major=0, minor=0, patch=0;
  projectm_get_version_components(&major,&minor,&patch);
  return major==4 && minor==1 && patch==8;
}
bool PortableProjectM::Open(TextureExtent extent,std::string_view initial) noexcept {
  if (!OnOwner() || engine_ || !extent.Valid() || !presetData(initial) || !PinnedRuntimeVersion()) return false;
  try {
    engine_=projectm_create();
    if (!engine_) return false;
    projectm_set_fps(engine_,30);
    projectm_set_preset_locked(engine_,true);
    projectm_set_hard_cut_enabled(engine_,false);
    projectm_set_soft_cut_duration(engine_,kPresetTransitionSeconds);
    projectm_set_window_size(engine_,extent.width,extent.height);
    projectm_set_preset_switch_failed_event_callback(engine_,[](const char*,const char*,void* state){static_cast<PortableProjectM*>(state)->failed_preset_=true;},this);
    if (SetPreset(initial,false)) return true;
  } catch (...) {}
  Close();return false;
}
bool PortableProjectM::SetPreset(std::string_view id,bool animate) noexcept {
  const char* data=presetData(id);
  if (!OnOwner() || !engine_ || !data) return false;
  try { ResetFailure(); projectm_load_preset_data(engine_,data,animate); const bool ok=!failed_preset_;ResetFailure();return ok; }
  catch (...) { ResetFailure();return false; }
}
void PortableProjectM::Textures(const std::string& path) {
  const char* roots[]={path.c_str()};
  projectm_set_texture_search_paths(engine_,roots,path.empty()?0:1);
}
bool PortableProjectM::SetOriginal(const OriginalPresetPaths& preset,bool animate) noexcept {
  if (!OnOwner() || !engine_) return false;
  bool changed=false;
  try {
    // Recheck internal entry paths at time of use. The platform verified pack
    // owns a stable catalog and is responsible for atomic cache lifecycle.
    if (!CanonicalType(preset.file(),fs::file_type::regular) ||
        !CanonicalType(preset.textures(),fs::file_type::directory)) return false;
    const auto path=preset.file().u8string(), textures=preset.textures().u8string();
    changed=textures_!=textures;
    if(changed) Textures(textures);
    ResetFailure(); projectm_load_preset_file(engine_,path.c_str(),animate);
    if (failed_preset_) {
      // Same narrow compatibility repair as Android/Linux, never write source.
      // Open using std::filesystem::path, not ANSI narrow file APIs on Windows.
      std::ifstream input(preset.file(),std::ios::binary);
      std::string source(milkdrop_original::kMaxPresetBytes+1,'\0');
      input.read(source.data(),static_cast<std::streamsize>(source.size()));
      std::optional<std::string> fixed;
      if(!input.bad() && input.eof() && input.gcount()>0 && static_cast<size_t>(input.gcount())<=milkdrop_original::kMaxPresetBytes){
        source.resize(static_cast<size_t>(input.gcount()));
        fixed=milkdrop_original::restoreEquationContinuations(source);
      }
      if(fixed){ResetFailure();projectm_load_preset_data(engine_,fixed->c_str(),animate);}
    }
    const bool ok=!failed_preset_;ResetFailure();
    if(ok){textures_=textures;return true;}
  } catch (...) {ResetFailure();}
  if(changed) {try{Textures(textures_);}catch(...){}}
  return false;
}
bool PortableProjectM::Render(const float* samples,size_t count) noexcept {
  if (!OnOwner() || !engine_ || !ValidStereoInput(samples,count)) return false;
  try {
    if(count)projectm_pcm_add_float(engine_,samples,static_cast<unsigned>(count/2),PROJECTM_STEREO);
    projectm_opengl_render_frame(engine_);
    return !failed_preset_;
  } catch (...) {return false;}
}
bool PortableProjectM::Close() noexcept {
  if(!OnOwner())return false;
  if(engine_){projectm_destroy(engine_);engine_=nullptr;}
  ResetFailure();textures_.clear();return true;
}
bool CopyReadback(TextureExtent extent,const std::vector<uint8_t>& raw,std::vector<uint8_t>& rgba) {
  if(!extent.Valid() || raw.size()!=size_t(extent.width)*extent.height*4 || &raw==&rgba)return false;
  const size_t stride=size_t(extent.width)*4;
  rgba.resize(raw.size());
  for(uint32_t y=0;y<extent.height;++y)std::copy_n(raw.data()+size_t(extent.height-y-1)*stride,stride,rgba.data()+size_t(y)*stride);
  for(size_t i=3;i<rgba.size();i+=4)rgba[i]=255;
  return true;
}
}  // namespace ocf::labs
