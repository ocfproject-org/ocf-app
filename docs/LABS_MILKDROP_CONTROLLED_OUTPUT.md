# Labs original gallery: controlled-output render candidate

**Candidate only. The app's still-preview and no-rotation gates remain in
place. This is not a safety certification or permission to enable motion.**

The [raw Original screen](LABS_MILKDROP_EXPOSURE.md) shows that warnings and
a lower playback frame rate are not enough. The controlled candidate keeps
projectM's original sources, EEL equations, shaders and textures unchanged,
then deliberately reduces output detail, motion contrast and color. It is
not a color-faithful or pixel-identical rendering mode.

## No raw presentation path

Stock libprojectM 4.1.8 explicitly binds framebuffer zero for its final
draw. The JNI candidate therefore creates a separate Original renderer whose
framebuffer zero belongs to an EGL pbuffer, never the Flutter-visible
Android window. It renders at an aspect-fit maximum 192 pixels on the long
edge, makes a GPU-only texture copy, filters into two ping-pong targets
whose longest edge is 64 pixels, and presents only that history texture to
the real window. There is no raw swap. Playback PCM is not changed.

The native candidate now rejects Gallery presentation buffers larger than
640 pixels on either side, both before accepting a preset and on every draw.
The Android host must size the Gallery texture producer to that aspect-fit
limit and let Flutter enlarge the already controlled image for full-screen.
It must restore the original producer size for curated mode. This limit
does not change curated renderer dimensions. The older 1080 timing below
is an experimental benchmark, not a proposed Gallery texture size.

The app's curated renderer stays separate. Returning to curated artwork
does not blend any original feedback into the window. Gallery-to-gallery
switches keep the guarded history instead of resetting it, and a newly
created history starts at the dim palette floor. Pausing doesn't update
frames. The gallery is rejected if a pbuffer is unavailable; a failed guard
frame is never swapped. The Flutter protocol, explicit gallery selection
and no-auto-rotate policy are not lifted by this branch.

The filter takes a weighted nine-tap spatial neighborhood; it keeps broad
geometry but intentionally removes some fine detail. A temporal low-pass
and slew limit run on the guarded history, not the raw visualizer. The
palette reconstructs a narrow dim blue-gray band in encoded RGB (fixed
coefficients, no red drive retained). This is not HDR/display calibration.
Static and oscillating stripes at an actual viewing distance still need
separate assessment.

## Initial checks

- Synthetic tests: inspect every final pixel after rapid full-field black/
  white and blue/red changes, moving two-pixel checkerboard, and a stable
  large split. At 640×360, NVIDIA RTX 3060 headless output was RGB 40–65,
  relative luminance .0220–.0511 (assumed SDR/sRGB), max red ratio .3291
  and max two RGB8 codes/frame. The moving checker's central contrast
  became zero in this sequence; the stable split retained 18 RGB8 codes.
  A rejected source update left the prior presented bytes unchanged.
- At 608×1080 with two high-signal real Original presets and scene changes,
  NVIDIA output was RGB 41–69, relative luminance .0230–.0572, red ratio
  ≤.330 and max two codes/frame. Explicit Mesa llvmpipe at 640×360 repeated
  the real-preset challenge: RGB 41–70, .0230–.0577, same red/step bounds.
- Host NVIDIA dual-pbuffer timing including raw render, surface switches,
  guarded composite and a GPU fence, excluding output readback for benchmark
  runs: 1080×1080 p95 1.31 ms; 1080×608 p95 1.79 ms. 608×1080 portrait
  checking run p95 2.10 ms (one 38.8 ms outlier). Explicit Mesa llvmpipe
  p95 11.65 ms at 640×360 with a large outlier. These rates are not physical
  Android frame pacing, device power/thermal results, or a guarantee.
- Android API 35 x86_64 disposable tablet emulator: GLES backend reported
  Android Emulator OpenGL ES Translator over Mesa Intel UHD Graphics (TGL
  GT1). Its 640×360 synthetic sequence passed the output constraints (p95
  11.04 ms, largest 25.2 ms); peak encoded channel 65 and largest step
  two codes. The largest 1080×1080 real two-preset workload initialized EGL
  and then lost the Android test device before any timing receipt; the host
  emulator process segfaulted. The same real two-preset test reproduced
  the host emulator crash at **640×360** after EGL initialization. A fresh
  synthetic test passed at that exact reduced size (p95 11.89 ms, RGB 40–65,
  max two codes/frame, zero central checker contrast). The cap reduces fill
  cost, but does not resolve the real-preset Android runtime failure. This
  is an explicit failed benchmark gate, not a physical device issue or an
  installed Flutter-test result.

`labs_gallery_output_guard_probe.cpp` exercises two separate EGL pbuffers
headlessly. Compile it with C++17 plus projectM's public/generated headers,
projectM-4, EGL and GLESv3 (on desktop GLESv2 exports the GLES3 symbols).
Use `guard-probe WIDTH HEIGHT` for the synthetic challenge or supply exact
local textures and two preset paths for the real case. Append `--bench`
to the real case to omit output readback after drawing. The scratch test
libprojectM is clocked at 30 simulated frames/sec as documented in the
[exposure screen](LABS_MILKDROP_EXPOSURE.md).

## Still required before any motion offer

An installed Android app test must demonstrate the *actual visible Flutter
texture* cannot receive raw gallery output on entry, preset change, native
load failure, foreground/background, surface recreation, pause/resume or
closing. Require passing gates on at least one physical Android GPU at the
largest full-screen view, and measure dropped frames, pacing, thermal and
power over time. Verify intended SDR/HDR output, saturated-red and luminance
checks, and spatial flashing/stripe analysis with a qualified tool over
the real session and representative preconditions. A warning by itself
does not suffice, and the unguarded Original pack must not become the
curated timer's rotation pool.
