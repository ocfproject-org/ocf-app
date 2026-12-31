# Labs renderer frame pacing and continuity

This is runtime-only work for the existing Android Labs package. It does not replace
the supplied models or scene shaders, alter any audio or change ordinary builds.

## Findings and fixes

- Paths previously overwrote its continuously integrated walk/wind distance and reset
  RAF delta on each coarse native snapshot. The redundant 250 ms poll also sent
  unchanged clocks. Those resets could snap a moving landscape backwards even on
  the lowest quality. Changed snapshots now discipline phase gradually; a paused
  seek, reset, changed motion recipe or large discontinuity remains an exact
  authoritative re-anchor. The frame deadline is independent of these snapshots
  and uses an integer display-vsync divisor (30 Hz eco; up to 60 Hz normal/high;
  e.g. 45 Hz on a 90 Hz display).
- Passage/cave geometry is submitted in its authored order, but wrapped chunks
  provably outside the clip volume are skipped. A seam or uncertain intersection
  draws the entire chunk. All vertices, shader equations, lights, palettes,
  transparency, quality backing dimensions and grotto geometry remain unchanged.
- Stillwater field drawing avoids per-line temporary vectors and repeated color
  conversion. Unchanged guided controls do not rebuild DOM options or the same
  Living Body Map. A separate real-cycle phase (motion_ms) and transport
  (playing) let the live renderer advance Energy Ball and REBAL between host
  samples. position_ms still represents the exact normalized cue position;
  expansion and chakra cue state remain independently authored. The native
  bridge accepts the original closed snapshot schema or the complete closed
  live schema, never arbitrary script. Reduced motion is static; pause/seek and
  loop resets remain exact. Auto quality may select balanced as before but
  never silently stops the motion clock merely because the compositor is slow.
- No new audio, networking, permissions, telemetry or code execution surface.

## Reproducibility and verification

First produce the admitted runtime using the original kit adapters and Energy Bar
integration. Then apply the deterministic renderer-only adapter:

    python3 tools/renderer_frame_pacing.py paths
    python3 tools/renderer_frame_pacing.py stillwater
    node tools/test_stillwater_runtime.cjs
    node tools/paths/test_host.cjs
    node tools/paths/test_frame_pacing.cjs
    BASELINE_PATHS_HTML=/path/to/previous/admitted/paths/index.html node tools/paths/compare_culling.cjs
    BASELINE_STILLWATER_HTML=/path/to/previous/admitted/stillwater/index.html node tools/compare_stillwater_motion.cjs
    python3 -m unittest discover -s packaging/test -p test_stillwater_assets.py

The two baseline comparisons require separately available, reviewed pre-change
runtimes. The existing source model/kit hashes and exact runtime bytes are
checked by packaging, now including the frame-pacing adapter digest in both
runtime receipts.

The deterministic, real-WebGL Chromium fixture advances a jittered host clock
for two seconds. In the pre-change runtime all three tested qualities each had
nine stopped/reversed camera steps and up to 0.144 m jumps. After the change,
eco/normal/high at 60/60/120 Hz and normal at 90 Hz had zero nonpositive
steps; max per-frame steps were 0.0125/0.0125/0.00625/0.00833 m respectively.
The final synthetic-clock p95/p99 draw cadence was 33.33/16.67/16.67/22.22 ms
respectively. These are deterministic submission-scheduling intervals, not
physical-device FPS measurements. The real WebGL culling comparison checks
24 PNG SHA-256 values at identical frozen positions and extreme camera
yaw/pitch against the old runtime; no visual difference is allowed. The final safety-margin pass submitted
4,227,048 versus 4,846,824 original vertices (12.787% fewer).

Stillwater's recording graphics fixture additionally verifies changing
actual uploaded geometry during the manual sphere, manual REBAL and 18 timed
combinations (sphere alone, sphere with overlay, REBAL; 20/30 min; each
quality), independent of host sample intervals. Pause, exact seek, resume,
loop, reduced motion and sustained slow-compositor elapsed time are checked.
The existing exact 51 authored field/body states, 120 Energy Bar states,
brightness envelope and controls remain verified. A further real WebGL comparison
verified 18 PNG SHA-256-identical Stillwater field frames (three poses, two
fixed quality choices, sphere alone/with overlay and REBAL) against the admitted
pre-change runtime, proving the allocation optimization preserves visible pixels.

The optional tools/measure_labs_motion.cjs diagnostic reports p50/p95/p99
submission and RAF intervals without exporting anything. Software-WebGL
SwiftShader measurements on Pop!_OS were slow and noisy under simultaneous
build work, and did not establish an actual throughput improvement for every
scene. The deterministic timing/culling evidence isolates the source defects;
physical Pixel 9 Pro XL presentation smoothness, thermals and sustained GPU
performance still require an installed-device check. No physical FPS,
battery or performance claim is made.
