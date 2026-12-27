// SPDX-License-Identifier: Apache-2.0
#include "../engine.h"
#include <cstdint>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <vector>
namespace fs = std::filesystem;
using Bytes = std::vector<unsigned char>;
static Bytes read(const fs::path& p) {
  std::ifstream f(p, std::ios::binary);
  return Bytes(std::istreambuf_iterator<char>(f), {});
}
static uint32_t le(const unsigned char* p) {
  return uint32_t(p[0]) | (uint32_t(p[1])<<8) | (uint32_t(p[2])<<16) | (uint32_t(p[3])<<24);
}
static int fail(const std::string& s) { std::cerr << s << '\n'; return 1; }
int main(int argc, char** argv) {
  if(argc!=2 || ocf_selected_ogg_capability()!=1) return fail("portable codec must be enabled in qualification binary");
  const auto root=fs::u8path(argv[1]);
  try {
    for(const std::string codec : {"vorbis","opus"}) {
      const auto source=root / ("mono-"+codec+".ogg");
      const auto unicode=root / fs::u8path(u8"audio-画-é.ogg");
      const auto output=root / fs::u8path(u8"audio-画-é.wav");
      fs::copy_file(source,unicode,fs::copy_options::overwrite_existing);
      const auto original=read(source);
      auto rc=ocf_normalize_selected_audio(unicode.u8string().c_str(),output.u8string().c_str(),1);
      if(rc || read(unicode)!=original || read(source)!=original) return fail("Unicode path / source preservation failed");
      const auto wav=read(output);
      bool mono=false, exact=false;
      const unsigned hz=codec=="vorbis"?44100:48000;
      for(size_t i=12;i+8<=wav.size();) {
        const auto size=le(wav.data()+i+4);
        if(size>wav.size()-i-8) return fail("bad WAV chunk");
        if(!std::memcmp(wav.data()+i,"fmt ",4) && size>=16)
          mono=wav[i+10]==1 && le(wav.data()+i+12)==hz && wav[i+22]==32;
        if(!std::memcmp(wav.data()+i,"data",4)) exact=size==hz*2u*4u;
        i+=8+size+(size%2);
      }
      if(!mono || !exact) return fail("mono native rate or duration changed");
      fs::remove(output);
      const auto marker=root/"cancel.marker";
      std::ofstream(marker).put('x');
      rc=ocf_normalize_selected_audio_v2(unicode.u8string().c_str(),output.u8string().c_str(),1,marker.u8string().c_str());
      fs::remove(marker);
      if(!rc || fs::exists(output) || read(unicode)!=original) return fail("cancel marker or source failed");
      for(const std::string kind : {"bad","cut","chain","surround"}) {
        const auto invalid=root/(kind+"-"+codec+".ogg");
        const auto before=read(invalid);
        if(before.empty()) return fail("missing fixture");
        fs::remove(output);
        rc=ocf_normalize_selected_audio(invalid.u8string().c_str(),output.u8string().c_str(),1);
        if(!rc || fs::exists(output) || read(invalid)!=before) return fail("malformed or unsupported file accepted: "+kind+"-"+codec);
      }
      fs::remove(unicode);
      std::cout<<"Portable "<<codec<<": mono rate, Unicode, cancellation, corruption, truncation, chaining, multichannel and source retention passed\n";
    }
  } catch(const std::exception& e) { return fail(e.what()); }
  return 0;
}
