# Learn Energy Bar Tool — Labs only
The user-supplied original OCF Energy Bar kit (SHA-256
`ac3d6ef1a8b25f2c019c96e2bb52b4f8c2c93a059f28840a0009858e6b9183b1`)
was approved by Michael for public Labs redistribution on December 26,
2026. Use the existing project license. Authored lesson captions are
original OCF teaching language, not an official recording or a transcription.
No third-party recordings, music, manuals, community transcripts, reference
art, preview MP4 or development Blender files are packaged. The provided
80-second MP4 is reference only; the actual live viewer uses the supplied
code, shaders, geometry and models. Effects are symbolic visualization,
with no scientific or clinical claim.

## Open the lesson
Play → Visual practice (Labs) → **Learn Energy Bar Tool · Focus 10**.
Play the guided 80-second silent visual clock, pause, seek, choose one of
the 16 steps, select the left/right hand, use Close-up, rotate/pinch,
change seated/standing/supine pose, enable reduced motion, or switch to
the static lightweight view. Hide imagery while preserving controls
and captions. The separate Stillwater view remains available and all
REBAL, Energy Ball, seven chakra and Living Body Map layers remain
independently selectable. No implicit Focus-bed changes. Use **Audio settings** to choose optional
role-filtered managed Library tracks, a Focus-bed preset, or a local audio
file for each relevant source. A narration preset is not supplied; choose
or import your own narration. The two gains are independent and editable
before starting a run. Save choices to an app-private file so future
sessions reuse the already imported content. **Play lesson with audio**
explicitly starts the normal shared native OCF timeline; the bed repeats
while short narration stops naturally. The visual and fallback positions
always derive from the full native timeline elapsed clock, not either
individual track. Longer narration scales the lesson proportionally (not
speech alignment); silently practice without these selections if desired.
The host supports pause, seek, deliberate resume, and Stop audio. Going
to the background deliberately pauses, preserves position and requires
explicit resume. Switching to the lightweight view does not reset the
active native timeline.

The five color stages are orange, yellow, green, blue, red, each followed
by a white reset, then slow dim/illumination, accelerating current with
steady white light, release, and float. The exact source lesson data
supports retiming without replacing the motion curves; the native typed
bridge requires 16 ordered cue start values and five resets, all finite,
with a bounded total duration. The dim sequence remains at least nine
seconds; the charge remains at least eight seconds. Repeated discontinuous seeks, hand/pose changes and close-up resets use a
bounded dim/settle envelope to avoid repeated full-strength glow changes.
This is an engineering safeguard, not photosensitivity certification.
No arbitrary code,
external URLs or media identifiers are accepted by the WebView.

The same three exact admitted Stillwater GLBs/palm anchors are reused,
never duplicated. The corrected Android in-page step selection avoids
the platform select popup issue. Existing Spanish, Portuguese (Brazilian)
and French caption translations preserve all 16 IDs and original English.

## Reproduce CPU verification
From the repository root, first use the original Stillwater ZIP and
`tools/prepare_stillwater_viewer.py` to generate a corrected .14 baseline
into a temporary HTML (and temporary receipt). Then:

```sh
python3 tools/prepare_energy_bar_lesson.py BASELINE.html ORIGINAL_ENERGY_BAR.zip .
node tools/test_stillwater_runtime.cjs
flutter test test/energy_bar_labs_test.dart test/stillwater_labs_test.dart
# Native test only against intentionally isolated paced-null engine:
OCF_EBT_PACED_NULL=1 LD_LIBRARY_PATH=/path/to/paced-null/native flutter test test/energy_bar_labs_test.dart
```

Node 24 recommended. Packaging validates exact admission receipt and
embedded bytes. Kit and CPU graphics-stub tests do not constitute actual
WebGL raster, Android device or physical GPU verification.

General Stillwater shares the same optional managed-audio picker and
engine, but stores its own settings separately. This Labs base has
English, Spanish, Brazilian Portuguese and French; no ordinary Chinese
locale payload is included in this isolated Labs source. All new visible
lesson/general audio labels are localized for the four admitted locales.
Native and Dart Stillwater admission flags must agree, requiring the
exact isolated public Labs package. The ordinary build marker remains
off and ordinary package admission rejects Stillwater/Energy Bar assets.
