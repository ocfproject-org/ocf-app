# Windows ProjectM Flutter texture bridge candidate (unwired)

Stacked on the independently reviewed native host candidate #463. This adds
source and actual pinned Flutter C ABI compile/ownership checks, not a normal
runner integration, package flag, user-facing channel or availability claim.
Existing App Windows reminder/native runner code and Apple holds/signing are
not touched. The hosted Windows native context was previously unavailable,
so no real Windows user-facing visualizer playback is claimed.

The exact Flutter SDK revision already used by App (`3.50.1`,
`ae9b586f34a8443573f82ef57c3bf914a908cbf7`) provides the
[public pixel-buffer/texture registrar contract](https://github.com/flutter/flutter/blob/ae9b586f34a8443573f82ef57c3bf914a908cbf7/engine/src/flutter/shell/platform/common/public/flutter_texture_registrar.h).
The pinned [Windows engine implementation](https://github.com/flutter/flutter/blob/ae9b586f34a8443573f82ef57c3bf914a908cbf7/engine/src/flutter/shell/platform/windows/external_texture_pixelbuffer.cc)
reads the actual RGBA bytes and invokes the descriptor's release callback
when the copy completes. It also supports asynchronous texture unregister
completion. The two exact header files are staged in disposable test work
space from the pinned official revision, verified SHA-256, never bundled
as an alternate Flutter engine or substitute renderer.

`PixelLeasePool` keeps each actual immutable native frame alive with an ABI
pixel descriptor until the engine release callback. At most three descriptors
can be outstanding, malformed extent/buffer rejects and an abnormal stalled
engine cannot grow the queue indefinitely. The ownership-only test uses
small explicit byte fixtures, checks retention, release and owner-teardown
lifetime with the real pinned C ABI headers; it does not render.

`WindowsTextureBridge` takes an actual Flutter registrar/API injection for the
future real runner, and owns the real WGL renderer worker. It starts native
context asynchronously, registers **only after** a real native frame exists,
uses a stable returned texture ID for all typed frame/pause/preset requests,
marks only new immutable frames, and on unsupported/failed context does not
register a placeholder or substitute renderer. It accepts only the existing
built-in or verified original catalog contract. Close stops the native worker,
marks callback state closed and retains the registrar's callback state until
async unregister completion; prior in-flight frame leases independently own
their actual bytes. Reopen is rejected until that previous unregister completes,
preventing native ID reuse ambiguity. Caller still must retain the registrar
until completion and schedule shutdown off the UI if native teardown may block.
The candidate worker never opens an audio device; the future method channel
must use the existing bounded stereo tap, correct texture ID and type checks.

Hosted candidate test compiles this exact bridge against the official Flutter
headers, uses a **mock registrar solely for protocol/ownership checking** and
never substitutes the renderer. If real native context is unavailable verify
zero registered textures and fail closed. The native probe reports a bounded
context failure-stage identifier (bootstrap/pixel format/GLEW/extension/
pbuffer/core/default framebuffer) rather than a generic unverified result;
no private driver identity or audio data is collected. If a supported native context
exists exercise real ProjectM first frame, stable texture/actual preset result,
close/unregister fence and still-valid native frame lease. Neither result is
actual installed Flutter engine/package/runtime acceptance. No new App flags
or default renderer selection are changed. Future runner integration must
use real Flutter plugin registrar and method channel, avoid blocking UI on
close, native actual-device frame verification, exact verified Original pack
cache and versioned motion consent, and separate measured/passive ABI/visual
source admission before user-facing availability. Existing inline/fullscreen
Dart tile owns a single texture and playback never depends on this bridge.

Apple follow-up blocker is concrete: [Apple's offscreen OpenGL guide](https://developer.apple.com/library/archive/documentation/GraphicsImaging/Conceptual/OpenGL-MacProgGuide/opengl_offscreen/opengl_offscreen.html)
explicitly excludes pixel buffers from the OpenGL 3.2 core profile and
recommends FBOs. The pinned ProjectM4.1.8 public API renders to the default
framebuffer, not an arbitrary interop FBO, and its CMake rejects GLES on
Apple. Windows WGL pbuffer cannot be copied into macOS as supported behavior.
A reviewed compatible offscreen-FBO ProjectM backend/Metal interop migration
or substantive Metal port with actual native Apple proof is required. Pinned
macOS ABI compile and paced-null native engine evidence are independent,
not proof of a native Apple visualizer or Store acceptance.
