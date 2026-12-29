// SPDX-License-Identifier: Apache-2.0
#import "OcfProjectMRenderer.h"
#import <TargetConditionals.h>

#if defined(OCF_IOS_PROJECTM_PROOF) && OCF_IOS_PROJECTM_PROOF
// Diagnostic numbers only, exported by the disposable pinned framework.
extern "C" int ocf_projectm_proof_render_stage() noexcept;
@interface OcfProjectMTexture ()
- (void)publish:(CVPixelBufferRef)buffer;
- (void)selectionPhase:(NSString *)phase;
@end

@implementation OcfProjectMTexture {
  NSLock *_lock;
  CVPixelBufferRef _latest;
  uint64_t _sequence;
  NSString *_selectionPhase;
}
- (instancetype)init {
  if ((self = [super init])) _lock = [NSLock new];
  return self;
}
- (void)publish:(CVPixelBufferRef)buffer {
  [_lock lock];
  CVPixelBufferRef previous = _latest;
  _latest = CVPixelBufferRetain(buffer);
  ++_sequence;
  [_lock unlock];
  if (previous) CVPixelBufferRelease(previous);
}
- (CVPixelBufferRef)copyPixelBuffer {
  [_lock lock];
  CVPixelBufferRef result = _latest ? CVPixelBufferRetain(_latest) : nullptr;
  [_lock unlock];
  return result;
}
- (void)selectionPhase:(NSString *)phase {
  [_lock lock];
  _selectionPhase = phase;
  [_lock unlock];
}
- (NSDictionary<NSString *, id> *)proofFrame {
  [_lock lock];
  CVPixelBufferRef buffer = _latest ? CVPixelBufferRetain(_latest) : nullptr;
  uint64_t sequence = _sequence;
  NSString *phase = _selectionPhase ?: @"not-started";
  [_lock unlock];
  if (!buffer) return @{};
  if (CVPixelBufferLockBaseAddress(buffer, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess) {
    CVPixelBufferRelease(buffer);
    return @{};
  }
  const auto* bytes = (const uint8_t*)CVPixelBufferGetBaseAddress(buffer);
  const size_t width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer);
  const size_t stride = CVPixelBufferGetBytesPerRow(buffer);
  uint64_t hash = 1469598103934665603ull;
  size_t varying = 0, lit = 0;
  if (bytes && stride >= width * 4) {
    for (size_t y = 0; y < height; ++y) {
      const auto* row = bytes + y * stride;
      for (size_t x = 0; x < width; ++x) {
        const auto* pixel = row + x * 4;
        if (pixel[0] || pixel[1] || pixel[2]) ++lit;
        if (pixel[0] != bytes[0] || pixel[1] != bytes[1] || pixel[2] != bytes[2]) ++varying;
        for (unsigned c = 0; c < 3; ++c) hash = (hash ^ pixel[c]) * 1099511628211ull;
      }
    }
  }
  CVPixelBufferUnlockBaseAddress(buffer, kCVPixelBufferLock_ReadOnly);
  CVPixelBufferRelease(buffer);
  return @{@"sequence": @(sequence), @"width": @(width), @"height": @(height),
           @"selectionPhase": phase,
           @"rendererStage": @(ocf_projectm_proof_render_stage()),
           @"hash": [NSString stringWithFormat:@"%016llx", (unsigned long long)hash],
           @"lit": @(lit), @"varying": @(varying)};
}
- (void)clear {
  [_lock lock];
  CVPixelBufferRef previous = _latest;
  _latest = nullptr;
  [_lock unlock];
  if (previous) CVPixelBufferRelease(previous);
}
- (void)dealloc { [self clear]; }
@end

// The current candidate is expressly Simulator-only. Ordinary device and
// Store builds retain disabled stubs until explicit package admission.
#if !TARGET_OS_SIMULATOR
#error "The ProjectM candidate is not admitted for iPhone device builds"
#endif
#import <OpenGLES/EAGL.h>
#import <OpenGLES/ES3/gl.h>
#include <projectM-4/projectM.h>
#include "../../native/labs_projectm_presets.h"
#include "../../native/labs_milkdrop_original_compat.h"
#include <array>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <string>
#include <vector>
#include <zlib.h>
#include <dlfcn.h>

