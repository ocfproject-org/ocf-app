// SPDX-License-Identifier: Apache-2.0
#import "OcfMacProjectMRenderer.h"
#import <TargetConditionals.h>
#if !TARGET_OS_OSX || !defined(OCF_MAC_PROJECTM_PROOF) || !OCF_MAC_PROJECTM_PROOF
#error "Mac ProjectM is a credential-free native candidate only"
#endif
#define GL_SILENCE_DEPRECATION 1
#import <OpenGL/OpenGL.h>
#import <OpenGL/gl3.h>
#include <projectM-4/projectM.h>
#include "../../labs_projectm_presets.h"
#include "../../labs_milkdrop_original_compat.h"
#include <filesystem>
#include <string>
#include <zlib.h>
#include "frame_contract.hpp"
#include <string_view>
#include <vector>

namespace {
using ocf::apple::projectm::Pcm;
using ocf::apple::projectm::validDimensions;
using ocf::apple::projectm::toBgra;

// Explicitly restore the caller's current context; the worker may run on
// different physical threads between serial dispatch blocks.
class CurrentContext {
 public:
  explicit CurrentContext(CGLContextObj target)
      : previous(CGLGetCurrentContext()), ready(target && CGLSetCurrentContext(target) == kCGLNoError) {}
  ~CurrentContext() { if (ready) CGLSetCurrentContext(previous); }
  explicit operator bool() const { return ready; }
 private:
  CGLContextObj previous;
  bool ready;
};

CGLContextObj createContext() {
  CGLPixelFormatAttribute attrs[] = {
    kCGLPFAOpenGLProfile,
    static_cast<CGLPixelFormatAttribute>(kCGLOGLPVersion_GL4_Core),
    static_cast<CGLPixelFormatAttribute>(0)
  };
  CGLPixelFormatObj pixelFormat = nullptr;
  GLint count = 0;
  if (CGLChoosePixelFormat(attrs, &pixelFormat, &count) != kCGLNoError ||
      !pixelFormat || !count) {
    if (pixelFormat) CGLDestroyPixelFormat(pixelFormat);
    return nullptr;
  }
  CGLContextObj context = nullptr;
  auto status = CGLCreateContext(pixelFormat, nullptr, &context);
  CGLDestroyPixelFormat(pixelFormat);
  return status == kCGLNoError ? context : nullptr;
}

const char* presetData(NSString* preset) {
  const char* value = preset.UTF8String;
  return value ? ocf::labs::presetData(std::string_view(value)) : nullptr;
}
}

@implementation OcfMacProjectMRenderer {
  CGLContextObj _context;
  projectm_handle _engine;
  GLuint _fbo, _target;
  int _width, _height;
  bool _rejected;
  CVPixelBufferPoolRef _pool;
  CVPixelBufferRef _latest;
  NSLock* _frameLock;
  std::vector<uint8_t> _raw;
  std::string _textures;
}

+ (BOOL)backendLinked {
  int major = 0, minor = 0, patch = 0;
  projectm_get_version_components(&major, &minor, &patch);
  return major == 4 && minor == 1 && patch == 8;
}

- (void)rejectPreset { _rejected = true; }

