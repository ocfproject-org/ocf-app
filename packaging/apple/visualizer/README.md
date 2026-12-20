# Private macOS Eyes Open probe

No store, signing, release artifacts, preset downloads, application launch,
or iOS changes. The probe has two separate gates:

1. The runtime builds real projectM 4.1.8 at
   `4967dc003e5206d7df3ff447287f7609c47d2343` with its pinned evaluator.
   The encoded patch is the exact, SHA-256-verified explicit final framebuffer
   backport to that LGPL-2.1-or-later source; decode before reviewing. It keeps
   the pre-existing default-framebuffer entry point. The temporary CGL
   executable links only that privately built projectM, checks its runtime
   version, renders a built-in OCF preset on a dedicated worker using
   synthetic stereo samples, and verifies the composited pixels after
   conversion to Flutter-compatible top-down opaque BGRA.
2. The actual macOS Flutter runner builds and links with the Core Video
   texture bridge off, then on. Neither build inserts a viewer, changes
   playback, or contains the projectM dylib. The CI probe is not an
   installer or evidence of visualizer support in the actual app.

If hosted CGL is unsupported, the job must fail rather than report an
alternative renderer as macOS verification. After both gates pass, wire
the proven worker to the registered Flutter texture, test with ordinary
Now Playing and a real audio sink, and verify packaged lifecycle, preset
inventory, and both supported CPU architectures before a release claim.

## Opt-in app wiring candidate

The worker job also compiles the existing Now Playing tile with a separate
macOS-only Dart flag, then compiles/links the enabled Runner channel, CGL
worker, and passive OCF post-mix tap against the same pinned projectM.
The native job exercises those exact renderer entry points on separate
serial OS threads, checks invalid sizes/PCM/presets, switches a built-in
preset while paused, and rejects missing final pixels. This is not an
installed macOS media test and does not switch on the public app.

After that host compile and native smoke are green, link the private
candidate only, stage its exact dylib family in Contents/Frameworks, then
exercise a clean test profile via normal Library playback and the actual
Now Playing UI. Check inline drawing and fullscreen, paused preset
preview, Reduce Motion/scroll suspension, rapid close/reopen and matching
track/position after exit. Verify with a known stereo FLAC and an actual
audio sink. Treat the built-in preset result as a limited acceptance
stage: the full Original catalog, offline caching and preset preferences,
packaged app verification, and Apple store review remain separate.

The hosted Original fixture retrieves only the two fixed upstream archives,
requires their exact lengths and digests, rejects malformed/aliased files
and oversized expansion, and stages the complete 552-preset/67-texture
catalog inside the smoke job's temporary directory. The actual macOS app
worker must render one known Original and return to a built-in. No stock
assets are bundled or transferred out of that scratch directory. This is
a driver probe, **not** an app first-use download, installed cache, consent
or gallery claim. The actual macOS UI continues to offer only the tested
built-in path until its verified-cache/consent channels are implemented.

The private gallery build now defines both `OCF_MAIN_PROJECTM_MACOS` and
`OCF_LABS_ORIGINAL_MOTION`. The existing shared Start/Not now dialog is
the only route that saves consent; the cache lives below the app-private
macOS Application Support path. Dart verifies selected bytes, handing only
an exact catalog key through the existing native channel. Swift rechecks
consent and derives the paths locally. Fullscreen continues to reuse the
same registered Flutter texture and post-mix audio tap.

The no-sign hosted check compiles this candidate; it is not a first-use UI
test. If a separate authorized sandboxed Debug launch needs outbound
access, use `macos/Runner/EyesOpenPrivateDebug.entitlements` for that
candidate only; do not change default Release/DebugProfile entitlements
or upload anything. First test a fresh profile: Not now performs no
download; Start shows progress and a real Original; disabling egress
then reopening uses the cache with no re-prompt. Switch full screen and
return to the same playing FLAC; also test Reduced Motion, select
different preset, quit/relaunch, and no audio plumbing when the feature
flag is off. Close all test jobs and delete disposable assets/profiles.