namespace {
class CurrentContext {
 public:
  explicit CurrentContext(EAGLContext *context)
      : previous_([EAGLContext currentContext]),
        ready_([EAGLContext setCurrentContext:context]) {}
  ~CurrentContext() { if (ready_) [EAGLContext setCurrentContext:previous_]; }
  explicit operator bool() const { return ready_; }
 private:
  EAGLContext *previous_;
  bool ready_;
};
}

@implementation OcfProjectMRenderer {
  OcfProjectMTexture *_texture;
  EAGLContext *_context;
  projectm_handle _engine;
  GLuint _fbo, _target;
  int _width, _height;
  BOOL _rejected;
  CVPixelBufferPoolRef _pool;
  std::vector<uint8_t> _raw;
  std::string _textures;
}
- (void)rejectPreset { _rejected = YES; }
+ (BOOL)backendLinked {
  int major = 0, minor = 0, patch = 0;
  projectm_get_version_components(&major, &minor, &patch);
  if (major != 4 || minor != 1 || patch != 8) return NO;
  for (const char* name : {"ocf_labs_visual_enable", "ocf_labs_visual_read",
                           "ocf_labs_analysis_enable", "ocf_labs_analysis_latest",
                           "ocf_labs_analysis_spectrum"})
    if (!dlsym(RTLD_DEFAULT, name)) return NO;
  return YES;
}

- (instancetype)initWithWidth:(NSInteger)width height:(NSInteger)height
                        preset:(NSString *)preset texture:(OcfProjectMTexture *)texture {
  if (!(self = [super init])) return nil;
  if (width < 1 || height < 1 || width > 1080 || height > 1080 ||
      !ocf::labs::presetData(preset.UTF8String)) return nil;
  _width = (int)width; _height = (int)height; _texture = texture;
  try {
    _raw.resize((size_t)_width * _height * 4);
    _context = [[EAGLContext alloc] initWithAPI:kEAGLRenderingAPIOpenGLES3];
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
      glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0,
                             GL_TEXTURE_2D, _target, 0);
      if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE)
        return nil;
      _engine = projectm_create();
      if (!_engine) return nil;
      projectm_set_window_size(_engine, _width, _height);
      projectm_set_fps(_engine, 30);
      projectm_set_hard_cut_enabled(_engine, false);
      projectm_set_soft_cut_duration(_engine, ocf::labs::kPresetTransitionSeconds);
      projectm_set_preset_locked(_engine, true);
      projectm_set_preset_switch_failed_event_callback(_engine,
        [](const char*, const char*, void* opaque) {
          // Callback runs synchronously on the context owner.
          [(__bridge OcfProjectMRenderer*)opaque rejectPreset];
        }, (__bridge void*)self);
      projectm_load_preset_data(_engine, ocf::labs::presetData(preset.UTF8String), false);
      if (_rejected || glGetError() != GL_NO_ERROR) return nil;
    }
    NSDictionary *attrs = @{
      (__bridge id)kCVPixelBufferWidthKey: @(_width),
      (__bridge id)kCVPixelBufferHeightKey: @(_height),
      (__bridge id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32BGRA),
      (__bridge id)kCVPixelBufferIOSurfacePropertiesKey: @{},
      (__bridge id)kCVPixelBufferMetalCompatibilityKey: @YES,
    };
    NSDictionary *poolAttrs = @{(__bridge id)kCVPixelBufferPoolMinimumBufferCountKey: @3};
    if (CVPixelBufferPoolCreate(kCFAllocatorDefault, (__bridge CFDictionaryRef)poolAttrs,
          (__bridge CFDictionaryRef)attrs, &_pool) != kCVReturnSuccess ||
        [self renderPCM:nil] != 1) return nil;
    return self;
  } catch (...) { return nil; }
}

