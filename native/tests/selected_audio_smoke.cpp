// SPDX-License-Identifier: Apache-2.0
#include "../engine.h"
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <fstream>
#include <iostream>
#include <string>
#include <vector>

// Real platform decoders, synthetic nonmusical stereo test signal only.
static constexpr unsigned rate=48000;
static double reference(int frame, int channel) {
  constexpr double pi=3.14159265358979323846;
  return std::round((channel==0?9000:6000) *
      std::sin(2*pi*(channel==0?511:743)*frame/rate+(channel==0?0:.8)))/32768.0;
}
static uint32_t le(const unsigned char* p) {
  return uint32_t(p[0]) | (uint32_t(p[1])<<8) | (uint32_t(p[2])<<16) | (uint32_t(p[3])<<24);
}
static int error(const char* message) { std::cerr<<message<<"\n"; return 1; }
int main(int argc,char** argv) {
  if (argc!=5) return error("usage: smoke source wav excerpt required|optional");
  const std::string source(argv[1]);
  const bool ogg=source.size()>4 && source.substr(source.size()-4)==".ogg";
  const auto status=ocf_normalize_selected_audio(argv[1],argv[2],ogg?1:0);
  if (status) {
    if (std::string(argv[4])=="optional") {
      std::cout<<"Optional OS codec unavailable, status "<<status<<"\n"; return 0;
    }
    std::cerr<<"Decode status "<<status<<"\n"; return 1;
  }
  const auto seconds=ocf_inspect_file(argv[2]);
  std::cout<<"Decoded seconds "<<seconds<<"\n";
  if (std::abs(seconds-2.0)>.065) return error("decoded duration differs");
  if (ocf_extract_clip(argv[2],argv[3],.5,1)) return error("actual engine seek failed");
  std::ifstream f(argv[3],std::ios::binary);
  std::vector<unsigned char> bytes((std::istreambuf_iterator<char>(f)),{});
  if (bytes.size()<44 || std::memcmp(bytes.data(),"RIFF",4)!=0) return error("not a WAV");
  int payload=-1;
  for (size_t i=12;i+8<=bytes.size();) {
    const auto size=le(bytes.data()+i+4);
    if (size>bytes.size()-(i+8)) return error("bad WAV chunk");
    if (std::memcmp(bytes.data()+i,"fmt ",4)==0) {
      if (size<16 || bytes[i+10]!=2 || le(bytes.data()+i+12)!=rate ||
          bytes[i+22]!=32) return error("stereo rate/format changed");
    }
    if (std::memcmp(bytes.data()+i,"data",4)==0) {
      if (size!=(rate/2)*8) return error("inexact extracted length");
      payload=static_cast<int>(i+8);break;
    }
    i+=8+size+(size%2);
  }
  if (payload<0) return error("missing PCM");
  std::vector<float> data(rate);
  std::memcpy(data.data(),bytes.data()+payload,data.size()*sizeof(float));
  // Codec priming can yield a common timing offset, but both channels must
  // retain independent phase/frequency at that same offset; no downmix/swap.
  double best=-1;
  for (int skip=-2048;skip<=2048;++skip) {
    double dot[2]={}, ref2[2]={}, actual2[2]={};
    for (unsigned i=128;i<rate/2-128;i+=32) {
      for (int c=0;c<2;++c) {
        const double expected=reference(static_cast<int>(rate/2+i)+skip,c);
        const double actual=data[i*2+c];
        if (!std::isfinite(actual)) return error("nonfinite PCM");
        dot[c]+=expected*actual; ref2[c]+=expected*expected; actual2[c]+=actual*actual;
      }
    }
    if (actual2[0] && actual2[1])
      best=std::max(best,std::min(dot[0]/std::sqrt(ref2[0]*actual2[0]),
                                 dot[1]/std::sqrt(ref2[1]*actual2[1])));
  }
  std::cout<<"Best shared-delay stereo correlation "<<best<<"\n";
  return best>.94 ? 0 : error("stereo timing / channel identity not preserved");
}
