// SPDX-License-Identifier: Apache-2.0
// Decode selected compressed audio to bounded native-rate interleaved float WAV.
// The caller supplies a new app-owned destination and removes it on failure.
#include "engine.h"
#include "audio_file.hpp"
#include <array>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstring>
#include <limits>
#include <filesystem>
#include <memory>
#include <string>
#include <string_view>
#include <vector>
#if defined(OCF_SELECTED_OGG_CODECS)
#include <cstdio>
#include <climits>
#include <ogg/ogg.h>
#define OV_EXCLUDE_STATIC_CALLBACKS
#include <vorbis/vorbisfile.h>
#include <opusfile.h>
#endif

namespace {
int64_t available_bytes(const char* destination) {
  if(!destination||!*destination)return -1;
  std::error_code error;
  auto parent=std::filesystem::u8path(destination).parent_path();
  if(parent.empty())parent=std::filesystem::path(".");
  const auto space=std::filesystem::space(parent,error);
  if(error || space.available>static_cast<uintmax_t>(INT64_MAX))return -1;
  return static_cast<int64_t>(space.available);
}
bool can_fit(const char* destination,uint64_t bytes) {
  const auto available=available_bytes(destination);
  return available<0 || static_cast<uint64_t>(available)>=bytes;
}
class DecodeControl {
 public:
  explicit DecodeControl(const char* path) : path_(path && *path ? std::filesystem::u8path(path) : std::filesystem::path{}) {}
  bool cancelled() {
    if (path_.empty()) return false;
    auto now = std::chrono::steady_clock::now();
    if (now < next_) return cancelled_;
    next_ = now + std::chrono::milliseconds(100);
    std::error_code error;
    cancelled_ = cancelled_ || std::filesystem::exists(path_, error) || bool(error);
    return cancelled_;
  }
 private:
  std::filesystem::path path_;
  std::chrono::steady_clock::time_point next_{};
  bool cancelled_ = false;
};
class Writer {
 public:
  ~Writer() { if (ready_) ma_encoder_uninit(&encoder_); }
  bool open(const char* path, unsigned channels, unsigned rate) {
    if (ready_ || channels < 1 || channels > 2 || rate < 8000 || rate > 384000) return false;
    auto config = ma_encoder_config_init(ma_encoding_format_wav, ma_format_f32, channels, rate);
    path_=path;
    const auto result=ocf::open_encoder(path, &config, &encoder_);
    ready_ = result == MA_SUCCESS;
    if(!ready_)error_=result==MA_NO_SPACE||!can_fit(path,65536)?MA_NO_SPACE:MA_IO_ERROR;
    channels_ = channels;
    return ready_;
  }
  bool append(const float* samples, ma_uint64 frames) {
    // Leave room for RIFF headers and do not permit integer wrap or a silently
    // truncated file. Float PCM preserves channels and up to 24-bit precision.
    constexpr ma_uint64 max_data = 0xffffffffULL - 65536;
    if (!ready_ || frames > (max_data / (4 * channels_)) - frames_) return false;
    for (ma_uint64 i=0; i<frames*channels_; ++i)
      if (!std::isfinite(samples[i])) return false;
    // Platform codecs often deliver 1024-frame AAC packets. Accumulate
    // bounded PCM batches rather than issuing a separate encoder write per
    // compressed packet. A successful finish explicitly flushes the tail.
    const auto count=frames*channels_;
    for(ma_uint64 i=0;i<count;) {
      const auto n=std::min<ma_uint64>(count-i, pending_.size()-pending_count_);
      std::memcpy(pending_.data()+pending_count_,samples+i,n*sizeof(float));
      pending_count_+=n;i+=n;
      if(pending_count_==pending_.size() && !flush())return false;
    }
    frames_ += frames;
    return true;
  }
  ma_uint64 frames() const { return frames_; }
  bool finish() {return ready_&&flush();}
  ma_result error() const {return error_;}
 private:
  bool flush() {
    if(!pending_count_)return true;
    ma_uint64 written=0;
    const auto frames=pending_count_/channels_;
    const auto result=ma_encoder_write_pcm_frames(&encoder_,pending_.data(),frames,&written);
    if(result!=MA_SUCCESS||written!=frames){error_=result==MA_NO_SPACE||!can_fit(path_.c_str(),65536)?MA_NO_SPACE:MA_IO_ERROR;return false;}
    pending_count_=0;return true;
  }
  std::string path_;
  ma_result error_=MA_IO_ERROR;
  std::array<float,65536> pending_{};
  std::size_t pending_count_=0;

  ma_encoder encoder_{};
  ma_uint64 frames_ = 0;
  unsigned channels_ = 0;
  bool ready_ = false;
};
}  // namespace

