# Windows ordinary-app ProjectM candidate — held

This is a source-only, no-publishing qualification of the ordinary Windows
player route. Ordinary Windows builds do not enable a visualizer from this
draft, and no installer or Store release is authorized. The candidate is
explicitly separate from real physical output: it uses the existing
`OCF_TEST_PACED_NULL_AUDIO` clock-paced native mixer endpoint so the Windows
hosted runner can exercise actual playback PCM without relying on an
available speaker. The exact candidate native export set must add only the
five optional PCM/analysis exports and the two explicit test-only exports;
production must never include the latter.

## Native evidence and candidate

- [Exact WGL attempt](https://github.com/ocfproject-org/ocf-app/actions/runs/52177747836/job/161347745809)
  compiled/linked ProjectM but the hosted driver lacked a modern WGL context.
  There is no legacy or fake renderer fallback.
- [Exact ANGLE proof](https://github.com/ocfproject-org/ocf-app/actions/runs/52182361980/job/161362591299)
  rendered 12 actual changing nonuniform ProjectM frames on the Microsoft
  Basic Render Driver, D3D11 WARP, OpenGL ES 3.0.
- [Exact Unicode texture proof](https://github.com/ocfproject-org/ocf-app/actions/runs/52185252905/job/161371938821)
  rendered 20,480/20,480 red pixels from a synthetic BMP under a non-ASCII
  cache root versus 0/20,480 once the texture was removed. It also rendered
  12 distinct real native frame hashes. This excludes the misleading
  placeholder-success case.

The candidate uses those same exact portability changes, pinning ProjectM
4967dc003e5206d7df3ff447287f7609c47d2343, evaluator
e8c311e86f4d8c082e96e02b6a33525034eee6d4, upstream vcpkg registry
7147ac1294ef9647e8679e1183ac440a5d0a63b7, ANGLE
d9fc4a372074b1079c193c422fc4a180e79b6636 (Chromium 7258 port2), and
libarchive 3.8.7 with the same pinned registry's exact source archive hash.
Only zlib-backed ZIP decoding is needed for this content, so default
additional archive features are disabled.

A separately linkable ProjectM DLL and exact EGL/GLES/archive dependencies
are staged under a strict candidate receipt. The proof rejects unexpected
files/symlinks/reparse points, DLL collisions with ordinary Flutter
dependencies, mismatched Dart flags, and attempts to reuse a renderer-marked
build directory for an ordinary package. The native runtime checks that
the required renderer/ANGLE/engine modules actually loaded from its own
executable directory and that real passive PCM/analysis and test endpoint
exports exist. No driver install, system DLL replacement, publisher key or
new ordinary capability.

The actual existing Flutter native window registers a PixelBufferTexture
with refcounted immutable RGBA frame leases. The render worker owns its
private hidden HWND/HDC EGL display identity, never Flutter's default
context. Native frames are announced through a generation-tagged platform
window message; callbacks never cross an unloaded Flutter engine.
The current candidate explicitly uses WARP; physical hardware ANGLE
performance and any fallback policy remain separate gates. Closing joins the
renderer before unregistering its texture and releasing its actual pack
lease. Fullscreen saves/restores the real window placement/style; the
display-idle behavior is a scoped thread lease, not a machine power setting.

## Exact original preset cache

Use the existing Flutter gallery/disclosure/five sources and translated
interface. Both exact upstream visual-content ZIPs must match their entire
size and SHA-256 before bounded ZIP parsing. WinHTTP disables redirects,
auto-authentication and cookies, keeps normal TLS certificate checks, and
accepts only the two exact codeload URLs. Windows Local AppData is resolved
through the native known-folder API; the app-owned visual cache is a
separate sibling outside portable library/backup data, with a separate
versioned local consent marker. A private exclusive pack lease prevents
concurrent writers. Every selected member is validated for exact count,
type, name, hash, size and aggregate expansion; safe content-addressed
preset storage retains the exact original UTF-8 display name and raw bytes,
while shader texture names remain exact. Wide-path reading, UTF-8 texture
scan and bounded memory decoding are preserved. Reopen revalidates both
retained outer archives and every expanded member's exact bytes, not an
untrusted editable cache manifest. Cache modification fails closed.

Actual gallery removal explicitly closes its native reader first; listening
and consent remain unchanged, and a later explicit startup can download
again. Original presets/textures are not bundled or mirrored, and the
candidate does not fetch music or use a microphone. The original rendering
fallback only restores known numbered equation continuations in memory
after actual raw preset rejection.

## Actual acceptance

The no-publishing Windows hosted workflow pins the Flutter SDK and all
native inputs, first builds the ordinary unmarked app (no renderer or test
exports), builds a separate candidate, checks the native prefix/package
bytes and actual native export set, and drives actual app.main/Now Playing
with a synthetic 201/205 Hz stereo WAV through the real paced mixer
endpoint. It checks consent refusal/no implicit download, full cache,
actual Flutter texture ID and native frame hashes, all five visual sources,
measured stereo, chosen original preset and rotation, actual Windows
fullscreen/restoration, pause/resume, close preserves playback, and safe
remove/re-download. The distinct full-catalog native route draws all 552
presets using the complete texture cache; cold reopen verifies zero network
starts and persisted consent/history, and altered cache bytes fail closed.
Cold zero-network-start proof is not a network-disconnected test.

Before merging or ordinary release: verify full actual package and
portable/Setup identity, previous locale/backup/settings parity, actual
physical Windows audio endpoint and hardware GPU (plus WARP fallback
performance if authorized), real device lifecycle/output changes and
accessibility. Verify all renderer/evaluator/ANGLE/libarchive dependencies'
complete licenses, corresponding source and patch/relinkability/notice
materials. The current test prefix includes the exact source patch and
initial notice inventory but is not a license-complete distribution.
The ordinary feature flag remains off, no release note/version reservation,
installer, signature, provider upload or main merge.
