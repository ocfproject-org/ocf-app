// SPDX-License-Identifier: Apache-2.0
// Private hosted fixture; actual native pixels only in memory, no files/media.
#define GL_SILENCE_DEPRECATION
#import "macos_projectm_view.h"
#include <algorithm>
#include <cmath>
#include <iostream>
#include <vector>

namespace {
bool RealPixels(const std::vector<uint8_t>& frame,ocf::labs::TextureExtent extent){
  if(!extent.Valid()||frame.size()!=size_t(extent.width)*extent.height*4)return false;
  uint8_t low[3]={255,255,255},high[3]={0,0,0};
  for(size_t i=0;i<frame.size();i+=4){if(frame[i+3]!=255)return false;for(size_t c=0;c<3;++c){low[c]=std::min(low[c],frame[i+c]);high[c]=std::max(high[c],frame[i+c]);}}
  // Spatial variation within a channel, not merely a solid colored frame.
  return high[0]-low[0]>4||high[1]-low[1]>4||high[2]-low[2]>4;
}
}
int main(){
  @autoreleasepool {
    if(![NSThread isMainThread])return 1;
    // A real native drawable on the hosted test runner, not an offscreen
    // pbuffer or pseudo-graphics. No user desktop capture or persistent UI.
    NSApplication* app=[NSApplication sharedApplication];
    [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
    NSRect rect=NSMakeRect(0,0,160,96);
    NSWindow* window=[[NSWindow alloc] initWithContentRect:rect styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    if(!window){std::cout<<"MACOS_NATIVE_DRAWABLE_UNAVAILABLE runtime_verified=false reason=window\n";return 77;}
    [window setReleasedWhenClosed:NO];
    OcfMacProjectMViewCandidate* view=[[OcfMacProjectMViewCandidate alloc] initWithFrame:rect];
    if(!view){[window close];std::cout<<"MACOS_NATIVE_DRAWABLE_UNAVAILABLE runtime_verified=false reason=core-profile-view\n";return 77;}
    window.contentView=view;
    [window orderFront:nil];[window displayIfNeeded];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.1]];
    auto result=[view openWithPreset:@"square"];
    if(result==ocf::labs::candidate::MacDrawableResult::native_context_unavailable){[window orderOut:nil];[window close];std::cout<<"MACOS_NATIVE_DRAWABLE_UNAVAILABLE runtime_verified=false reason=drawable-core-context\n";return 77;}
    if(result!=ocf::labs::candidate::MacDrawableResult::ready){[window orderOut:nil];[window close];std::cerr<<"Native drawable ProjectM failed\n";return 2;}
    int code=0;std::vector<uint8_t> rgba,square_pixels;std::vector<float> pcm(1024);
    for(size_t i=0;i<pcm.size()/2;++i){pcm[2*i]=.1f*std::sin(float(i)*.031f);pcm[2*i+1]=.1f*std::sin(float(i)*.043f);}
    const auto extent=[view drawableExtent];bool nonuniform=false;
    if(![view setAnimationEnabled:YES])code=3;
    for(int i=0;!code&&i<8;++i){if(![view renderPCM:pcm.data() count:pcm.size() rgba:rgba])code=4;else nonuniform|=RealPixels(rgba,extent);}
    square_pixels=rgba;
    if(!code&&(!nonuniform||[view selectPreset:@"unknown" transition:NO]||![view selectPreset:@"orbit" transition:NO]))code=5;
    if(!code&&(![view setAnimationEnabled:NO]||[view renderPCM:pcm.data() count:pcm.size() rgba:rgba]||![view renderPCM:nullptr count:0 rgba:rgba]))code=6;
    if(!code&&![view setAnimationEnabled:YES])code=7;
    nonuniform=false;
    for(int i=0;!code&&i<8;++i){if(![view renderPCM:pcm.data() count:pcm.size() rgba:rgba])code=8;else nonuniform|=RealPixels(rgba,extent);}
    if(!code&&(!nonuniform||rgba==square_pixels))code=9;
    if(![view closeProjectM])code=10;
    if(!code&&[view renderPCM:nullptr count:0 rgba:rgba])code=11;
    if(!code){if([view openWithPreset:@"ribbons"]!=ocf::labs::candidate::MacDrawableResult::ready||![view renderPCM:nullptr count:0 rgba:rgba])code=12;}
    if(![view closeProjectM])code=13;
    [window orderOut:nil];[window close];
    if(code){std::cerr<<"Native actual pixel proof failed stage="<<code<<'\n';return code;}
    std::cout<<"MACOS_NATIVE_PROJECTM_DRAWABLE_PIXELS_PASS runtime_verified=true private_compatibility_only=true dimensions="<<extent.width<<"x"<<extent.height<<'\n';
    return 0;
  }
}
