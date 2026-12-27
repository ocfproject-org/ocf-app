// SPDX-License-Identifier: Apache-2.0
// Disposable no-secret simulator proof only: no product capability or audio access.
#import <UIKit/UIKit.h>
#import <OpenGLES/EAGL.h>
#import <OpenGLES/ES3/gl.h>
#include <projectM-4/projectM.h>
#include "../../labs_projectm_presets.h"
#include <array>
#include <cmath>
#include <cstdint>
#include <set>

namespace {
constexpr int width = 160, height = 128;
struct RenderProbe {
  EAGLContext* context = nil;
  GLuint fbo = 0, target = 0;
  projectm_handle engine = nullptr;
  bool rejected = false;
  ~RenderProbe() {
    if (engine) projectm_destroy(engine);
    if (fbo) glDeleteFramebuffers(1, &fbo);
    if (target) glDeleteTextures(1, &target);
    [EAGLContext setCurrentContext:nil];
  }
  bool open() {
    context = [[EAGLContext alloc] initWithAPI:kEAGLRenderingAPIOpenGLES3];
    if (!context || ![EAGLContext setCurrentContext:context]) return false;
    glGenTextures(1, &target);
    glBindTexture(GL_TEXTURE_2D, target);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, width, height, 0,
                 GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glGenFramebuffers(1, &fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0,
                           GL_TEXTURE_2D, target, 0);
    if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE)
      return false;
    engine = projectm_create();
    if (!engine) return false;
    projectm_set_window_size(engine, width, height);
    projectm_set_fps(engine, 30);
    projectm_set_preset_locked(engine, true);
    projectm_set_preset_switch_failed_event_callback(engine,
      [](const char*, const char*, void* p) {
        static_cast<RenderProbe*>(p)->rejected = true;
      }, this);
    projectm_load_preset_data(engine, ocf::labs::kSquare, false);
    return !rejected;
  }
  bool frame(unsigned index, uint64_t& hash) {
    std::array<float, 1024> pcm{};
    for (unsigned i = 0; i != 512; ++i) {
      double t = (index * 512.0 + i) / 48000.0;
      pcm[i * 2] = static_cast<float>(.1 * std::sin(6.28318530718 * 201 * t));
      pcm[i * 2 + 1] = static_cast<float>(.1 * std::sin(6.28318530718 * 205 * t));
    }
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glViewport(0, 0, width, height);
    glClearColor(0, 0, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    projectm_pcm_add_float(engine, pcm.data(), 512, PROJECTM_STEREO);
    projectm_opengl_render_frame(engine);
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    std::array<uint8_t, width * height * 4> pixels{};
    glReadPixels(0, 0, width, height, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());
    hash = 1469598103934665603ull;
    unsigned lit = 0, varying = 0;
    for (unsigned i = 0; i != pixels.size(); i += 4) {
      if (pixels[i] || pixels[i+1] || pixels[i+2]) ++lit;
      if (pixels[i] != pixels[0] || pixels[i+1] != pixels[1] ||
          pixels[i+2] != pixels[2]) ++varying;
      for (unsigned c = 0; c != 3; ++c) hash = (hash ^ pixels[i+c]) * 1099511628211ull;
    }
    NSLog(@"OCF native frame %u hash %llu lit %u varying %u", index,
          static_cast<unsigned long long>(hash), lit, varying);
    return !rejected && glGetError() == GL_NO_ERROR &&
           lit > width * height / 4 && varying > width * height / 100;
  }
};
bool runProbe() {
  RenderProbe probe;
  if (!probe.open()) return false;
  std::set<uint64_t> distinct;
  for (unsigned i = 0; i != 12; ++i) {
    uint64_t hash = 0;
    if (!probe.frame(i, hash)) return false;
    distinct.insert(hash);
    [NSThread sleepForTimeInterval:0.045];
  }
  return distinct.size() > 3;
}
}
@interface OCFNativeProbeApp : UIResponder <UIApplicationDelegate>
@property(strong, nonatomic) UIWindow* window;
@end
@implementation OCFNativeProbeApp
- (BOOL)application:(UIApplication*)app didFinishLaunchingWithOptions:(NSDictionary*)options {
  self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
  self.window.rootViewController = [[UIViewController alloc] init];
  [self.window makeKeyAndVisible];
  dispatch_async(dispatch_get_main_queue(), ^{
    BOOL passed = runProbe();
    NSString* marker = passed ? @"PASS: actual ProjectM rendered changing nonuniform pixels\n" :
                               @"FAIL: actual ProjectM did not pass frame verification\n";
    NSLog(@"%@", marker);
    NSURL* home = [[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory
                                                        inDomains:NSUserDomainMask].firstObject;
    [marker writeToURL:[home URLByAppendingPathComponent:@"probe-result.txt"]
              atomically:YES encoding:NSUTF8StringEncoding error:nullptr];
  });
  return YES;
}
@end
int main(int argc, char** argv) {
  @autoreleasepool {
    return UIApplicationMain(argc, argv, nil, NSStringFromClass(OCFNativeProbeApp.class));
  }
}
