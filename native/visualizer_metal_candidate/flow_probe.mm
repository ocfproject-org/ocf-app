// SPDX-License-Identifier: Apache-2.0
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include "flow_control.hpp"
#include "flow_shader.hpp"
#include <array>
#include <cstdio>
#include <vector>
using namespace ocf::metal_candidate;

namespace {
constexpr NSUInteger width = 320, height = 180;
constexpr NSUInteger stride = width * 4; // 1280, aligned for buffer copy
using Pixels = std::vector<unsigned char>;

// Private offscreen proof only. Blocking readback is deliberately limited
// to this harness and must never run on an audio or app UI thread.
bool render(id<MTLDevice> device, id<MTLCommandQueue> queue,
            id<MTLComputePipelineState> pipeline, const Uniforms& uniforms,
            Pixels& pixels) {
  MTLTextureDescriptor* descriptor =
      [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
          width:width height:height mipmapped:NO];
  descriptor.storageMode = MTLStorageModePrivate;
  descriptor.usage = MTLTextureUsageShaderWrite;
  id<MTLTexture> texture = [device newTextureWithDescriptor:descriptor];
  id<MTLBuffer> output = [device newBufferWithLength:stride * height
                               options:MTLResourceStorageModeShared];
  id<MTLCommandBuffer> command = [queue commandBuffer];
  if (!texture || !output || !command) return false;
  id<MTLComputeCommandEncoder> encoder = [command computeCommandEncoder];
  if (!encoder) return false;
  [encoder setComputePipelineState:pipeline];
  [encoder setTexture:texture atIndex:0];
  [encoder setBytes:&uniforms length:sizeof(Uniforms) atIndex:0];
  [encoder dispatchThreadgroups:MTLSizeMake((width+7)/8,(height+7)/8,1)
           threadsPerThreadgroup:MTLSizeMake(8,8,1)];
  [encoder endEncoding];
  id<MTLBlitCommandEncoder> blit = [command blitCommandEncoder];
  if (!blit) return false;
  [blit copyFromTexture:texture sourceSlice:0 sourceLevel:0
           sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(width,height,1)
                toBuffer:output destinationOffset:0 destinationBytesPerRow:stride
        destinationBytesPerImage:stride*height];
  [blit endEncoding];
  [command commit];
  [command waitUntilCompleted];
  if (command.status != MTLCommandBufferStatusCompleted || !output.contents)
    return false;
  const auto* data = static_cast<const unsigned char*>(output.contents);
  pixels.assign(data, data + stride * height);
  return true;
}

bool readable(const Pixels& pixels) {
  if (pixels.size() != stride * height) return false;
  std::size_t dark = 0, light = 0;
  for (std::size_t i=0; i<pixels.size(); i+=4) {
    if (pixels[i+3]!=255 || pixels[i]>57 || pixels[i+1]>98 || pixels[i+2]>121)
      return false;
    if (pixels[i]==8 && pixels[i+1]==15 && pixels[i+2]==33) ++dark;
    if (pixels[i+1] >= 75) ++light;
  }
  return dark > width * height / 2 && light > width;
}
}
int main() {
  @autoreleasepool {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device) {
      std::puts("NATIVE_FLOW_METAL_UNAVAILABLE runtime_verified=false reason=no-device");
      return 77; // no CPU substitute
    }
    id<MTLCommandQueue> queue = [device newCommandQueue];
    NSError* error = nil;
    id<MTLLibrary> library = [device newLibraryWithSource:[NSString stringWithUTF8String:shader]
                                       options:nil error:&error];
    if (!queue || !library) {
      std::fprintf(stderr,"Metal library/queue failed: %s\n",
          error ? error.localizedDescription.UTF8String : "none");
      return 1;
    }
    id<MTLFunction> fn = [library newFunctionWithName:@"native_flow"];
    if (!fn) return 1;
    id<MTLComputePipelineState> pipeline =
        [device newComputePipelineStateWithFunction:fn error:&error];
    if (!pipeline) return 1;
    // Fixed time and copied, synthetic scalar samples only. These are
    // deliberately not audio playback, a recording, measured stereo data,
    // or proof of a host subscription/epoch/actual reference source.
    const auto frame = [&](const char* label, const FrameInput& input,
                           Pixels& result) {
      if (!render(device,queue,pipeline,plan(input,width,height).uniforms,result)
          || !readable(result)) {
        std::fprintf(stderr,"Native Flow readback failed: %s\n",label);
        return false;
      }
      return true;
    };
    const auto different = [](const char* label, const Pixels& a, const Pixels& b) {
      if (a != b) return true;
      std::fprintf(stderr,"Expected changed native pixels: %s\n",label);
      return false;
    };
    const auto same = [](const char* label, const Pixels& a, const Pixels& b) {
      if (a == b) return true;
      std::fprintf(stderr,"Expected identical native pixels: %s\n",label);
      return false;
    };

    FrameInput input;
    Pixels first, moved, repeat, wrapped, independent, missing, measured4,
      measured12, audio_unavailable, audio_current, reference_unavailable,
      reference_current, static_first, static_second;
    if (!frame("flow start",input,first)) return 1;
    input.elapsed = 8;
    if (!frame("flow +8 seconds",input,moved) || !different("flow motion",first,moved))
      return 1;
    // A frozen host clock must yield identical pixels; no hidden animator.
    if (!frame("held host clock",input,repeat) || !same("paused frame",moved,repeat))
      return 1;
    input.elapsed = 32;
    if (!frame("32 second wrap",input,wrapped) || !same("loop seam",first,wrapped))
      return 1;

    input.elapsed = 8;
    input.source = Source::independent;
    if (!frame("independent source",input,independent)
        || !different("independent vs flow",moved,independent)) return 1;
    input.source = Source::measured;
    if (!plan(input,width,height).measurement_unavailable
        || !frame("unavailable measured",input,missing)
        || !same("measured fallback",independent,missing)) return 1;
    input.measured_verified=true; input.gap_hz=4;
    if (plan(input,width,height).measurement_unavailable
        || !frame("verified flag +4 synthetic gap",input,measured4)
        || !different("measured vs fallback",independent,measured4)) return 1;
    input.gap_hz=12;
    if (!frame("verified flag +12 synthetic gap",input,measured12)
        || !different("measured gap geometry",measured4,measured12)) return 1;

    std::array<float,1024> samples;
    samples.fill(.5f);
    const auto original_samples=samples;
    input.stereo=samples.data();
    input.frames=512;
    input.source=Source::audio;
    if (!frame("no current PCM",input,audio_unavailable)) return 1;
    input.current_pcm=true;
    if (!frame("current synthetic PCM",input,audio_current)
        || !different("passive synthetic amplitude",audio_unavailable,audio_current)
        || samples != original_samples) return 1;
    input.source=Source::reference;
    if (!frame("unverified reference",input,reference_unavailable)
        || !same("unverified reference fallback",independent,reference_unavailable))
      return 1;
    input.reference_verified=true;
    if (!frame("verified flag synthetic reference",input,reference_current)
        || !different("validated reference geometry",reference_unavailable,reference_current)
        || samples != original_samples) return 1;

    // System Reduce Motion fixes geometry and palette for every source,
    // including valid flags and changing clocks; no hidden animation.
    input.reduced_motion=true; input.source=Source::flow;
    if (!frame("reduced motion baseline",input,static_first)) return 1;
    for (const auto source : {Source::audio, Source::independent,
                              Source::reference, Source::measured, Source::flow}) {
      input.elapsed += 16;
      input.source=source;
      if (!frame("reduced motion source",input,static_second)
          || !same("reduced motion freeze",static_first,static_second))
        return 1;
    }
    if (samples != original_samples) return 1;
    std::puts("NATIVE_FLOW_METAL_SOURCE_MODE_PASS bounded synthetic input; not source detection");
    std::puts("NATIVE_FLOW_METAL_PIXELS_PASS offscreen native material only; not ProjectM");
    return 0;
  }
}
