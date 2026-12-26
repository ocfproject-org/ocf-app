# Private macOS ProjectM drawable compatibility proof

This isolated source candidate is **not** a macOS or iOS feature admission. It
is never linked by the normal App/Flutter runner or Store build, does not
change the platform catalog, and cannot emit a production capability signal.
The existing Windows candidate remains fail-closed where native WGL is
unavailable. No renderer substitute is acceptable.

## Exact stable dependency and real drawable

The proof uses the same reviewed upstream ProjectM 4.1.8 code pin
`4967dc003e5206d7df3ff447287f7609c47d2343`, evaluator pin
`e8c311e86f4d8c082e96e02b6a33525034eee6d4`, portable C ABI, and existing
built-in presets. It uses a macOS AppKit NSOpenGLView, explicitly requesting a
4.1 core accelerated double-buffered native context. Stable
`projectm_opengl_render_frame` renders to that real default framebuffer.
A CGL pbuffer is not an appropriate core-profile substitute.

The separate native executable opens a tiny disposable fixed-size window,
renders only synthetic passive stereo samples using actual ProjectM, reads
real GL_BACK RGBA into memory, tests spatially different actual pixels and
preset changes, rejects unknown presets and live PCM while animation input
is paused, allows an explicit no-PCM still request, then closes and reopens
the native owner. It creates no media file and captures no desktop pixels.
A zero-sample request can still advance ProjectM's render clock; this test
does not establish production pause/frozen-frame behavior. A missing native
context reports exit 77 and **no runtime verification**. Any actual renderer
or pixel-proof failure is a failure, not a successful simulated image.

The standalone workflow uses an exact detached source checkout and two build
threads. It does not install or publish any dependency, app, image or asset.
No production view registration, asset import/download, main channel, app
flags, signing, native audio-device capture or playback is introduced. The
bounded native backing extent is at most 480 x 480; resizing/fullscreen,
retained texture delivery and switching between those forms need actual
later integration tests. An actual private-compatible drawable is not
evidence of Store eligibility or physical-device performance.

## Durable Apple path

Official sources reviewed:

- [Stable upstream release](https://github.com/projectM-visualizer/projectm/releases/tag/v4.1.8)
  and [stable render API](https://github.com/projectM-visualizer/projectm/blob/4967dc003e5206d7df3ff447287f7609c47d2343/src/api/include/projectM-4/render_opengl.h).
- The [official macOS music plugin](https://github.com/projectM-visualizer/frontend-music-plug-in/blob/2dd2df3b6cf1f040596a0e511f39c9e185765a11/src/iprojectM_mac.mm)
  uses a native drawable. Apple's [offscreen rendering guide](https://developer.apple.com/library/archive/documentation/GraphicsImaging/Conceptual/OpenGL-MacProgGuide/opengl_offscreen/opengl_offscreen.html)
  documents the deprecated pbuffer and core-profile restriction.
- [Apple OpenGL migration guidance](https://developer.apple.com/library/archive/documentation/GraphicsImaging/Conceptual/OpenGL-MacProgGuide/opengl_intro/opengl_intro.html)
  and [Metal/OpenGL interoperability](https://developer.apple.com/documentation/Metal/mixing-metal-and-opengl-rendering-in-a-view)
  describe deprecated OpenGL and migration, not a native Metal ProjectM engine.
- Flutter [macOS platform views](https://docs.flutter.dev/platform-integration/macos/platform-views)
  API permits a native AppKitView; actual same-instance resize, fullscreen,
  platform-owner scheduling and lifecycle still need integration validation.
- Apple's [App Review Guidelines 2.5.1](https://developer.apple.com/app-store/review/guidelines/)
  and [Developer agreement](https://developer.apple.com/support/terms/apple-developer-program/apple-developer-program-license-agreement/)
  require current platform/SDK compliance; deprecated rendering must not be
  assumed eligible. This document makes no Store eligibility determination.
- Development upstream [4.2 render API](https://github.com/projectM-visualizer/projectm/blob/666e06826a44817cf593e86b6a18e9b66394a566/src/api/include/projectM-4/render_opengl.h)
  contains an explicit FBO entry point, but is not the pinned stable release.
  That entry point is still OpenGL, not Metal. No unreleased dependency is
  downloaded or used by this candidate.
- Upstream [Metal/Vulkan tracking issue](https://github.com/projectM-visualizer/projectm/issues/683)
  remains open. The stable code's supported GLES builds are Linux/Android;
  Apple's [OpenGLES](https://developer.apple.com/documentation/opengles)
  supports 3.0 rather than upstream's current GLES 3.2 target.

A reviewed stable FBO API may enable bounded native interop on macOS, but
Metal-compatible output and actual installation/admission must be separately
validated. iOS needs a real supported backend or a substantive reviewed Metal
port, including shader/equation behavior, texture sampling, native render
clock, pause/resume, fullscreen, verified Original pack/credits, audio-passive
measured modes, performance and physical-device gates. Never replace ProjectM
with generic graphics or advertise it on unsupported platforms.
