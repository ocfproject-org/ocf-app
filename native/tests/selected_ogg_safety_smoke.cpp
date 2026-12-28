// SPDX-License-Identifier: Apache-2.0
#include "../engine.h"
#include "../audio_file.hpp"
#include <atomic>
#include <chrono>
#include <cstdlib>
#include <thread>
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
static int in_flight_cancel(const fs::path& root, const std::string& codec) {
  using namespace std::chrono;
  const auto source=root/("long-"+codec+".ogg");
  const auto output=root/("cancel-"+codec+".wav");
  const auto marker=root/("cancel-"+codec+".marker");
  auto original=read(source);
  if(original.empty()) return fail("missing long synthetic fixture");
  fs::remove(output); fs::remove(marker);
  std::atomic<bool> done{false};
  int rc=0;
  std::thread decode([&]{
    rc=ocf_normalize_selected_audio_v2(source.u8string().c_str(),
        output.u8string().c_str(),1,marker.u8string().c_str());
    done.store(true);
  });
  const auto deadline=steady_clock::now()+seconds(10);
  while(!done.load() && !fs::exists(output) && steady_clock::now()<deadline)
    std::this_thread::sleep_for(milliseconds(1));
  const bool observed=fs::exists(output)&&!done.load();
  std::ofstream(marker).put('x');
  const auto requested=steady_clock::now();
  while(!done.load() && steady_clock::now()<requested+seconds(5))
    std::this_thread::sleep_for(milliseconds(1));
  if(!done.load()) {
    std::cerr<<"Cancellation did not complete in 5 seconds"<<std::endl;
    std::exit(1); // terminate standalone proof only, never leave a worker running.
  }
  decode.join();
  const auto elapsed=duration_cast<milliseconds>(steady_clock::now()-requested).count();
  const auto bytes=fs::exists(output)?fs::file_size(output):0;
  fs::remove(output); fs::remove(marker);
  if(!observed || rc!=MA_CANCELLED || !bytes || bytes>=600ULL*48000*2*4 ||
      read(source)!=original) return fail("in-flight cancel/source preservation failed: "+codec);
  std::cout<<"Portable "<<codec<<": actual writer-start cancellation in "<<elapsed
           <<" ms; private partial output removed and source unchanged\n";
  return 0;
}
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
      if(codec=="vorbis")for(const std::string kind :
          {"zero-dim","large-dim","zero-entries","large-entries","large-comments"}){
        const auto invalid=root/(kind+"-vorbis.ogg");
        const auto before=read(invalid);
        if(before.empty())return fail("missing structure-valid malformed fixture");
        fs::remove(output);
        rc=ocf_normalize_selected_audio(invalid.u8string().c_str(),output.u8string().c_str(),1);
        if(rc!=MA_INVALID_FILE||fs::exists(output)||read(invalid)!=before)return fail("Vorbis setup guard failed: "+kind);
      }
      fs::remove(unicode);
      if(in_flight_cancel(root,codec))return 1;
      std::cout<<"Portable "<<codec<<": mono rate, Unicode, cancellation, corruption, truncation, chaining, multichannel and source retention passed\n";
    }
  } catch(const std::exception& e) { return fail(e.what()); }
  return 0;
}
