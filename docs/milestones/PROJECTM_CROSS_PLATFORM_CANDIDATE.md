# Windows and Apple ProjectM parity: native candidate, not feature admission

Source starting point: App main `a0eb0d732fa7e0ae66e9a04dbb2458a790dc70e7`;
Apple inventory at #459 `75bf09b5776c48cea7a9852b8b16419d60a8297e`,
[`APPLE_PLATFORM_PARITY_ROADMAP.md`](https://github.com/ocfproject-org/ocf-app/blob/75bf09b5776c48cea7a9852b8b16419d60a8297e/docs/milestones/APPLE_PLATFORM_PARITY_ROADMAP.md).
Neither platform's existing native/signer/release readiness flags are changed.
No Windows or Apple Visualizer tile is newly exposed. No actual native Win/Mac
package, signing, production renderer or physical-device acceptance is claimed.

## Existing exact implementation and limits

- `native/labs_projectm_surface.cpp`: Android EGL/GLES3 ANativeWindow, actual
  projectM C API. `linux/runner/ocf_linux_visualizer.cc`: independent
  surfaceless EGL/GLES3 pbuffer, actual projectM, top-down opaque RGBA copied
  into Flutter pixel texture, one texture reused for inline/fullscreen.
- `native/CMakeLists.txt`: passive `OCF_LABS_VISUAL_AUDIO`, contiguous
  `OCF_LABS_CONTINUOUS_ANALYSIS` flags are independent and normally OFF;
  Android projectM source switch refuses non-Android. Linux package admits
  its independently pinned renderer and optional analysis symbols.
- `lib/labs_projectm_session.dart`, `lib/labs_measured_stereo.dart`, and
  `lib/main.dart`: explicit Android/Linux admission, active playback and
  engine required; measured options are independently admitted. Optional
  measured tap resolves real FFI symbols and rejects ambiguous/nonunique/lost
  stereo pair; visuals do not write PCM to the audio engine. Existing
  independent/reference/smooth source choices and lifecycle remain intact.
- Windows runner and Apple native hosts have no corresponding admitted
  ProjectM texture/cache/channel or measured package path. Existing original
  pack load/rotation/cache/opt-in motion warning must be preserved, not
  imported from a backup or replaced by a generic drawing.

## Primary-source basis and backend choice

The App pins the **actual** ProjectM 4.1.8 renderer
`4967dc003e5206d7df3ff447287f7609c47d2343` and evaluator
`e8c311e86f4d8c082e96e02b6a33525034eee6d4`. Its pinned
[OpenGL C API](https://github.com/projectM-visualizer/projectm/blob/4967dc003e5206d7df3ff447287f7609c47d2343/src/api/include/projectM-4/render_opengl.h)
provides single-frame OpenGL render, not a Metal renderer or arbitrary
framebuffer output API. Its [CMake config](https://github.com/projectM-visualizer/projectm/blob/4967dc003e5206d7df3ff447287f7609c47d2343/CMakeLists.txt)
allows GLES3 on Linux/Android, refuses that mode on Apple, and uses desktop
OpenGL for Windows/macOS with GLEW required on Windows. The candidate never
substitutes another renderer or a synthetic visual if the native context
cannot be created.

Windows candidate uses a hidden scratch WGL context exclusively for extension
bootstrap, then a single-buffer **native WGL ARB pbuffer** and core OpenGL 3.3
context. Microsoft documents [context lifetime and pixel format](https://learn.microsoft.com/en-us/windows/win32/opengl/rendering-contexts),
[setting the window/device pixel format](https://learn.microsoft.com/en-us/windows/win32/api/wingdi/nf-wingdi-setpixelformat)
and thread-bound [current context operations](https://learn.microsoft.com/en-us/windows/win32/opengl/rendering-context-functions).
No desktop capture, screen recording, visible temporary window, OpenGL1.1
fallback, D3D imitation, injected network content or audio output. Actual
GL availability depends on native driver/context; candidate fails closed
when WGL_ARB_pbuffer/core context is unavailable. GLEW is the official 2.2.0
generated release source, SHA-512 pinned to Microsoft vcpkg
[`81e24190` port](https://github.com/microsoft/vcpkg/blob/81e24190eaa3894eaede06ba674a6d2bb50d4720/ports/glew/portfile.cmake).
Build its real shared library with normal toolchain security settings,
without a fake library or upstream legacy no-security-check build flags.
No third-party software is installed on the user's machine by this candidate.

Apple officially [deprecated OpenGL on macOS](https://developer.apple.com/library/archive/documentation/GraphicsImaging/Conceptual/OpenGL-MacProgGuide/opengl_intro/opengl_intro.html)
and [OpenGL ES on iOS](https://developer.apple.com/library/archive/documentation/3DDrawing/Conceptual/OpenGLES_ProgrammingGuide/Introduction/Introduction.html).
[Apple's Metal/OpenGL interop guide](https://developer.apple.com/documentation/Metal/mixing-metal-and-opengl-rendering-in-a-view)
explains shared CVPixelBuffer interoperability as a migration route, **not** a
native Metal implementation of ProjectM or proof of Store acceptance. A
macOS desktop GL ABI candidate can be built (this workflow explicitly tests
only compile/link/version and source contract, no GL context), but an actual
native texture/runtime gate and supported graphics integration are still
required. iOS pinned GLES build is unsupported, and a safe actual Metal
renderer integration requires a substantive reviewed upstream/host backend
port or new vetted compatible pin; do not turn on flags to hide that gap.

## New isolated candidate source

`native/labs_projectm_portable.*` wraps the **real** pinned C API (already-current
context supplied by platform), exact runtime version, known built-in presets,
accepted original catalog identity, bounded 480px extent, finite interleaved
stereo copies and immutable bounded source-file compatibility repair.
Original preset lookup accepts only the caller's already-verified catalog in
exact app-private `.milkdrop-active-v1/Milkdrop-Original` with matching
`textures` directory, regular canonical paths, exact filename and known pack
limits; no arbitrary URL/path or unverified import. A platform pack verifier,
Unicode path behavior with actual original pack, offline persistence, asset
integrity and consent still require Windows/Apple end-to-end gate. Existing
Linux/Android implementations are unchanged, not silently refactored.
`CopyReadback` only flips actual raw GL RGBA rows to top-down opaque RGBA as
Linux does; it does not create visual content.

`labs_projectm_wgl.*` is a synchronous native context-owner candidate.
`labs_projectm_wgl_worker.*` provides the real same-thread render lifecycle
for future Flutter texture adapter: one owned worker/context, one bounded
latest PCM buffer and latest immutable shared frame, no UI/audio thread GL,
no queued PCM when paused, discard obsolete in-flight frame on pause epoch,
explicit preset still/acceptance, close and reopen. The standalone actual
WGL probe exercises native ProjectM built-ins, readback, worker pause/resume,
selection, immutable prior frame lifetime and teardown when a native context
exists. **No App feature exposure** is inferred from an isolated proof.

`.github/workflows/visualizer-native-candidate.yml`/`native/visualizer_candidate`
are standalone test-only builds, not normal product CMake or packaging. They
verify ProjectM/evaluator pins; Windows separately verifies GLEW release hash,
compiles actual WGL code, tests pinned ABI and conditionally actual native
pixel readback. Windows without a supported native GL context explicitly
reports `runtime_verified=false` and fail-closed; a compiling candidate or
that unavailable result is not a renderer success. macOS compiles/links the
actual pinned desktop GL ABI and pure contract only. Both candidates exercise
the actual native engine test-only paced-null backend with optional passive
PCM and analysis symbols, isolated synthetic stereo test signal, native clock,
pause, seek, source invalidation, resume; no physical audio output and no
production ABI or package changes. Existing pure PCM/analysis/compatibility
regressions run as native compiled tests. No protected audio or presets are
fetched for this proof. Runtime candidate licenses/credits must be carried
into future distributable packages: projectM LGPL source/relink compliance,
evaluator and third-party notices from existing staged source, GLEW license
notices, and the already reviewed offline pack notices, not omitted or
assumed by source-only proof.

## Local source verification

The reusable C++ wrapper and contract test compiled, linked and passed against
an existing exact previously verified ProjectM 4.1.8 Linux library and
pinned evaluator (runtime ABI query confirmed), without creating a graphics
context. The isolated App candidate-only native engine built with both passive
PCM/continuous-analysis flags and explicit test paced-null backend: actual
synthetic stereo PCM and measured 201/205 Hz carrier test passed, including
source invalidation on pause/seek, fresh result after resume, and continued
playback when visual consumers are disabled. No physical audio or GPU work.
Hosted Windows first attempt compiled the actual pinned ProjectM/GLEW,
portable ABI check and WGL worker/probe. A pre-existing analysis transport
fixture then used two approximately 512 KiB queue objects simultaneously on
the Windows default 1 MiB executable stack (`0xC00000FD`); the test now uses
the same heap ownership pattern as production, retaining every queue size and
assertion without expanding the executable/worker stack or changing engine
behavior. The local transport regression passed after that test-only change.
Native WGL runtime and macOS build/runtime candidate results remain separate
gates; a failed measured regression does not conceal an independent native
context result.

## Remaining real admission gates

1. Windows: native Flutter texture registrar bridge using bounded immutable
   RGBA lifetime, actual renderer method channel with same IDs and
   rejection/error semantics, reuse same texture inline/fullscreen,
   accessible controls and actual lifecycle. Connect the existing bounded
   passive audio copy and optional measured analysis only after verifying
   package/native capability marker and real engine symbols independently.
   Add verified app-private original pack cache, exact credits/license,
   Unicode preset source/path handling, versioned motion warning and local
   selection/rotation persistence; no arbitrary pack import. Actual Windows
   physical context/render proof and native package/installed app gate.
2. macOS: actual supported native graphics/texture lifetime proof before
   considering separate desktop compatibility bridge; check modern Apple
   hardware/SDK, source clock, cache, package/native symbols and actual
   installed behavior. Keep current Apple holds. iOS: approved actual
   Metal-compatible renderer dependency/port and actual native proof; no
   unsupported GLES switch and no generic replacement.
3. Both: actual open/start/play/stop/pause/resume/reopen/inline/fullscreen,
   keyboard/accessibility, device resource release, platform pack/license
   admission, original preset identity, optional smooth/independent/reference
   and measured stereo ambiguous/multi-layer/source loss semantics, and
   playback clock/audio equality. No user-visible options until package,
   renderer, passive audio and user entry proof all agree. No signing, Store
   change, upload, public release or protected merge in this lane.
