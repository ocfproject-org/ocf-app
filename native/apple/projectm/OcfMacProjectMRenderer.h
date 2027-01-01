// SPDX-License-Identifier: Apache-2.0
#import <Foundation/Foundation.h>
#import <CoreVideo/CoreVideo.h>
NS_ASSUME_NONNULL_BEGIN
// Worker-confined native renderer. Consumers only retain immutable BGRA
// snapshots. No Flutter, file access, playback control or capture here.
@interface OcfMacProjectMRenderer : NSObject
+ (BOOL)backendLinked;
- (nullable instancetype)initWithWidth:(NSUInteger)width height:(NSUInteger)height
                                preset:(NSString *)preset NS_SWIFT_NAME(init(width:height:preset:));
- (BOOL)selectPreset:(NSString *)preset animate:(BOOL)animate NS_SWIFT_NAME(select(preset:animate:));
- (BOOL)selectOriginalFile:(NSString *)file textures:(NSString *)textures animate:(BOOL)animate
  NS_SWIFT_NAME(select(file:textures:animate:));
// Returns 1: a new frame; 0: bounded pool busy; -1: native failure.
- (NSInteger)renderPCM:(nullable NSData *)samples NS_SWIFT_NAME(render(pcm:));
// Thread-safe; returned immutable snapshot has +1 ownership.
- (nullable CVPixelBufferRef)copyPixelBuffer CF_RETURNS_RETAINED;
- (void)close;
@end
FOUNDATION_EXPORT NSData * _Nullable OcfDecodeVerifiedZipEntry(
    NSData *compressed, NSUInteger size, NSInteger method, uint32_t crc);
NS_ASSUME_NONNULL_END
