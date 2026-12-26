// SPDX-License-Identifier: Apache-2.0
// Private compatibility candidate only; never included by Store/normal App.
#pragma once
#if defined(__APPLE__) && defined(__OBJC__) && defined(__cplusplus)
#import <AppKit/AppKit.h>
#include "../labs_projectm_portable.hpp"

namespace ocf::labs::candidate {
enum class MacDrawableResult { ready, invalid_request, native_context_unavailable, projectm_unavailable };
}

// The native NSView's real default framebuffer is essential for ProjectM4.1.8.
// No CGL pbuffer (unsupported in Apple core profile), no unrelated drawing,
// no offscreen FBO spoof, no Flutter platform view registration.
// All calls/destroy are on the native AppKit platform owner thread only.
@interface OcfMacProjectMViewCandidate : NSOpenGLView
- (instancetype)initWithFrame:(NSRect)frame;
- (ocf::labs::candidate::MacDrawableResult)openWithPreset:(NSString*)preset;
- (ocf::labs::TextureExtent)drawableExtent;
- (BOOL)setAnimationEnabled:(BOOL)enabled;
- (BOOL)selectPreset:(NSString*)preset transition:(BOOL)transition;
- (BOOL)selectVerifiedOriginal:(const ocf::labs::OriginalPresetPaths&)preset
                    transition:(BOOL)transition;
- (BOOL)renderPCM:(const float*)pcm count:(size_t)count
              rgba:(std::vector<uint8_t>&)rgba;
- (BOOL)closeProjectM;
@end
#endif