#if defined(OCF_SELECTED_OGG_CODECS)
namespace {
// The selected input is a private snapshot. No provider URL, filesystem
// resolver, external reference, network callbacks or decoder installation.
class LocalOggInput {
 public:
  LocalOggInput(const char* path, DecodeControl& control)
      : control_(control), started_(std::chrono::steady_clock::now()) {
    auto filePath = std::filesystem::u8path(path);
    std::error_code error;
    if (!std::filesystem::is_regular_file(std::filesystem::symlink_status(filePath, error)) || error) return;
    size_ = std::filesystem::file_size(filePath, error);
    if (error || !size_ || size_ > 4ULL*1024*1024*1024) return;
#if defined(_WIN32)
    file_ = _wfopen(filePath.c_str(), L"rb");
#else
    file_ = std::fopen(path, "rb");
#endif
  }
  ~LocalOggInput() { if (file_) std::fclose(file_); }
  LocalOggInput(const LocalOggInput&) = delete;
  LocalOggInput& operator=(const LocalOggInput&) = delete;
  int status() {
    if (control_.cancelled()) return MA_CANCELLED;
    if (!file_ || failed_ || std::chrono::steady_clock::now()-started_ >= std::chrono::hours(2))
      return MA_INVALID_FILE;
    return MA_SUCCESS;
  }
  uint64_t size() const { return size_; }
  size_t read(void* data, size_t item, size_t count) {
    if (status() != MA_SUCCESS || !item || !count) return 0;
    // Neither library requires arbitrary allocations or unbounded reads.
    if (item > 1024*1024 || count > (1024*1024)/item) {
      failed_ = true;
      return 0;
    }
    auto n = std::fread(data, item, count, file_);
    if (std::ferror(file_)) failed_ = true;
    return n;
  }
  int seek(int64_t offset, int whence) {
    if (status() != MA_SUCCESS || (whence != SEEK_SET && whence != SEEK_CUR && whence != SEEK_END)) return -1;
#if defined(_WIN32)
    int result = _fseeki64(file_, offset, whence);
#else
    int result = fseeko(file_, static_cast<off_t>(offset), whence);
#endif
    if (result) failed_ = true;
    return result;
  }
  int64_t tell() {
    if (status() != MA_SUCCESS) return -1;
#if defined(_WIN32)
    auto result = _ftelli64(file_);
#else
    auto result = ftello(file_);
#endif
    if (result < 0) failed_ = true;
    return result;
  }
 private:
  DecodeControl& control_;
  std::chrono::steady_clock::time_point started_;
  std::FILE* file_ = nullptr;
  uint64_t size_ = 0;
  bool failed_ = false;
};

int input_error(LocalOggInput& input, int fallback = MA_INVALID_FILE) {
  const auto status = input.status();
  return status == MA_SUCCESS ? fallback : status;
}

enum class OggCodec { unknown, vorbis, opus };

// Inspect the setup-codebook prefix before libvorbis allocates decoder data.
// This deliberately admits ordinary mono/stereo sources, not arbitrary
// high-dimensional/custom codebooks. It bounds aggregate resource use and
// rejects the zero-dimension path in upstream issue #124 before synthesis.
class VorbisBits {
 public:
  VorbisBits(const unsigned char* p,size_t bytes):p_(p),bits_(bytes*8){}
  bool read(unsigned n,uint32_t& result) {
    if(n>32 || n>bits_-at_)return false;
    result=0;
    for(unsigned i=0;i<n;++i,++at_)
      result|=uint32_t((p_[at_/8]>>(at_%8))&1u)<<i;
    return true;
  }
  bool skip(size_t n){if(n>bits_-at_)return false;at_+=n;return true;}
 private:
  const unsigned char* p_;
  size_t bits_,at_=0;
};
uint32_t vorbis_u32(const unsigned char* p) {
  return uint32_t(p[0])|(uint32_t(p[1])<<8)|(uint32_t(p[2])<<16)|(uint32_t(p[3])<<24);
}
unsigned vorbis_ilog(uint32_t value){unsigned n=0;while(value){++n;value>>=1;}return n;}
uint32_t vorbis_lookup1_values(uint32_t entries,uint32_t dim) {
  // Integer root without float rounding or power overflow.
  uint32_t lo=1,hi=entries,best=1;
  while(lo<=hi){
    uint32_t mid=lo+(hi-lo)/2,power=1;
    bool fits=true;
    for(uint32_t i=0;i<dim;++i){
      if(mid>entries/power){fits=false;break;}
      power*=mid;
    }
    if(fits){best=mid;lo=mid+1;}else{hi=mid-1;}
  }
  return best;
}
bool valid_vorbis_ident(const ogg_packet& packet) {
  if(packet.bytes!=30||packet.packet[0]!=1||std::memcmp(packet.packet+1,"vorbis",6))return false;
  const auto* p=packet.packet;
  const uint32_t rate=vorbis_u32(p+12);
  const unsigned shortBlock=p[28]&15u,longBlock=p[28]>>4;
  return vorbis_u32(p+7)==0 && p[11]>=1 && p[11]<=2 &&
         rate>=8000&&rate<=384000&&shortBlock>=6&&shortBlock<=longBlock&&
         longBlock<=13&&p[29]==1;
}
bool valid_vorbis_comments(const ogg_packet& packet) {
  if(packet.bytes<16||packet.bytes>4*1024*1024||
     packet.packet[0]!=3||std::memcmp(packet.packet+1,"vorbis",6))return false;
  const auto* p=packet.packet;
  size_t at=7,end=static_cast<size_t>(packet.bytes);
  auto skip_field=[&](){
    if(end-at<4)return false;
    const auto n=vorbis_u32(p+at);at+=4;
    if(n>1024*1024||n>end-at)return false;
    at+=n;return true;
  };
  if(!skip_field()||end-at<4)return false;
  const auto count=vorbis_u32(p+at);at+=4;
  if(count>4096)return false;
  for(uint32_t i=0;i<count;++i)if(!skip_field())return false;
  return end-at==1&&p[at]==1;
}
bool valid_vorbis_setup(const ogg_packet& packet) {
  if(packet.bytes<9||packet.bytes>2*1024*1024||
     packet.packet[0]!=5||std::memcmp(packet.packet+1,"vorbis",6))return false;
  VorbisBits bits(packet.packet+7,static_cast<size_t>(packet.bytes)-7);
  uint32_t count=0;
  if(!bits.read(8,count))return false;
  ++count;
  uint64_t allEntries=0,allMappedValues=0;
  for(uint32_t book=0;book<count;++book){
    uint32_t magic=0,dim=0,entries=0,ordered=0;
    if(!bits.read(24,magic)||magic!=0x564342||!bits.read(16,dim)||
       !bits.read(24,entries)||!bits.read(1,ordered))return false;
    if(!dim||dim>127||!entries||entries>65536||uint64_t(dim)*entries>1048576)return false;
    allEntries+=entries;allMappedValues+=uint64_t(dim)*entries;
    if(allEntries>262144||allMappedValues>4194304)return false;
    if(ordered){
      uint32_t length=0,current=0;
      if(!bits.read(5,length))return false;
      ++length;
      while(current<entries){
        uint32_t n=0;
        if(length>32||!bits.read(vorbis_ilog(entries-current),n)||n>entries-current)return false;
        current+=n;++length;
      }
    }else{
      uint32_t sparse=0,used=0;
      if(!bits.read(1,sparse))return false;
      for(uint32_t i=0;i<entries;++i){
        uint32_t present=1;
        if(sparse&&!bits.read(1,present))return false;
        if(present){if(!bits.skip(5))return false;++used;}
      }
      if(!used)return false;
    }
    uint32_t lookup=0;
    if(!bits.read(4,lookup)||lookup>2)return false;
    if(lookup){
      uint32_t width=0;
      if(!bits.skip(64)||!bits.read(4,width)||!bits.skip(1))return false;
      ++width;
      const uint32_t values=lookup==1?vorbis_lookup1_values(entries,dim):entries*dim;
      if(!bits.skip(size_t(values)*width))return false;
    }
  }
  // Remaining floor, residue, mapping and mode syntax is still parsed by
  // libvorbis; the prefix preflight is not an independent complete decoder.
  return true;
}

// Native validation supplements the existing Dart Ogg CRC/length guard. Reject
// a chained/multiplexed, holey, truncated, or non-Vorbis/Opus input before any
// decoder or Writer opens. libogg checks page CRC; only one small first-page
// identification packet is ever passed to its stream assembler here.
int validate_ogg(LocalOggInput& input, OggCodec& codec, int64_t& end_granule) {
  if (input.status() != MA_SUCCESS) return input.status();
  ogg_sync_state sync{};
  if (ogg_sync_init(&sync) != 0) return MA_ERROR;
  struct SyncGuard { ogg_sync_state* state; ~SyncGuard(){ogg_sync_clear(state);} } guard{&sync};
  uint64_t bytes = 0, pages = 0, packet_bytes = 0;
  bool continued = false;
  int serial = 0;
  bool ended = false;
  ogg_stream_state headerStream{};
  bool headerStreamReady=false;
  unsigned vorbisHeaders=0;
  struct HeaderGuard { ogg_stream_state* state; bool* ready;
    ~HeaderGuard(){if(*ready)ogg_stream_clear(state);} } headerGuard{&headerStream,&headerStreamReady};
  for (;;) {
    if (input.status() != MA_SUCCESS) return input.status();
    ogg_page page{};
    int got = ogg_sync_pageout(&sync, &page);
    if (got < 0) return MA_INVALID_FILE;
    if (!got) {
      constexpr long chunk = 65536;
      auto data = ogg_sync_buffer(&sync, chunk);
      if (!data) return MA_OUT_OF_MEMORY;
      size_t n = input.read(data, 1, chunk);
      if (input.status() != MA_SUCCESS) return input.status();
      if (!n) break;
      bytes += n;
      if (bytes > input.size() || ogg_sync_wrote(&sync, static_cast<long>(n)) != 0)
        return MA_INVALID_FILE;
      continue;
    }
    if (ended || pages >= 1000000 || ogg_page_version(&page) != 0 ||
        ogg_page_pageno(&page) != static_cast<long>(pages) || (page.header[5] & ~7u))
      return MA_INVALID_FILE;
    // Bound even continued header/comment packets before third-party
    // decoders allocate them. A source with huge metadata is unsupported.
    if ((ogg_page_continued(&page) != 0) != continued || page.header_len < 27 ||
        page.header_len != 27 + page.header[26]) return MA_INVALID_FILE;
    for (unsigned i=0; i<page.header[26]; ++i) {
      packet_bytes += page.header[27+i];
      if (packet_bytes > 16ULL*1024*1024) return MA_OUT_OF_RANGE;
      continued = page.header[27+i] == 255;
      if (!continued) packet_bytes = 0;
    }
    if (ogg_page_eos(&page) && continued) return MA_INVALID_FILE;
    if (!pages) {
      if (!ogg_page_bos(&page) || ogg_page_continued(&page) || ogg_page_eos(&page))
        return MA_INVALID_FILE;
      serial = ogg_page_serialno(&page);
      if (ogg_stream_init(&headerStream, serial) != 0) return MA_ERROR;
      headerStreamReady=true;
      ogg_packet packet{};
      if (ogg_stream_pagein(&headerStream, &page) != 0 || ogg_stream_packetout(&headerStream, &packet) != 1)
        return MA_INVALID_FILE;
      if (valid_vorbis_ident(packet)){
        codec = OggCodec::vorbis;
        vorbisHeaders=1;
        ogg_packet extra{};
        if(ogg_stream_packetout(&headerStream,&extra)!=0)return MA_INVALID_FILE;
      }
      // Mono/stereo normal Opus mapping family 0 only, as the existing
      // importer does not downmix multichannel or ambisonic streams.
      else if (packet.bytes == 19 && !std::memcmp(packet.packet,"OpusHead",8)
               && packet.packet[9] >= 1 && packet.packet[9] <= 2 && packet.packet[18] == 0)
        codec = OggCodec::opus;
      else return MA_FORMAT_NOT_SUPPORTED;
    } else if (ogg_page_bos(&page) || ogg_page_serialno(&page) != serial) {
      return MA_FORMAT_NOT_SUPPORTED;
    } else if(codec==OggCodec::vorbis && vorbisHeaders<3){
      if(ogg_stream_pagein(&headerStream,&page)!=0)return MA_INVALID_FILE;
      while(vorbisHeaders<3){
        ogg_packet packet{};
        const int got=ogg_stream_packetout(&headerStream,&packet);
        if(got<0)return MA_INVALID_FILE;
        if(!got)break;
        if(vorbisHeaders==1&&!valid_vorbis_comments(packet))return MA_INVALID_FILE;
        if(vorbisHeaders==2&&!valid_vorbis_setup(packet))return MA_INVALID_FILE;
        ++vorbisHeaders;
      }
      if(vorbisHeaders==3){ogg_stream_clear(&headerStream);headerStreamReady=false;}
    }
    ++pages;
    ended = ogg_page_eos(&page) != 0;
    if (ended) end_granule = ogg_page_granulepos(&page);
  }
  // libogg returns zero at an incomplete/trailing capture pattern too.
  // Require exact bytes, consumed buffer, complete end page and sane granule.
  if (bytes != input.size() || sync.fill != sync.returned || !ended ||
      pages < 2 || end_granule <= 0 || (codec==OggCodec::vorbis&&vorbisHeaders!=3) || input.seek(0, SEEK_SET) != 0)
    return input_error(input);
  return MA_SUCCESS;
}

size_t vorbis_read(void* data, size_t size, size_t count, void* context) {
  return static_cast<LocalOggInput*>(context)->read(data, size, count);
}
int vorbis_seek(void* context, ogg_int64_t offset, int whence) {
  return static_cast<LocalOggInput*>(context)->seek(offset, whence);
}
long vorbis_tell(void* context) {
  int64_t pos = static_cast<LocalOggInput*>(context)->tell();
  return pos >= 0 && pos <= LONG_MAX ? static_cast<long>(pos) : -1;
}
int decode_vorbis(LocalOggInput& input, const char* destination, int64_t end_granule) {
  // Vorbisfile's legacy tell callback is C long (32-bit on Windows).
  // Above LONG_MAX use its supported streaming mode, with the already
  // verified complete single logical stream; never truncate a file offset.
  const bool seekable = input.size() <= static_cast<uint64_t>(LONG_MAX);
  const ov_callbacks callbacks{vorbis_read, seekable ? vorbis_seek : nullptr, nullptr,
                               seekable ? vorbis_tell : nullptr};
  OggVorbis_File file{};
  if (ov_open_callbacks(&input, &file, nullptr, 0, callbacks) != 0)
    return input_error(input, MA_FORMAT_NOT_SUPPORTED);
  struct Guard { OggVorbis_File* file; ~Guard(){ov_clear(file);} } guard{&file};
  auto* info = ov_info(&file, -1);
  if (!info || info->channels < 1 || info->channels > 2 || info->rate < 8000 || info->rate > 384000 ||
      (seekable && (!ov_seekable(&file) || ov_streams(&file) != 1)))
    return MA_FORMAT_NOT_SUPPORTED;
  const unsigned channels = info->channels, rate = static_cast<unsigned>(info->rate);
  const auto expected = seekable ? ov_pcm_total(&file, -1) : -1;
  const auto bound = seekable ? expected : end_granule;
  if (bound <= 0) return input_error(input);
  if (static_cast<uint64_t>(bound) > (0xffffffffULL-65536)/(4*channels)) return MA_OUT_OF_RANGE;
  if (!can_fit(destination, static_cast<uint64_t>(bound)*channels*4+65536)) return MA_NO_SPACE;
  Writer writer;
  if (input.status() != MA_SUCCESS) return input.status();
  if (!writer.open(destination, channels, rate)) return writer.error();
  std::array<float,8192> samples{};
  for (;;) {
    if (input.status() != MA_SUCCESS) return input.status();
    float** planar = nullptr;
    int link = -1;
    const long frames = ov_read_float(&file, &planar, static_cast<int>(samples.size()/channels), &link);
    if (input.status() != MA_SUCCESS) return input.status();
    if (frames < 0 || static_cast<size_t>(frames) > samples.size()/channels ||
        (frames && (!planar || link != 0))) return MA_INVALID_FILE;
    if (!frames) break;
    for (unsigned channel = 0; channel < channels; ++channel) {
      if (!planar[channel]) return MA_INVALID_FILE;
      for (long i = 0; i < frames; ++i) samples[static_cast<size_t>(i)*channels+channel] = planar[channel][i];
    }
    if (!writer.append(samples.data(), static_cast<ma_uint64>(frames))) return writer.error();
  }
  // The seekable API gives the exact duration including codec end trim.
  // Streaming uses the complete verified EOS and a nonnegative granule upper
  // bound, since a valid stream may start at a nonzero granule.
  if (!writer.frames() || (seekable && writer.frames() != static_cast<ma_uint64>(expected)) ||
      (!seekable && writer.frames() > static_cast<ma_uint64>(bound))) return MA_INVALID_FILE;
  return writer.finish() ? MA_SUCCESS : writer.error();
}
int opus_read(void* context, unsigned char* data, int bytes) {
  auto& input = *static_cast<LocalOggInput*>(context);
  if (bytes <= 0) return 0;
  auto n = input.read(data, 1, static_cast<size_t>(bytes));
  return input.status() == MA_SUCCESS ? static_cast<int>(n) : -1;
}
int opus_seek(void* context, opus_int64 offset, int whence) {
  return static_cast<LocalOggInput*>(context)->seek(offset, whence);
}
opus_int64 opus_tell(void* context) {
  return static_cast<LocalOggInput*>(context)->tell();
}
int decode_opus(LocalOggInput& input, const char* destination) {
  const OpusFileCallbacks callbacks{opus_read, opus_seek, opus_tell, nullptr};
  int error = 0;
  std::unique_ptr<OggOpusFile, decltype(&op_free)>
      file(op_open_callbacks(&input, &callbacks, nullptr, 0, &error), &op_free);
  if (!file) return input_error(input, MA_FORMAT_NOT_SUPPORTED);
  const auto* head = op_head(file.get(), 0);
  if (!op_seekable(file.get()) || op_link_count(file.get()) != 1 || !head ||
      head->mapping_family != 0 || head->channel_count < 1 || head->channel_count > 2)
    return MA_FORMAT_NOT_SUPPORTED;
  const unsigned channels = head->channel_count;
  // Ogg Opus decoding is natively 48 kHz; keep its decoder clock and codec
  // preskip/end trim, without resampling or artificial restoration.
  constexpr unsigned rate = 48000;
  const auto expected = op_pcm_total(file.get(), -1);
  if (expected <= 0) return input_error(input);
  if (static_cast<uint64_t>(expected) > (0xffffffffULL-65536)/(4*channels)) return MA_OUT_OF_RANGE;
  if (!can_fit(destination, static_cast<uint64_t>(expected)*channels*4+65536)) return MA_NO_SPACE;
  Writer writer;
  if (input.status() != MA_SUCCESS) return input.status();
  if (!writer.open(destination, channels, rate)) return writer.error();
  std::array<float,8192> samples{};
  for (;;) {
    if (input.status() != MA_SUCCESS) return input.status();
    int link = -1;
    int frames = op_read_float(file.get(), samples.data(), static_cast<int>(samples.size()), &link);
    if (input.status() != MA_SUCCESS) return input.status();
    if (frames < 0 || static_cast<size_t>(frames) > samples.size()/channels ||
        (frames && link != 0)) return MA_INVALID_FILE;
    if (!frames) break;
    if (!writer.append(samples.data(), static_cast<ma_uint64>(frames))) return writer.error();
  }
  if (writer.frames() != static_cast<ma_uint64>(expected)) return MA_INVALID_FILE;
  return writer.finish() ? MA_SUCCESS : writer.error();
}
int decode_portable_ogg(const char* source, const char* destination, DecodeControl& control) {
  LocalOggInput input(source, control);
  auto codec = OggCodec::unknown;
  int64_t end_granule = -1;
  const int verified = validate_ogg(input, codec, end_granule);
  if (verified != MA_SUCCESS) return verified;
  if (codec == OggCodec::vorbis) return decode_vorbis(input, destination, end_granule);
  if (codec == OggCodec::opus) return decode_opus(input, destination);
  return MA_FORMAT_NOT_SUPPORTED;
}
} // namespace
#endif

