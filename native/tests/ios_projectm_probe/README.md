# iOS ProjectM feasibility (not an app feature or release)

This standalone simulator application deliberately does not touch any product build,
capability, signing, playback, presets cache, or installer. It fetches only the exact
renderer and evaluator sources already reviewed for Android/Linux. The test uses
one OCF-authored shader and ephemeral synthetic stereo samples; neither it nor the
workflow downloads or publishes any third-party preset or texture pack.

The existing pinned projectM 4.1.8 upstream does not provide an iOS GLES build:
its CMake GLES branch rejects iOS, the Apple GL header branch assumes desktop
OpenGL, and the renderer's final output targets framebuffer zero. The preparation
script checks both source revisions, modifies a clean disposable third-party
worktree with exact anchors, and prints the complete source diff. The proof
builds that actual renderer and exercises EAGL/OpenGLES 3 on an isolated simulator.
It fails for rejected preset compilation, incomplete framebuffer, GL error,
blank/uniform output, missing process output, and insufficient frame changes.
Build success alone does not count.

After a passing feasibility run, the next product draft must implement the real
Flutter native backend, reuse the existing read-only post-mix PCM tap and
measurement worker, and preserve original motion, consent, opt-out, actual
552-preset/67-texture upstream first-use download and verified offline cache.
Use exactly the existing verified archive hashes, extraction limits and catalog
name restrictions, no downloaded assets in installers. Test all presets against
the actual iOS backend, selected texture references and compatibility fallback.
The product must stop the native render loop before destroying the GL context
or audio handle, stop GL off foreground, preserve audio independently, respect
Reduce Motion, and test inline/fullscreen/rotation, pause/resume/seek/route change,
missing/corrupt cache, interrupted download, loss of measured layer, and all five
actual supported visual sources. A static source build is not distribution
clearance: independently review renderer/evaluator license, redistribution and
relinking requirements for signed Apple packages before deciding on packaging.
No feature flag or Apple store claim is authorized by this proof alone.
