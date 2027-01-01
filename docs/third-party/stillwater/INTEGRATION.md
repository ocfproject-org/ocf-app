# Stillwater · OCF Visual Practice Labs

Source: user-supplied original **OCF-Stillwater-Kit.zip**, SHA-256
`0caf3d09139c3c92433e6ba69e35036e1907144eb74197d17df83d330e4432e4`,
27,965,460 bytes. The user explicitly confirmed ownership/redistribution
permission for the supplied runtime model, code and effect assets under the
existing OCF Labs project open-source license on December 26, 2026.
Attribution: Stillwater original model kit, supplied and authorized by the
OCF project owner. The kit describes original lofted, voxel-unioned and
refined geometry; actual independent GLB posture meshes, vertex colors and
separate gold/glacier trim are retained, not replaced by previous models.
The original input is retained independently with its 30 matching source
checksums; no third-party model download was needed.

Admitted asset: `android/app/src/stillwater/assets/stillwater/index.html`.
The runtime receipt binds exact user ZIP and reviewed HTML/JS/system/anchor
source digests plus each of the exact three embedded GLB byte strings.
`tools/prepare_stillwater_viewer.py` verifies those inputs, retains the
actual supplied WebGL shaders, meshes and effect paths, and applies
the reviewed host-control, local safety and localization adaptations.
`tools/test_stillwater_runtime.cjs` exercises the actual adapted render
commands through the supplied recording graphics fixture. `anchors.json`
retains the exact source coordinate and 63-name/pose reference.

The kit's 34-second supplied preview, AI reference artwork/prompts,
Blender scenes, raw development sources and duplicate raw GLBs are not
bundled; the HTML already contains the three exact GLB files. The existing
MPFB and original procedural visual renderer remains available as a
separate lightweight fallback, with its prior attribution and local
settings unchanged. No experimental Stillwater asset is declared in
Flutter's ordinary pubspec. The native/dart build flags must agree and are
permitted only for explicitly isolated public GitHub Labs package
`org.ocfproject.ocf.labs`; ordinary Preview, Play, unmarked builds and
private rehearsal flags receive only a no-op native registration stub.
Packaging verifies byte identity of the single approved native asset and
the three embedded model hashes, and rejects unintended asset copies.

## Actual viewer and practice controls

In Labs: **Play → Visual practice (Labs) → Stillwater 3D**. The live native
Android view provides the supplied offline WebGL renderer, touch drag
rotation, pinch zoom, turn/orbit, play/pause, reset, three real poses
(seated, standing, lying down), REBAL with 12-second circulating field,
independent expanding Energy Ball from heart seed, seven individually named
and selectable outward chakra funnels, optional surrounding REBAL,
five symbolic Living Body Map layers (nerves blue, circulation red,
muscles/bones orange, organs/glands yellow, combined white), and body
region targeting from the exact 51 named body points. Pose changes release
the old model's GPU buffers rather than accumulating meshes.
Additional local color/flow direction/speed/detail controls are optional
and independent of sound. Auto starts detailed and observes sustained slow
frames before selecting balanced rendering; explicit Detailed/Balanced
choices and the existing lightweight views remain selectable. There is
no claimed physical-device performance or battery guarantee. All color, body
map layer, body region and detail choices use an accessible in-page disclosure
and explicit selected option buttons. This avoids the Android hybrid WebView
platform select-popup focus failure observed during signed API 36 rehearsal;
the original bounded values remain internal, not editable script.

A separate native appearance action saves only bounded pose/effect/
palette/region/quality choices in a v1 app-private local JSON file.
No prior Energy Ball, Box, REBAL, chakra or user media data is overwritten.
Hide imagery, pause/resume, and background use are explicit controls.
The offline view uses a fixed synthetic HTTPS origin for one packaged
HTML member, no JS interface, no external navigation or document/video
downloads, no filesystem/content access, denied external requests, CSP
connect-src none, no web storage, no camera/microphone/location grants.
The native channel accepts only closed, bounded appearance/scene-frame
objects and invokes fixed functions with quoted JSON, not arbitrary code.

## Guided cues and independent audio

The Stillwater page includes **Try timed visual cues**. The silent synthetic
26-second sample runs root/heart, heart seed expansion/hold/withdraw, all
five living-body maps and region highlight, then supine Crown/REBAL.
It uses the existing versioned typed cue track and explicit session/
narration playback position; manual override, pause, seek, reset, hide,
and reduced motion retain viewer control. Added cue actions: `field`
(off/rebal/sphere), `expansion` (fraction 0–1 and bounded duration_ms),
`bodyMap` (system off or one of five exact wire IDs), `region` (all or
one of 51 known body IDs), `labels` (enabled boolean). Existing chakra
select/activate/deactivate/animate/color/transition, pose and REBAL overlay
commands remain. Unknown keys, script, URLs, media identifiers and out-of-
range values fail closed. No soundtrack, Focus bed, playback stream, gain or audio sample is
sourced by the offline WebView. The optional **Audio settings** in the
outer native Stillwater page explicitly select role-filtered managed
Library, Focus-bed preset or local audio file choices, plus independent
bed/narration gains. Settings persist separately from Energy Bar and
appearance. Choose 1–60 minutes (extended if narration is longer);
the bed repeats and optional narration plays once. **Play optional audio**
uses the one existing OCF native timeline/audio-focus path, not a second
engine; the manual visual state and its motion controls do not change.
The finite 26-second cue sample clamps the absolute audio timeline
elapsed position, never a wrapping individual track. Audio continues
after the final cue and remains independent when imagery is hidden or
the original lightweight visual practice routes are opened. Back returns
to the owned audio controls; leaving the Stillwater route stops its audio.
Backgrounding pauses the owned audio without resetting position and
foreground requires explicit resume. No new recordings are bundled. Existing
official sessions do not yet claim authored Stillwater cue tracks; the
adapter makes explicit synchronized cue frames possible without inferring
or executing narration. Full guided session composition and physical
performance verification remain separately admitted work.

### Reproduce and verify

Use the exact user-supplied ZIP:

```sh
python3 tools/prepare_stillwater_viewer.py ORIGINAL_KIT.zip \
  android/app/src/stillwater/assets/stillwater/index.html \
  docs/third-party/stillwater/runtime-receipt.json
node tools/test_stillwater_runtime.cjs
flutter test test/stillwater_labs_test.dart test/visual_scene_cues_test.dart
```

The supplied baseline validator and 51-state recording fixture verify
all poses, 63 anchors/pose, vertex color range, exact embedded GLBs and
all body/chakra paths. The adapted test checks the same plus guide clock/
target, map region, overlay, palette, direction, locale and removal of
inactive GPU buffers. Headless JS graphics-stub verification is not
actual WebGL raster or Android physical device proof.
