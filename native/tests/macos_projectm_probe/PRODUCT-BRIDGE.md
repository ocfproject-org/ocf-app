# Native ProjectM cross-platform product interface (held)

This plan preserves the existing Dart `LabsProjectMInline` (Now Playing)
and `LabsProjectMViewer` routes. It does not claim that any new desktop
installer includes the feature. iOS candidate #573 and Windows #572/#575
are separate proof lanes; this macOS source has no admitted product flag.

## One cross-platform native contract

| Channel / call | Required actual behavior |
|---|---|
| `org.ocfproject.ocf.labs/visualizer`, `available` | Match explicit platform-specific Dart/native package flags, exact linked renderer and all required engine exports. Missing/renderer-free package hides controls. |
| `open(width,height,preset)` | Bound dimensions to 1–1080; allow only existing three authored IDs; explicit original-motion consent first. Return actual registered Flutter texture only after native context and initial frame exist. |
| `state(id,animate,keepScreenOn)` | One renderer per viewer; no frame work when held, scrolled off, app inactive or Smooth flow. Keep display awake only through scoped full-screen lease. |
| `pcm(id,samples)` | Accept actual Float32List <=1024 finite stereo samples from existing read-only engine tap or explicitly selected silent visual-source generator. No microphone, audible output, audio-session ownership, or artificial substitute for Audio. |
| `setPreset(textureId,preset)` and `setPackPreset(textureId,name)` | Bound/validate selection; resolve name solely through verified cache, never a caller pathname. Preserve original bytes; only on raw preset rejection use existing exact numbered-expression compatibility fallback. Preserve current renderable scene on rejection. |
| `close(id)`, `surfaceFailed(id)` | Stop/join render owner, release texture only when raster-reader lifetime is safe; acknowledge close only after retained cache lease is gone. Late work never touches new renderer or audio. Failure leaves playback alone. |
| `org.ocfproject.ocf.labs/milkdrop` | Existing status/download/lastOriginal/rotation/remember/remove calls; exact pinned 552 and 67 textures, bounded HTTPS/no redirects/whole SHA, safe extraction, cache verify/offline, no bundle/mirror. Explicit close-before-remove rather than deleting in-use textures. |
| `org.ocfproject.ocf.labs/original-motion` | Existing separate versioned local acceptance; no cache/history/backup-derived consent. |

Reuse current Dart Audio/Independent/Focus reference/Measured/Smooth flow
logic and existing translations, not a substitute UI. Native FFI is the
existing `OCF_LABS_VISUAL_AUDIO` and `OCF_LABS_CONTINUOUS_ANALYSIS` flags;
the five exact additional exports must be included only by an admitted
platform-specific package, never inferred from the compiled renderer alone.

## macOS adapter

- `macos/Runner/MainFlutterWindow.swift awakeFromNib` has the actual
  Flutter view controller engine, messenger and texture registry. Candidate
  registration must use that same engine, not an independent Flutter view.
- Reuse #573's Foundation/CryptoKit pack validator, original consent and
  common Apple bridge once it passes actual iOS tests. Factor shared source
  into `native/apple` referenced by both Xcode targets rather than copying
  independent mutable pack implementations. Native bridge initialization
  accepts the existing messenger/texture registry; iOS application
  registrar and macOS engine are different adapters.
- Shared native texture holder returns retained immutable CVPixelBuffer;
  Mac renderer uses the separate verified CGL GL4 core context with the
  offscreen host FBO patch. Render on one serial owner, publish only an
  immutable BGRA buffer, drain on window/app inactivity and teardown.
  `NSProcessInfo.beginActivity(options: .idleDisplaySleepDisabled)` /
  endActivity owns the keep-screen-on lease; do not override machine power
  settings. Retain the user's prior fullscreen/window state.
- Current macOS Release has outbound network client entitlement. The
  debug/profile candidate must separately prove permitted outbound pack
  retrieval and never add broad file/network/server privileges merely to
  make a diagnostic pass.
- Build a separately linked, universal arm64/x86_64 renderer library/
  framework with exact source + license notices and per-architecture
  runtime export proof, not static-copy convenience. Verify physical Intel
  and Apple Silicon paint/readback, installed real Flutter app, signed
  direct distribution and Mac Store compatibility/relinkability separately.

## Windows adapter

- `windows/runner/flutter_window.cpp OnCreate` owns actual Flutter engine/
  messenger and texture registrar. Attach to this instance; in `OnDestroy`
  stop/join renderer and unregister texture before resetting the Flutter
  controller. Worker never invokes destroyed window/engine pointers.
- Native `flutter::PixelBufferTexture` callback returns a
  `FlutterDesktopPixelBuffer` with a heap lease retaining immutable frame
  storage for the engine's specified release callback. Keep only one
  newest frame; renderer/texture registration stay alive until unregister
  completes. Post a bounded platform-thread frame notification with a
  generation ID, not a raw object pointer; stale notification is ignored.
- #572 verified actual native ANGLE GLES3 D3D11 WARP after hosted WGL lacked
  modern context. Use that exact pinned, private ANGLE implementation,
  not Flutter's renderer/context and not a machine-wide OpenGL driver.
  Test hardware D3D11 and an explicit real WARP fallback independently;
  do not claim physical GPU performance from hosted software proof.
- Windows user-private storage is resolved using a known-folder/private
  app-data path, Unicode wide paths from the start. Use the existing
  verified original archive policy; WinHTTP bounded request with redirect
  rejection, SHA via BCrypt, pinned libarchive/ZIP parser. Reject reparse
  points, symlinks, hardlinks, collisions, unsafe Windows file names,
  expansion and invalid archive identities. Use safe content-addressed
  preset filenames if needed without changing display names. Textures
  must retain exact names required by original shaders. Never use a
  global temp workaround or an ASCII-only profile requirement.
- #575-specific qualification checks the subtle upstream Windows narrow
  filename conversion in FileScanner/TextureManager: decode exact
  texture bytes from wide paths into the same SOIL2 memory loader.
  Require real known-texture pixels vs missing-texture placeholder, then
  all presets and actual pinned texture references on Unicode app-data.
  Use exact raw preset bytes through projectM stream parser and existing
  compatibility fallback; no arbitrary user path passed through channel.
- Use dynamic separately linkable renderer/ANGLE DLLs attached to the
  existing Windows binary packaging capability; verify exact native
  symbols, full library/dependency inventory, architecture, licenses,
  corresponding source/build materials and portable/Setup payload
  byte equality. No direct product flag until actual installed portable
  and Setup route/upgrade smoke, no installer replacement by this proof.

## Actual app acceptance on every target

Start from ordinary Play home with a synthetic single-source stereo WAV,
choose Library/Quick Play, start playback, decline original-motion
disclosure (no download/texture/PCM tap), explicitly start visuals,
verify exact 552/67 acquisition, original motion and named gallery,
rotation and persisted settings. Exercise all five sources including
actual measured synthetic 201/205 Hz, uncertainty/seek/layer loss,
pause/resume visual and audio independently, inline/fullscreen,
scroll visibility, accessibility/reduce motion, close/reopen and route/
window/app interruption. Compare actual native frame hashes and
playback/timing; known texture vs placeholder and complete original
catalog render, corrupted/missing cache rejected, offline reopen without
download, explicit remove/reacquire. Verify same current ordinary
unmarked behavior and previous locales/settings; prove physical device/
GPU/output separately from hosted/Simulator tests.

No release notes or public capability claim until verified actual
product scope. Source-only, unsigned native render proof is insufficient
for product release, especially Apple's distribution LGPL/relinkability
and physical GPU/device gates.