- (void)setTextureDirectory:(const std::string&)textures {
  const char* paths[] = {textures.c_str()};
  projectm_set_texture_search_paths(_engine, paths, textures.empty() ? 0 : 1);
  _textures = textures;
}
- (BOOL)selectPreset:(NSString *)preset {
  CurrentContext current(_context);
  if (!current || !_engine) return NO;
  const auto* source = ocf::labs::presetData(preset.UTF8String);
  if (!source) return NO;
  try {
    _rejected = NO;
    projectm_load_preset_data(_engine, source, true);
    BOOL accepted = !_rejected;
    _rejected = NO;
    return accepted;
  } catch (...) { _rejected = NO; return NO; }
}
- (BOOL)selectOriginalFile:(NSString *)file textures:(NSString *)textures animate:(BOOL)animate {
  [_texture selectionPhase:@"context-entry"];
  CurrentContext current(_context);
  if (!current || !_engine) { [_texture selectionPhase:@"selection-context-rejected"]; return NO; }
  [_texture selectionPhase:@"validate-path"];
  try {
    namespace fs = std::filesystem;
    const fs::path path(file.UTF8String), directory(textures.UTF8String);
    if (!path.is_absolute() || !directory.is_absolute() ||
        path.extension() != ".milk" || path.parent_path().filename() != "Milkdrop-Original" ||
        directory.filename() != "textures" || path.parent_path().parent_path() != directory.parent_path() ||
        directory.parent_path().filename() != ".milkdrop-active-v1" ||
        fs::symlink_status(path).type() != fs::file_type::regular ||
        fs::symlink_status(directory).type() != fs::file_type::directory) {
      [_texture selectionPhase:@"selection-path-rejected"]; return NO;
    }
    const auto previous = _textures;
    const auto next = directory.string();
    BOOL accepted = NO;
    NSString *reason = @"selection-original-callback";
    try {
      [_texture selectionPhase:@"texture-directory"];
      if (next != previous) [self setTextureDirectory:next];
      [_texture selectionPhase:@"load-original"];
      _rejected = NO;
      projectm_load_preset_file(_engine, path.string().c_str(), animate);
      [_texture selectionPhase:@"original-loaded"];
      if (_rejected) {
        using namespace ocf::labs::milkdrop_original;
        auto raw = readPreset(path.string());
        auto patched = raw ? restoreEquationContinuations(*raw) : std::nullopt;
        if (patched) {
          reason = @"selection-compatibility-callback";
          [_texture selectionPhase:@"load-compatible-equations"];
          _rejected = NO;
          projectm_load_preset_data(_engine, patched->c_str(), animate);
        }
      }
      accepted = !_rejected;
    } catch (...) { accepted = NO; reason = @"selection-native-exception"; }
    if (!accepted && _textures != previous) {
      [_texture selectionPhase:@"restore-texture-directory"];
      [self setTextureDirectory:previous];
    }
    [_texture selectionPhase:accepted ? @"selected" : reason];
    _rejected = NO;
    return accepted;
  } catch (...) { [_texture selectionPhase:@"selection-path-or-restore-exception"]; return NO; }
}