#if defined(__APPLE__)
#include <AudioToolbox/AudioToolbox.h>
#include <CoreFoundation/CoreFoundation.h>
namespace {
int decode(const char* source, const char* destination, bool ogg, DecodeControl& control) {
  if (ogg) return MA_FORMAT_NOT_SUPPORTED;
  auto url = CFURLCreateFromFileSystemRepresentation(nullptr,
      reinterpret_cast<const UInt8*>(source), std::strlen(source), false);
  if (!url) return MA_INVALID_ARGS;
  ExtAudioFileRef file = nullptr;
  auto status = ExtAudioFileOpenURL(url, &file);
  CFRelease(url);
  if (status || !file) return MA_FORMAT_NOT_SUPPORTED;
  struct Guard { ExtAudioFileRef file; ~Guard(){ExtAudioFileDispose(file);} } guard{file};
  AudioStreamBasicDescription input{};
  UInt32 size = sizeof input;
  if (ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileDataFormat, &size, &input))
    return MA_INVALID_FILE;
  switch (input.mFormatID) {
    case kAudioFormatMPEG4AAC:
    case kAudioFormatMPEG4AAC_HE:
    case kAudioFormatMPEG4AAC_HE_V2:
    case kAudioFormatMPEG4AAC_LD:
    case kAudioFormatMPEG4AAC_ELD:
    case kAudioFormatAppleLossless: break;
    default: return MA_FORMAT_NOT_SUPPORTED;
  }
  if (input.mChannelsPerFrame < 1 || input.mChannelsPerFrame > 2 ||
      !std::isfinite(input.mSampleRate) || input.mSampleRate < 8000 ||
      input.mSampleRate > 384000 || std::floor(input.mSampleRate) != input.mSampleRate)
    return MA_FORMAT_NOT_SUPPORTED;
  AudioStreamBasicDescription output{};
  output.mSampleRate = input.mSampleRate;
  output.mFormatID = kAudioFormatLinearPCM;
  output.mFormatFlags = kAudioFormatFlagsNativeFloatPacked;
  output.mBytesPerPacket = output.mBytesPerFrame = sizeof(float)*input.mChannelsPerFrame;
  output.mFramesPerPacket = 1;
  output.mChannelsPerFrame = input.mChannelsPerFrame;
  output.mBitsPerChannel = 32;
  if (ExtAudioFileSetProperty(file, kExtAudioFileProperty_ClientDataFormat, sizeof output, &output))
    return MA_FORMAT_NOT_SUPPORTED;
  SInt64 expected = 0;
  size = sizeof expected;
  if (ExtAudioFileGetProperty(file, kExtAudioFileProperty_FileLengthFrames, &size, &expected) ||
      expected <= 0) return MA_INVALID_FILE;
  if(static_cast<uint64_t>(expected)>(0xffffffffULL-65536)/(4*output.mChannelsPerFrame))return MA_OUT_OF_RANGE;
  if(!can_fit(destination,static_cast<uint64_t>(expected)*output.mChannelsPerFrame*4+65536))return MA_NO_SPACE;
  Writer writer;
  if (!writer.open(destination, output.mChannelsPerFrame, static_cast<unsigned>(output.mSampleRate)))
    return writer.error();
  std::array<float, 8192> data{};
  while (true) {
    if (control.cancelled()) return MA_CANCELLED;
    UInt32 frames = static_cast<UInt32>(data.size()/output.mChannelsPerFrame);
    AudioBufferList buffer{1, {{output.mChannelsPerFrame,
        frames*output.mBytesPerFrame, data.data()}}};
    if (ExtAudioFileRead(file, &frames, &buffer)) return MA_INVALID_FILE;
    if (!frames) break;
    if (frames > data.size()/output.mChannelsPerFrame ||
        !writer.append(data.data(), frames)) return writer.error();
  }
  if(writer.frames()!=static_cast<ma_uint64>(expected))return MA_INVALID_FILE;
  return writer.finish()?MA_SUCCESS:writer.error();
}
} // namespace
#elif defined(__ANDROID__)
#include <media/NdkMediaCodec.h>
#include <media/NdkMediaExtractor.h>
#include <media/NdkMediaFormat.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
namespace {
int decode(const char* source, const char* destination, bool ogg, DecodeControl& control) {
  using Clock = std::chrono::steady_clock;
  const int fd = open(source, O_RDONLY | O_CLOEXEC);
  if (fd < 0) return MA_INVALID_FILE;
  struct Fd { int fd; ~Fd(){close(fd);} } fdGuard{fd};
  struct stat st{};
  if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0) return MA_INVALID_FILE;
  std::unique_ptr<AMediaExtractor, decltype(&AMediaExtractor_delete)>
      demux(AMediaExtractor_new(), &AMediaExtractor_delete);
  if (!demux || AMediaExtractor_setDataSourceFd(demux.get(), fd, 0, st.st_size) != AMEDIA_OK)
    return MA_INVALID_FILE;
  using Format = std::unique_ptr<AMediaFormat, decltype(&AMediaFormat_delete)>;
  Format format(nullptr, &AMediaFormat_delete);
  size_t track = 0;
  std::string_view codecType;
  for (size_t i=0; i<AMediaExtractor_getTrackCount(demux.get()); ++i) {
    Format candidate(AMediaExtractor_getTrackFormat(demux.get(), i), &AMediaFormat_delete);
    const char* mime = nullptr;
    if (!candidate || !AMediaFormat_getString(candidate.get(), "mime", &mime)) return MA_INVALID_FILE;
    if (!mime || std::string_view(mime).substr(0,6) != "audio/") continue;
    if (format) return MA_FORMAT_NOT_SUPPORTED;  // No guessing among audio tracks.
    format = std::move(candidate);
    track = i;
    codecType = mime;
  }
  if (!format || (ogg ? codecType != "audio/vorbis" && codecType != "audio/opus"
      : codecType != "audio/mp4a-latm" && codecType != "audio/alac"))
    return MA_FORMAT_NOT_SUPPORTED;
  int32_t channels = 0, rate = 0;
  if (!AMediaFormat_getInt32(format.get(), "channel-count", &channels) ||
      !AMediaFormat_getInt32(format.get(), "sample-rate", &rate) ||
      channels < 1 || channels > 2 || rate < 8000 || rate > 384000 ||
      AMediaExtractor_selectTrack(demux.get(), track) != AMEDIA_OK) return MA_FORMAT_NOT_SUPPORTED;
  // Do not force resampling or downmixing; handle the actual PCM encoding.
  std::unique_ptr<AMediaCodec, decltype(&AMediaCodec_delete)> codec(
      AMediaCodec_createDecoderByType(codecType.data()), &AMediaCodec_delete);
  if (!codec || AMediaCodec_configure(codec.get(), format.get(), nullptr, nullptr, 0) != AMEDIA_OK ||
      AMediaCodec_start(codec.get()) != AMEDIA_OK) return MA_FORMAT_NOT_SUPPORTED;
  struct Stop { AMediaCodec* codec; ~Stop(){AMediaCodec_stop(codec);} } stop{codec.get()};
  int64_t durationUs = 0;
  AMediaFormat_getInt64(format.get(), "durationUs", &durationUs);
  const double expectedFrames = durationUs > 0 ? static_cast<double>(durationUs)*rate/1e6 : 0;
  if (expectedFrames > (0xffffffffULL-65536)/(4*channels)) return MA_OUT_OF_RANGE;
  if(expectedFrames>0 && !can_fit(destination,static_cast<uint64_t>(std::ceil(expectedFrames))*4*channels+65536))return MA_NO_SPACE;
  Writer writer;
  bool formatReady = false, inputDone = false, firstPacket = true;
  // AAC MP4 edit lists can expose a legitimate negative first packet time
  // for codec priming. NDK input timestamps are unsigned. Shift the entire
  // input clock by one common offset and discard only PCM presented before
  // the original time zero, instead of rejecting common M4A recordings.
  int64_t timestampShiftUs = 0;
  ma_uint64 decodedAfterPriming = 0;
  const auto targetFrames = expectedFrames > 0
      ? static_cast<ma_uint64>(std::llround(expectedFrames)) : 0;
  int32_t encoding = 2;
  auto progress = Clock::now();
  const auto started = progress;
  while (Clock::now()-progress < std::chrono::seconds(20) &&
         Clock::now()-started < std::chrono::hours(2)) {
    if (control.cancelled()) return MA_CANCELLED;
    if (!inputDone) {
      const auto index = AMediaCodec_dequeueInputBuffer(codec.get(), 10000);
      if (index >= 0) {
        size_t capacity = 0;
        auto data = AMediaCodec_getInputBuffer(codec.get(), index, &capacity);
        if (!data) return MA_INVALID_FILE;
        const auto count = AMediaExtractor_readSampleData(demux.get(), data, capacity);
        if (count < 0) {
          if (AMediaCodec_queueInputBuffer(codec.get(), index, 0, 0, 0,
              AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM) != AMEDIA_OK) return MA_INVALID_FILE;
          inputDone = true;
        } else {
          const auto time = AMediaExtractor_getSampleTime(demux.get());
          if (firstPacket) {
            if (time < -1000000) return MA_INVALID_FILE;
            if (time < 0) timestampShiftUs = -time;
            firstPacket = false;
          }
          if (!count || static_cast<size_t>(count) > capacity ||
              time < -timestampShiftUs || time > 86400LL*1000000 ||
              (AMediaExtractor_getSampleFlags(demux.get()) & 2u) ||
              AMediaCodec_queueInputBuffer(codec.get(), index, 0, count,
                  static_cast<uint64_t>(time+timestampShiftUs), 0) != AMEDIA_OK)
            return MA_INVALID_FILE;
          AMediaExtractor_advance(demux.get());
        }
        progress = Clock::now();
      } else if (index != AMEDIACODEC_INFO_TRY_AGAIN_LATER) return MA_INVALID_FILE;
    }
    AMediaCodecBufferInfo info{};
    const auto index = AMediaCodec_dequeueOutputBuffer(codec.get(), &info, 10000);
    if (index == AMEDIACODEC_INFO_OUTPUT_FORMAT_CHANGED) {
      Format actual(AMediaCodec_getOutputFormat(codec.get()), &AMediaFormat_delete);
      int32_t outputChannels = 0, outputRate = 0, outputEncoding = 2;
      if (!actual || !AMediaFormat_getInt32(actual.get(), "channel-count", &outputChannels) ||
          !AMediaFormat_getInt32(actual.get(), "sample-rate", &outputRate)) return MA_INVALID_FILE;
      AMediaFormat_getInt32(actual.get(), "pcm-encoding", &outputEncoding);
      if (outputChannels != channels || outputRate != rate ||
          (outputEncoding != 2 && outputEncoding != 4 && outputEncoding != 21))
        return MA_FORMAT_NOT_SUPPORTED;
      if (formatReady && encoding != outputEncoding) return MA_FORMAT_NOT_SUPPORTED;
      encoding = outputEncoding;
      if (!formatReady && !writer.open(destination, channels, rate)) return writer.error();
      formatReady = true;
      progress = Clock::now();
    } else if (index >= 0) {
      size_t capacity = 0;
      auto data = AMediaCodec_getOutputBuffer(codec.get(), index, &capacity);
      if (info.size < 0 || info.offset < 0 || static_cast<size_t>(info.offset) > capacity ||
          static_cast<size_t>(info.size) > capacity-static_cast<size_t>(info.offset))
        return MA_INVALID_FILE;
      if (info.size && !(info.flags & AMEDIACODEC_BUFFER_FLAG_CODEC_CONFIG)) {
        if (!data || !formatReady) return MA_INVALID_FILE;
        const auto width = encoding == 2 ? 2u : encoding == 4 ? 4u : 3u;
        const size_t bytes = static_cast<size_t>(info.size);
        if (bytes % (width*channels) || bytes > 16*1024*1024) return MA_INVALID_FILE;
        std::array<float,8192> buffer{};
        auto input = data + info.offset;
        const size_t availableFrames = bytes/(width*channels);
        size_t dropped = 0;
        if (info.presentationTimeUs < timestampShiftUs) {
          if (info.presentationTimeUs < -1000000) return MA_INVALID_FILE;
          dropped = std::min<ma_uint64>(availableFrames,
              static_cast<ma_uint64>(std::llround(
                static_cast<double>(timestampShiftUs-info.presentationTimeUs)*rate/1e6)));
        }
        input += dropped*width*channels;
        const size_t frames = availableFrames-dropped;
        decodedAfterPriming += frames;
        // Device extractors differ on whether duration includes preroll and
        // the final codec packet. Keep the actually decoded PCM clock, not an
        // inferred trim or padded tail, and reject a gross discrepancy.
        if (targetFrames && decodedAfterPriming > targetFrames+4096) return MA_INVALID_FILE;
        for (size_t samples = frames*channels; samples != 0;) {
          size_t n = std::min(samples, buffer.size());
          n -= n % channels;
          for (size_t j=0; j<n; ++j, input+=width) {
            if (encoding == 4) std::memcpy(&buffer[j], input, 4);
            else if (encoding == 2) {
              int16_t pcm; std::memcpy(&pcm, input, 2);
              buffer[j] = pcm/32768.0f;
            } else {
              int32_t pcm = input[0] | (input[1]<<8) | (input[2]<<16);
              if (pcm & 0x800000) pcm -= 0x1000000;
              buffer[j] = pcm/8388608.0f;
            }
          }
          if (!writer.append(buffer.data(), n/channels)) return writer.error();
          samples -= n;
        }
      }
      if (AMediaCodec_releaseOutputBuffer(codec.get(), index, false) != AMEDIA_OK) return MA_INVALID_FILE;
      if (info.flags & AMEDIACODEC_BUFFER_FLAG_END_OF_STREAM)
        return inputDone && writer.frames() && (!expectedFrames || writer.frames()+4096 >= expectedFrames)
            ? (writer.finish()?MA_SUCCESS:writer.error()) : MA_INVALID_FILE;
      progress = Clock::now();
    } else if (index != AMEDIACODEC_INFO_TRY_AGAIN_LATER &&
               index != AMEDIACODEC_INFO_OUTPUT_BUFFERS_CHANGED) return MA_INVALID_FILE;
  }
  return MA_INVALID_FILE;  // No progress or absolute timeout; don't save partial output.
}
} // namespace
#elif defined(_WIN32)
#include <mfapi.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <wrl/client.h>
namespace {
using Microsoft::WRL::ComPtr;
int decode(const char* source, const char* destination, bool ogg, DecodeControl& control) {
  if (ogg) return MA_FORMAT_NOT_SUPPORTED;
  const auto wide = ocf::widen_path(source);
  if (wide.empty()) return MA_INVALID_ARGS;
  const HRESULT init = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  if (FAILED(init) && init != RPC_E_CHANGED_MODE) return MA_FORMAT_NOT_SUPPORTED;
  struct Com { HRESULT init; ~Com(){if(SUCCEEDED(init)) CoUninitialize();} } com{init};
  // Windows N editions may lack Media Foundation. Do not make the whole
  // audio DLL fail to load: resolve the optional OS services only on import.
  struct SystemModule {
    HMODULE handle;
    ~SystemModule(){if(handle) FreeLibrary(handle);}
  } platform{LoadLibraryExW(L"mfplat.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32)},
    readwrite{LoadLibraryExW(L"mfreadwrite.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32)};
  if (!platform.handle || !readwrite.handle) return MA_FORMAT_NOT_SUPPORTED;
  const auto startup = reinterpret_cast<decltype(&MFStartup)>(GetProcAddress(platform.handle,"MFStartup"));
  const auto shutdown = reinterpret_cast<decltype(&MFShutdown)>(GetProcAddress(platform.handle,"MFShutdown"));
  const auto createType = reinterpret_cast<decltype(&MFCreateMediaType)>(GetProcAddress(platform.handle,"MFCreateMediaType"));
  const auto createReader = reinterpret_cast<decltype(&MFCreateSourceReaderFromURL)>(GetProcAddress(readwrite.handle,"MFCreateSourceReaderFromURL"));
  if (!startup || !shutdown || !createType || !createReader ||
      FAILED(startup(MF_VERSION, MFSTARTUP_LITE))) return MA_FORMAT_NOT_SUPPORTED;
  struct MF { decltype(&MFShutdown) shutdown; ~MF(){shutdown();} } mf{shutdown};
  ComPtr<IMFSourceReader> reader;
  if (FAILED(createReader(wide.c_str(), nullptr, &reader)))
    return MA_FORMAT_NOT_SUPPORTED;
  constexpr DWORD stream = MF_SOURCE_READER_FIRST_AUDIO_STREAM;
  if (FAILED(reader->SetStreamSelection(MF_SOURCE_READER_ALL_STREAMS, FALSE)) ||
      FAILED(reader->SetStreamSelection(stream, TRUE))) return MA_INVALID_FILE;
  ComPtr<IMFMediaType> native;
  UINT32 channels = 0, rate = 0;
  GUID subtype{};
  if (FAILED(reader->GetNativeMediaType(stream, 0, &native)) ||
      FAILED(native->GetGUID(MF_MT_SUBTYPE, &subtype)) ||
      FAILED(native->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &channels)) ||
      FAILED(native->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &rate)) ||
      channels < 1 || channels > 2 || rate < 8000 || rate > 384000)
    return MA_FORMAT_NOT_SUPPORTED;
  // AAC is supplied by Media Foundation. ALAC FourCC media subtype may
  // be available with a compatible installed decoder; never install one.
  const GUID alac = {0x63616c61,0,0x0010,{0x80,0,0,0xaa,0,0x38,0x9b,0x71}};
  if (subtype != MFAudioFormat_AAC && subtype != alac) return MA_FORMAT_NOT_SUPPORTED;
  ComPtr<IMFMediaType> output;
  if (FAILED(createType(&output)) ||
      FAILED(output->SetGUID(MF_MT_MAJOR_TYPE, MFMediaType_Audio)) ||
      FAILED(output->SetGUID(MF_MT_SUBTYPE, MFAudioFormat_Float)) ||
      FAILED(reader->SetCurrentMediaType(stream, nullptr, output.Get()))) return MA_FORMAT_NOT_SUPPORTED;
  ComPtr<IMFMediaType> actual;
  UINT32 actualChannels = 0, actualRate = 0, bits = 0;
  if (FAILED(reader->GetCurrentMediaType(stream, &actual)) ||
      FAILED(actual->GetGUID(MF_MT_SUBTYPE, &subtype)) || subtype != MFAudioFormat_Float ||
      FAILED(actual->GetUINT32(MF_MT_AUDIO_NUM_CHANNELS, &actualChannels)) ||
      FAILED(actual->GetUINT32(MF_MT_AUDIO_SAMPLES_PER_SECOND, &actualRate)) ||
      FAILED(actual->GetUINT32(MF_MT_AUDIO_BITS_PER_SAMPLE, &bits)) ||
      actualChannels != channels || actualRate != rate || bits != 32) return MA_FORMAT_NOT_SUPPORTED;
  Writer writer;
  if (!writer.open(destination, channels, rate)) return writer.error();
  unsigned empty = 0;
  while (empty < 1024) {
    if (control.cancelled()) return MA_CANCELLED;
    DWORD flags = 0;
    ComPtr<IMFSample> sample;
    if (FAILED(reader->ReadSample(stream, 0, nullptr, &flags, nullptr, &sample)) ||
        (flags & (MF_SOURCE_READERF_ERROR | MF_SOURCE_READERF_NATIVEMEDIATYPECHANGED |
            MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED))) return MA_INVALID_FILE;
    if (sample) {
      ComPtr<IMFMediaBuffer> buffer;
      if (FAILED(sample->ConvertToContiguousBuffer(&buffer))) return MA_INVALID_FILE;
      BYTE* data = nullptr;
      DWORD size = 0;
      if (FAILED(buffer->Lock(&data, nullptr, &size))) return MA_INVALID_FILE;
      const bool ok = size && size % (sizeof(float)*channels) == 0 &&
          writer.append(reinterpret_cast<const float*>(data), size/(sizeof(float)*channels));
      buffer->Unlock();
      if (!ok) return writer.error();
      empty = 0;
    } else ++empty;
    if (flags & MF_SOURCE_READERF_ENDOFSTREAM) return writer.frames() ? (writer.finish()?MA_SUCCESS:writer.error()) : MA_INVALID_FILE;
  }
  return MA_INVALID_FILE;
}
} // namespace
#else
namespace {
int decode(const char*, const char*, bool, DecodeControl&) { return MA_FORMAT_NOT_SUPPORTED; }
}
#endif

int ocf_normalize_selected_audio(const char* source, const char* destination, int ogg) {
  return ocf_normalize_selected_audio_v2(source,destination,ogg,nullptr);
}

int ocf_normalize_selected_audio_v2(const char* source, const char* destination, int ogg, const char* cancel_path) {
  if (!source || !*source || !destination || !*destination || std::strcmp(source,destination)==0)
    return MA_INVALID_ARGS;
  try { DecodeControl control(cancel_path);
    if (control.cancelled()) return MA_CANCELLED;
#if defined(OCF_SELECTED_OGG_CODECS)
    if (ogg) return decode_portable_ogg(source,destination,control);
#endif
    return decode(source,destination,ogg != 0,control); }
  catch (...) { return MA_ERROR; }
}

// This reflects the backend compiled into this specific binary, not the OS.
int ocf_selected_ogg_capability() {
#if defined(OCF_SELECTED_OGG_CODECS)
  return 1;
#else
  return 0;
#endif
}

int64_t ocf_audio_storage_available(const char* path) {
  try {return available_bytes(path);}catch(...){return -1;}
}
