// SPDX-License-Identifier: Apache-2.0
#import <Foundation/Foundation.h>
#import <Flutter/Flutter.h>
#import <CoreVideo/CoreVideo.h>

NS_ASSUME_NONNULL_BEGIN

// Raster thread reads an immutable retained CVPixelBuffer. The render worker
// owns the GLES context and never invokes the Flutter texture registry.
@interface OcfProjectMTexture : NSObject <FlutterTexture>
- (void)clear;
// Simulator proof only; no raw image or audio is exposed.
- (NSDictionary<NSString *, id> *)proofFrame;
@end

@interface OcfProjectMRenderer : NSObject
+ (BOOL)backendLinked;
- (nullable instancetype)initWithWidth:(NSInteger)width
                               height:(NSInteger)height
                               preset:(NSString *)preset
                              texture:(OcfProjectMTexture *)texture NS_SWIFT_NAME(init(width:height:preset:texture:));
- (BOOL)selectPreset:(NSString *)preset NS_SWIFT_NAME(select(preset:));
- (BOOL)selectOriginalFile:(NSString *)file textures:(NSString *)textures animate:(BOOL)animate NS_SWIFT_NAME(select(file:textures:animate:));
// Returns 1 = new actual frame, 0 = bounded buffer pool busy, -1 = backend failure.
- (NSInteger)renderPCM:(nullable NSData *)samples NS_SWIFT_NAME(render(pcm:));
- (void)close;
@end

// Decode exactly one bounded, already outer-SHA-verified ZIP entry.
// No filesystem paths or network access here.
FOUNDATION_EXPORT NSData * _Nullable OcfDecodeVerifiedZipEntry(
    NSData *compressed, NSUInteger size, NSInteger method, uint32_t crc);

NS_ASSUME_NONNULL_END