- (NSInteger)renderPCM:(NSData *)samples {
  [_texture selectionPhase:@"render-context-entry"];
  CurrentContext current(_context);
  if (!current || !_engine || !_pool) { [_texture selectionPhase:@"render-context-rejected"]; return -1; }
  const NSUInteger length = samples.length;
  if (length > 1024 * sizeof(float) || length % (2 * sizeof(float))) { [_texture selectionPhase:@"render-samples-rejected"]; return -1; }
  std::array<float, 1024> pcm{};
  if (length) memcpy(pcm.data(), samples.bytes, length);
  for (size_t i = 0; i < length / sizeof(float); ++i)
    if (!std::isfinite(pcm[i])) { [_texture selectionPhase:@"render-samples-rejected"]; return -1; }
  [_texture selectionPhase:@"allocate-pixel-buffer"];
  CVPixelBufferRef buffer = nullptr;
  NSDictionary *aux = @{(__bridge id)kCVPixelBufferPoolAllocationThresholdKey: @3};
  const auto allocated = CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(
      kCFAllocatorDefault, _pool, (__bridge CFDictionaryRef)aux, &buffer);
  if (allocated == kCVReturnWouldExceedAllocationThreshold) { [_texture selectionPhase:@"frame-buffer-pool-busy"]; return 0; }
  if (allocated != kCVReturnSuccess || !buffer) { [_texture selectionPhase:@"frame-buffer-allocation-rejected"]; return -1; }
  BOOL ok = NO;
  NSString *failure = @"frame-rejected";
  try {
    glBindFramebuffer(GL_FRAMEBUFFER, _fbo);
    if (length) projectm_pcm_add_float(_engine, pcm.data(),
                           (unsigned)(length / (2 * sizeof(float))), PROJECTM_STEREO);
    [_texture selectionPhase:@"render-frame"];
    projectm_opengl_render_frame(_engine);
    [_texture selectionPhase:@"read-pixels"];
    glBindFramebuffer(GL_READ_FRAMEBUFFER, _fbo);
    glReadPixels(0, 0, _width, _height, GL_RGBA, GL_UNSIGNED_BYTE, _raw.data());
    [_texture selectionPhase:@"copy-pixels"];
    // Preserve the same rejection gate, but retain which native operation
    // rejected the first frame rather than replacing it with a generic phase.
    if (_rejected) {
      failure = @"frame-preset-callback";
    } else {
      const GLenum error = glGetError();
      if (error != GL_NO_ERROR) {
        failure = [NSString stringWithFormat:@"frame-gl-error-%u", (unsigned)error];
      } else {
        const CVReturn locked = CVPixelBufferLockBaseAddress(buffer, 0);
        if (locked != kCVReturnSuccess) {
          failure = [NSString stringWithFormat:@"frame-buffer-lock-%d", (int)locked];
        } else {
          auto* dest = (uint8_t*)CVPixelBufferGetBaseAddress(buffer);
          const auto stride = CVPixelBufferGetBytesPerRow(buffer);
          if (dest && stride >= (size_t)_width * 4) {
            for (int y = 0; y < _height; ++y) {
              const auto* src = _raw.data() + ((size_t)(_height - y - 1) * _width * 4);
              auto* row = dest + y * stride;
              for (int x = 0; x < _width; ++x) {
                row[x*4] = src[x*4+2]; row[x*4+1] = src[x*4+1];
                row[x*4+2] = src[x*4]; row[x*4+3] = 255;
              }
            }
            ok = YES;
          } else {
            failure = @"frame-buffer-layout";
          }
          CVPixelBufferUnlockBaseAddress(buffer, 0);
        }
      }
    }
  } catch (...) { failure = @"frame-native-exception"; }
  if (ok) [_texture publish:buffer];
  [_texture selectionPhase:ok ? @"frame-published" : failure];
  CVPixelBufferRelease(buffer);
  return ok ? 1 : -1;
}

- (void)close {
  if (_context) {
    CurrentContext current(_context);
    if (current) {
      if (_engine) projectm_destroy(_engine);
      if (_fbo) glDeleteFramebuffers(1, &_fbo);
      if (_target) glDeleteTextures(1, &_target);
    }
    _engine = nullptr; _fbo = 0; _target = 0;
    _context = nil;
  }
  if (_pool) { CVPixelBufferPoolRelease(_pool); _pool = nullptr; }
  [_texture clear];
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

#else
@implementation OcfProjectMTexture
- (CVPixelBufferRef)copyPixelBuffer { return nullptr; }
- (void)clear {}
- (NSDictionary<NSString *, id> *)proofFrame { return @{}; }
@end
@implementation OcfProjectMRenderer
+ (BOOL)backendLinked { return NO; }
- (instancetype)initWithWidth:(NSInteger)width height:(NSInteger)height
                        preset:(NSString *)preset texture:(OcfProjectMTexture *)texture { return nil; }
- (BOOL)selectPreset:(NSString *)preset { return NO; }
- (BOOL)selectOriginalFile:(NSString *)file textures:(NSString *)textures animate:(BOOL)animate { return NO; }
- (NSInteger)renderPCM:(NSData *)samples { return -1; }
- (void)close {}
@end
NSData *OcfDecodeVerifiedZipEntry(NSData *compressed, NSUInteger size, NSInteger method, uint32_t crc) { return nil; }
#endif
