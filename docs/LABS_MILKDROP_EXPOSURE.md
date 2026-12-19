# Labs Original pack: headless visual exposure screen

This is a **risk triage report, not a safety certification or WCAG
conformance result**. No visuals were presented to people. No preset or
texture was edited, copied into the repository, or shipped.

## Measured evidence

Renderer: projectM v4.1.8 `4967dc003e5206d7df3ff447287f7609c47d2343`, GLES3,
Pop!_OS default EGL vendor headless pbuffer, 64×36 RGB readback treated as SDR/sRGB. The original sweep did not capture GL_RENDERER; the same default configuration was later verified on the host RTX 3060, so it cannot be called Mesa software output.
Inputs: verified Original ZIP and shared textures at the hashes and commits
recorded in [the pack checkpoint](LABS_MILKDROP_GALLERY.md).
The exact Original compatibility fallback was active. Test-only clock:
30 simulated render frames/sec; the unrelated effects of physical refresh,
HDR/tone mapping, zoom, panel brightness and actual viewing distance were
not measured.

| Condition | Measured | General flags | Saturated-red flags | Both |
|---|---:|---:|---:|---:|
| All original presets × 90 frames | 552/552 | 123 | 11 | 4 |
| Representative original subset × 360 frames | 13/13 | 9 | 3 | 2 |
| Curated OCF controls × 360 frames | 3/3 | 0 | 0 | 0 |

A flag means at least 10% of pixels each recorded four or more distinct
opposing transition pairs during the same rolling one-second window. That
10% is **an OCF triage setting, not a standard viewing-angle threshold**.
The individual pair timestamps are not required to match, and some motion
may produce flags. The detector only compares adjacent frame states,
doesn't score static or oscillating stripes, and has a deliberately limited
red-state model. It can miss slower ramps and shader behavior not exercised
by this audio or duration. No flag means only that this screen did not
detect its test pattern. A larger GPU load or geometry can alter output.

- All-pack test: under silence, a steady synthetic multitone, then an
  alternating gain envelope, 130 distinct Original presets were flagged.
  Maximum rolling occupancy was 99.96% general and 39.24% red. A single
  frame step affected ≥25% of the viewport in 300 general and 17 red cases;
  a single step alone is not a rapid-flash classification.
- Longer test: 13 chosen Originals (first-pass positives/larger steps and
  quieter controls), alternate shorter gain bursts, 12 simulated seconds
  per preset. Peaks were 99.96% general and 47.09% red. The OCF controls
  peaked at 7.99% general, 0% red. This comparison does not clear the
  curated presets for other contexts or longer exposures.
- A whole-screen mean is not a reliable substitute: one representative
  Original varied only 0.203–0.227 in frame-mean relative luminance while
  99.96% of pixels independently met the rapid general-reversal measure.
- Both runs completed without render failures. The all-pack run used the
  compatibility path for 11, consistent with the renderer smoke test.

## Reproduction

Use the verified, unpacked upstream inputs in a disposable checkout/work
directory. On a **test copy only** of pinned libprojectM, replace the
wall-clock measurement lines in `TimeKeeper::UpdateTimers()` with
`double currentFrameTime = m_currentTime + (1.0 / 30.0);`. Leave every
other renderer line unchanged. Build release GLES with
`ENABLE_GLES=ON`, `ENABLE_SYSTEM_PROJECTM_EVAL=OFF` and
`ENABLE_PLAYLIST=OFF`. This clock override must not ship.
Compile `native/tests/labs_exposure_private_probe.cpp` as C++17, using
the projectM source and generated API include paths and linking
projectM-4, EGL, and GLESv2. Then run with a timeout:

```sh
EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=3 \
  timeout 600 ./exposure-probe ORIGINAL_DIR TEXTURES_DIR 90 0
```

The final arguments are frame count and synthetic input profile (0 or 1).
Use 360/1 for a longer screen. Logs contain names and measurements only;
there is no video or playback device. Keep the upstream pack assets outside
the checkout being staged for Git and never add them to a commit.

## Release gates

1. Keep unreviewed presets outside curated Eyes Open, its rotation pool and
   its autostart path, including when a running curated timer was set
   before browsing the gallery. Default to no raw-render exposure; keep
   known flagged entries selectable only as metadata until risk is
   addressed. A warning or a small inline viewer by itself is insufficient.
2. Capture exact app output on representative Android GPU families at
   intended layouts, rendering cadence, brightness/color paths and runtime
   settings. Test stable render and preset-to-preset/start/stop transitions
   separately at full display resolution, with realistic and adversarial
   audio profiles, long runs, remainder frames, low/high audio, pause/resume,
   re-entry, background and orientation changes.
3. Before allowing a visual, use a validated flash and pattern analyzer or
   appropriately qualified review for relative luminance, saturated-red
   contrasts, contextual timing, and concurrent contiguous visual area at
   documented viewing geometry. Evaluate static and oscillating spatial
   patterns separately. Brightness/contrast limiting and cut limiting may
   help, but must be demonstrated on output rather than assumed from source
   or a warning. Never describe a pass as universally safe.

References: [W3C WCAG 2.2, three flashes or below threshold](https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html);
[Epilepsy Foundation working-group consensus](https://pubmed.ncbi.nlm.nih.gov/41283196/).