- (instancetype)initWithWidth:(NSUInteger)width height:(NSUInteger)height preset:(NSString*)preset {
  if (!(self = [super init])) return nil;
  if (!validDimensions(width, height) || !presetData(preset) ||
      ![OcfMacProjectMRenderer backendLinked]) return nil;
  _width = static_cast<int>(width);
  _height = static_cast<int>(height);
  _frameLock = [NSLock new];
  try {
    _raw.resize(width * height * 4);
    _context = createContext();
    if (!_context) return nil;
    {
      CurrentContext current(_context);
      if (!current) return nil;
      glGenTextures(1, &_target);
      glBindTexture(GL_TEXTURE_2D, _target);
      glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, _width, _height, 0,
                   GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
      glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
      glGenFramebuffers(1, &_fbo);
      glBindFramebuffer(GL_FRAMEBUFFER, _fbo);
      glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, _target, 0);
      const GLenum target = GL_COLOR_ATTACHMENT0;
      glDrawBuffers(1, &target);
      if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) return nil;
      _engine = projectm_create();
      if (!_engine) return nil;
      projectm_set_window_size(_engine, _width, _height);
      projectm_set_fps(_engine, 30);
      projectm_set_hard_cut_enabled(_engine, false);
      projectm_set_soft_cut_duration(_engine, ocf::labs::kPresetTransitionSeconds);
      projectm_set_preset_locked(_engine, true);
      projectm_set_preset_switch_failed_event_callback(_engine,
        [](const char*, const char*, void* data) {
          [(__bridge OcfMacProjectMRenderer*)data rejectPreset];
        }, (__bridge void*)self);
      projectm_load_preset_data(_engine, presetData(preset), false);
      if (_rejected || glGetError() != GL_NO_ERROR) return nil;
    }
    NSDictionary* attrs = @{
      (__bridge id)kCVPixelBufferWidthKey: @(_width),
      (__bridge id)kCVPixelBufferHeightKey: @(_height),
      (__bridge id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
      (__bridge id)kCVPixelBufferIOSurfacePropertiesKey: @{},
      (__bridge id)kCVPixelBufferMetalCompatibilityKey: @YES,
    };
    NSDictionary* poolAttrs = @{(__bridge id)kCVPixelBufferPoolMinimumBufferCountKey: @3};
    if (CVPixelBufferPoolCreate(kCFAllocatorDefault, (__bridge CFDictionaryRef)poolAttrs,
        (__bridge CFDictionaryRef)attrs, &_pool) != kCVReturnSuccess) return nil;
    return [self renderPCM:nil] == 1 ? self : nil;
  } catch (...) { return nil; }
}

- (BOOL)selectPreset:(NSString*)preset animate:(BOOL)animate {
  CurrentContext current(_context);
  if (!current || !_engine || !presetData(preset)) return NO;
  try {
    _rejected = false;
    projectm_load_preset_data(_engine, presetData(preset), animate);
    const bool accepted = !_rejected;
    _rejected = false;
    return accepted;
  } catch (...) { _rejected = false; return NO; }
}

- (void)setTextureDirectory:(const std::string&)textures {
  const char* paths[] = {textures.c_str()};
  projectm_set_texture_search_paths(_engine, paths, textures.empty() ? 0 : 1);
  _textures = textures;
}
- (BOOL)selectOriginalFile:(NSString *)file textures:(NSString *)textures animate:(BOOL)animate {
  CurrentContext current(_context);
  if (!current || !_engine) { return NO; }
  try {
    namespace fs = std::filesystem;
    const fs::path path(file.UTF8String), directory(textures.UTF8String);
    if (!path.is_absolute() || !directory.is_absolute() ||
        path.extension() != ".milk" || path.parent_path().filename() != "Milkdrop-Original" ||
        directory.filename() != "textures" || path.parent_path().parent_path() != directory.parent_path() ||
        directory.parent_path().filename() != ".milkdrop-active-v1" ||
        fs::symlink_status(path).type() != fs::file_type::regular ||
        fs::symlink_status(directory).type() != fs::file_type::directory) {
      return NO;
    }
    const auto previous = _textures;
    const auto next = directory.string();
    BOOL accepted = NO;
    try {
      if (next != previous) [self setTextureDirectory:next];
      _rejected = NO;
      projectm_load_preset_file(_engine, path.string().c_str(), animate);
      if (_rejected) {
        using namespace ocf::labs::milkdrop_original;
        auto raw = readPreset(path.string());
        auto patched = raw ? restoreEquationContinuations(*raw) : std::nullopt;
        if (patched) {
          _rejected = NO;
          projectm_load_preset_data(_engine, patched->c_str(), animate);
        }
      }
      accepted = !_rejected;
    } catch (...) { accepted = NO; }
    if (!accepted && _textures != previous) {
      [self setTextureDirectory:previous];
    }
    _rejected = NO;
    return accepted;
  } catch (...) { return NO; }
}

