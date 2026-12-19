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
