// SPDX-License-Identifier: Apache-2.0
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include "flow_control.hpp"
#include "flow_shader.hpp"
#include <cassert>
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
    FrameInput input;
    Pixels first, second, static_first, static_second, repeat;
    if (!render(device,queue,pipeline,plan(input,width,height).uniforms,first)
        || !readable(first)) return 1;
    input.elapsed = 8;
    if (!render(device,queue,pipeline,plan(input,width,height).uniforms,second)
        || !readable(second) || first==second) return 1;
    // A frozen host clock yields identical pixels; no hidden animator.
    if (!render(device,queue,pipeline,plan(input,width,height).uniforms,repeat)
        || repeat!=second) return 1;
    input.reduced_motion=true;
    if (!render(device,queue,pipeline,plan(input,width,height).uniforms,static_first)
        || !readable(static_first)) return 1;
    input.elapsed=16; input.source=Source::measured;
    input.measured_verified=true; input.gap_hz=4;
    if (!render(device,queue,pipeline,plan(input,width,height).uniforms,static_second)
        || static_first!=static_second) return 1;
    std::puts("NATIVE_FLOW_METAL_PIXELS_PASS offscreen native material only; not ProjectM");
    return 0;
  }
}