- (NSInteger)renderPCM:(NSData*)samples {
  CurrentContext current(_context);
  Pcm pcm;
  if (!current || !_engine || !_pool || !pcm.copy(samples.bytes, samples.length)) return -1;
  CVPixelBufferRef buffer = nullptr;
  NSDictionary* aux = @{(__bridge id)kCVPixelBufferPoolAllocationThresholdKey: @3};
  const auto allocated = CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(
      kCFAllocatorDefault, _pool, (__bridge CFDictionaryRef)aux, &buffer);
  if (allocated == kCVReturnWouldExceedAllocationThreshold) return 0;
  if (allocated != kCVReturnSuccess || !buffer) return -1;
  bool ok = false;
  try {
    glBindFramebuffer(GL_FRAMEBUFFER, _fbo);
    if (pcm.frames) projectm_pcm_add_float(_engine, pcm.samples.data(), pcm.frames, PROJECTM_STEREO);
    projectm_opengl_render_frame(_engine);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, _fbo);
    glReadBuffer(GL_COLOR_ATTACHMENT0);
    glReadPixels(0, 0, _width, _height, GL_RGBA, GL_UNSIGNED_BYTE, _raw.data());
    if (!_rejected && glGetError() == GL_NO_ERROR &&
        CVPixelBufferLockBaseAddress(buffer, 0) == kCVReturnSuccess) {
      ok = toBgra(_raw.data(), _raw.size(),
                  static_cast<uint8_t*>(CVPixelBufferGetBaseAddress(buffer)),
                  CVPixelBufferGetDataSize(buffer), CVPixelBufferGetBytesPerRow(buffer),
                  _width, _height);
      CVPixelBufferUnlockBaseAddress(buffer, 0);
    }
  } catch (...) { ok = false; }
  if (ok) {
    [_frameLock lock];
    auto previous = _latest;
    _latest = CVPixelBufferRetain(buffer);
    [_frameLock unlock];
    if (previous) CVPixelBufferRelease(previous);
  }
  CVPixelBufferRelease(buffer);
  return ok ? 1 : -1;
}

- (CVPixelBufferRef)copyPixelBuffer {
  [_frameLock lock];
  auto buffer = _latest ? CVPixelBufferRetain(_latest) : nullptr;
  [_frameLock unlock];
  return buffer;
}

- (void)close {
  if (_context) {
    {
      CurrentContext current(_context);
      if (current) {
        if (_engine) projectm_destroy(_engine);
        if (_fbo) glDeleteFramebuffers(1, &_fbo);
        if (_target) glDeleteTextures(1, &_target);
      }
    }
    CGLDestroyContext(_context);
    _context = nullptr; _engine = nullptr; _target = 0; _fbo = 0;
  }
  if (_pool) { CVPixelBufferPoolRelease(_pool); _pool = nullptr; }
  [_frameLock lock];
  auto previous = _latest;
  _latest = nullptr;
  [_frameLock unlock];
  if (previous) CVPixelBufferRelease(previous);
}
- (void)dealloc { [self close]; }
@end

NSData *OcfDecodeVerifiedZipEntry(NSData *compressed, NSUInteger size, NSInteger method, uint32_t crc) {
  if (!size || size > (4u << 20) || !compressed.length || compressed.length > (4u << 20)) return nil;
  NSMutableData *decoded = [NSMutableData dataWithLength:size];
  if (!decoded) return nil;
  if (method == 0) {
    if (compressed.length != size) return nil;
    memcpy(decoded.mutableBytes, compressed.bytes, size);
  } else if (method == 8) {
    z_stream stream{};
    stream.next_in = (Bytef*)compressed.bytes;
    stream.avail_in = (uInt)compressed.length;
    stream.next_out = (Bytef*)decoded.mutableBytes;
    stream.avail_out = (uInt)size;
    if (inflateInit2(&stream, -MAX_WBITS) != Z_OK) return nil;
    const int status = inflate(&stream, Z_FINISH);
    const bool exact = status == Z_STREAM_END && stream.total_out == size &&
                       stream.total_in == compressed.length;
    inflateEnd(&stream);
    if (!exact) return nil;
  } else return nil;
  if (crc32(0, (const Bytef*)decoded.bytes, (uInt)size) != crc) return nil;
  return decoded;
}
