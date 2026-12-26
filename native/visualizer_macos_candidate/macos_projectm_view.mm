// SPDX-License-Identifier: Apache-2.0
#if defined(__APPLE__)
#define GL_SILENCE_DEPRECATION
#import "macos_projectm_view.h"
#import <OpenGL/OpenGL.h>
#import <OpenGL/gl3.h>
#include <cmath>
#include <exception>
#include <memory>

using ocf::labs::PortableProjectM;
using ocf::labs::TextureExtent;
using ocf::labs::candidate::MacDrawableResult;

@implementation OcfMacProjectMViewCandidate {
  std::unique_ptr<PortableProjectM> _pm;
  TextureExtent _extent;
  std::vector<uint8_t> _raw;
  bool _animate;
}
- (instancetype)initWithFrame:(NSRect)frame {
  if(![NSThread isMainThread] || frame.size.width<=0 || frame.size.height<=0)return nil;
  const NSOpenGLPixelFormatAttribute attributes[]={
      NSOpenGLPFAOpenGLProfile,NSOpenGLProfileVersion4_1Core,
      NSOpenGLPFAAccelerated,NSOpenGLPFADoubleBuffer,
      NSOpenGLPFAColorSize,24,NSOpenGLPFAAlphaSize,8,0};
  NSOpenGLPixelFormat* format=[[NSOpenGLPixelFormat alloc] initWithAttributes:attributes];
  if(!format)return nil;
  self=[super initWithFrame:frame pixelFormat:format];
  if(self){[self setWantsBestResolutionOpenGLSurface:YES];_animate=false;}
  return self;
}
- (TextureExtent)drawableExtent {
  if(![NSThread isMainThread] || !self.window)return {};
  const NSRect backing=[self convertRectToBacking:self.bounds];
  const double width=backing.size.width,height=backing.size.height;
  if(!std::isfinite(width)||!std::isfinite(height)||width<1||height<1||width>480||height>480)return {};
  return {static_cast<uint32_t>(std::lround(width)),static_cast<uint32_t>(std::lround(height))};
}
- (BOOL)makeOwnContextCurrent {
  if(![NSThread isMainThread] || !self.openGLContext)return NO;
  [self.openGLContext makeCurrentContext];
  return CGLGetCurrentContext()==[self.openGLContext CGLContextObj];
}
- (MacDrawableResult)openWithPreset:(NSString*)preset {
  if(![NSThread isMainThread]||_pm||!preset)return MacDrawableResult::invalid_request;
  const char* value=[preset UTF8String];
  if(!value || (std::string_view(value)!="square"&&std::string_view(value)!="orbit"&&std::string_view(value)!="ribbons"))return MacDrawableResult::invalid_request;
  const auto size=[self drawableExtent];
  if(!size.Valid()||![self makeOwnContextCurrent])return MacDrawableResult::native_context_unavailable;
  [self.openGLContext update];
  GLint major=0,minor=0;GLboolean double_buffer=GL_FALSE;
  glGetIntegerv(GL_MAJOR_VERSION,&major);glGetIntegerv(GL_MINOR_VERSION,&minor);glGetBooleanv(GL_DOUBLEBUFFER,&double_buffer);
  if(major<4 || (major==4&&minor<1)||double_buffer!=GL_TRUE||glGetError()!=GL_NO_ERROR)return MacDrawableResult::native_context_unavailable;
  // Real native default framebuffer, never a CGL pbuffer or fake FBO.
  glBindFramebuffer(GL_FRAMEBUFFER,0);glDrawBuffer(GL_BACK);glReadBuffer(GL_BACK);
  glPixelStorei(GL_PACK_ALIGNMENT,1);
  if(glCheckFramebufferStatus(GL_FRAMEBUFFER)!=GL_FRAMEBUFFER_COMPLETE||glGetError()!=GL_NO_ERROR)return MacDrawableResult::native_context_unavailable;
  try{
    auto candidate=std::make_unique<PortableProjectM>();
    if(!candidate->Open(size,value))return MacDrawableResult::projectm_unavailable;
    _raw.resize(size_t(size.width)*size.height*4);_extent=size;_pm=std::move(candidate);_animate=false;
    return MacDrawableResult::ready;
  }catch(...){return MacDrawableResult::projectm_unavailable;}
}
- (BOOL)setAnimationEnabled:(BOOL)enabled {
  if(![NSThread isMainThread]||!_pm)return NO;
  _animate=enabled;return YES;
}
- (BOOL)selectPreset:(NSString*)preset transition:(BOOL)transition {
  return [NSThread isMainThread]&&_pm&&preset&&[preset UTF8String]&&[self makeOwnContextCurrent]&&_pm->SetPreset([preset UTF8String],transition);
}
- (BOOL)selectVerifiedOriginal:(const ocf::labs::OriginalPresetPaths&)preset transition:(BOOL)transition {
  return [NSThread isMainThread]&&_pm&&[self makeOwnContextCurrent]&&_pm->SetOriginal(preset,transition);
}
- (BOOL)renderPCM:(const float*)pcm count:(size_t)count rgba:(std::vector<uint8_t>&)rgba {
  if(![NSThread isMainThread]||!_pm||(!_animate&&count)||!ocf::labs::ValidStereoInput(pcm,count))return NO;
  // Fixed drawable proof only. Do not silently resize/recreate/fallback;
  // full-screen and native resizing need their own real acceptance later.
  const auto size=[self drawableExtent];
  if(size.width!=_extent.width||size.height!=_extent.height||![self makeOwnContextCurrent])return NO;
  if(!_pm->Render(pcm,count))return NO;
  glBindFramebuffer(GL_READ_FRAMEBUFFER,0);glReadBuffer(GL_BACK);
  glReadPixels(0,0,static_cast<GLsizei>(size.width),static_cast<GLsizei>(size.height),GL_RGBA,GL_UNSIGNED_BYTE,_raw.data());
  if(glGetError()!=GL_NO_ERROR || !ocf::labs::CopyReadback(size,_raw,rgba))return NO;
  [self.openGLContext flushBuffer];
  return YES;
}
- (void)drawRect:(NSRect)dirtyRect {
  // No implicit visual, timer or audio tap. Caller issues explicit native
  // frame requests only after context admission; do not render a substitute.
  (void)dirtyRect;
}
- (BOOL)closeProjectM {
  if(![NSThread isMainThread])return NO;
  _animate=false;
  if(_pm){if(![self makeOwnContextCurrent])return NO;if(!_pm->Close())return NO;_pm.reset();}
  _raw.clear();_extent={};return YES;
}
- (void)dealloc {
  // This private probe requires explicit close before detaching its drawable.
  // Do not silently destroy GL resources on the wrong owner/context.
  if(_pm && ![self closeProjectM])std::terminate();
}
@end
#endif
