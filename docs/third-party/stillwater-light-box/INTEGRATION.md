# Stillwater Light and Box (experimental Android Labs)

Input: maintainer-supplied `OCF-Expectations-Labs.zip`, SHA-256
`959f4021b33b0a1cfec97d1166466e783a1cd017ec32082e35f4c4941ad5c9b8`.
Current pinned inner `OCF-Expectations-Kit.zip`, SHA-256
`6a9f773517931ed2f646de9c913b94bd993c5a37730b1779efd552ec59c7c32a`,
supersedes the original Light and Box kit. All 16 GLBs (13 symbols and three
combined assets), editable Blender scenes, five-language template registry,
scripts, tests and standalone interactive viewer are preserved exactly under
`source-kit/` with their public source receipt. The new Expectations crystal
ball, glass, star and question mark materials are original user-supplied
assets. The eleven other original options and Bogeyman remain, with identical
individual GLB bytes. The ten shapes and fourteen suggestions are data driven
from `src/templates.json`; personal labels, inscriptions, tints and images
remain private on-device. The project license applies to authored material,
with the included OFL font terms preserved. No demonstration MP4, sound or
personal design is packaged. The existing Focus flight, audio, lightweight
fallback and other Stillwater/Paths scenes are unchanged.

Rebuild the exact Android asset with
`python3 tools/prepare_light_box_viewer.py <verified OCF-Expectations-Kit.zip>`.
The generator verifies ZIP and manifest digests, checks embedded mesh identities,
applies narrow host adapter changes, and emits the runtime receipt. Exact
handoff runtime SHA-256:
`4826431a67106b44db1de0187001afc1f6f6ed42fca7cc8549f390eaa9dbc952`.
The APK admission scanner rejects the asset in ordinary builds and missing or
changed assets in Labs. It also verifies the public source and template registry.

## Host contract

* AndroidView `org.ocfproject.ocf.labs/light-and-box`, create with `mode` equal
  to `trip` or `box`; per-view MethodChannel appends `/<view id>`.
* `ready`, `status` (bounded JSON string with mode, playing, progress, seconds,
  loop, reduced, level, manual, ready, manualRevision, phaseIndex/count/label,
  chosenCount and pickerActive). Native renderer failure emits `unavailable`.
* `duration` (seconds 15..3600), `position` (absolute seconds), `loop`,
  `motion`, `presentationFullscreen`, `play`, `pause`, `suspend`,
  `resume`, `resetCamera`, `step` (-1/+1), and `focus` (map with level
  15..21 and fractional progress). Flutter owns the actual clock; embedded JS
  never advances its own playback time. `resume` never starts playback.
* Manual box choices increment manualRevision; native file operations emit
  `manual` and `pickerActive`. Flutter may hold visual transport while preserving
  its independent selected audio. Actual cue synchronization requires verified
  timestamp metadata for the exact audio; the source demo durations and phase
  descriptions are not a timestamp map.
* The box editor's private Save/Restore and explicit Export/Import use bounded
  native storage and Android Storage Access Framework; texture and medallion
  import use native raster decoding/re-encoding. Native file operations never
  expose arbitrary content/file URI access to the WebView. Flutter can also
  request `saveDesign`, `restoreDesign`, `exportDesign`, `importDesign`.
  Save is one versioned private design snapshot in no-backup app storage,
  restored explicitly; export requires user selection of a target file. The
  historical filename is unchanged: v1 import validates original indices,
  then migrates selected personal items from index 12 to 13 once in memory.
  v2 reserves index 12 for Expectations, supports at most 12 personal
  objects and a 13-item tray, and preserves optional shape and inscription.
  No stored v1 file is rewritten just by reading or restoring it.
  Pictures are re-encoded to remove source metadata. No browser storage,
  uploads, network requests, JS interface or script controlled by caller.

The separate synthetic HTTPS origin responds only to the packaged index.
All other navigation/requests, permissions, WebView file selection, downloads,
and remote connectivity are denied. The CSP allows only self-contained inline
script/style, data images/fonts and no connections or media. The display
continues to use native WebGL2, with explicit fallback when unavailable.

The viewer receives the app locale at creation (en/es/pt-BR/fr/zh-Hans).
Stable translation IDs cover visible controls, authored color prompts, default
symbol names, finish names and native file-operation messages. The English
source words are unchanged. Default symbols keep canonical English data IDs
and labels for interoperability with the original kit; translated display
names are selected by stable ID. An explicitly edited personal label is
stored verbatim (including an English name identical to a default), preserved
by the optional boolean `customLabel` flag. Imported picture/texture pixels and
initials are never translated or transmitted.

## Reading symbol names

In Symbols, each icon has a wrapping text label. Numbered badges match the
selection order beneath the box. Swipe this strip to review all 13 slots.
Tap a name to focus its matching tile, then tap the tile to remove it.
Reviewing the name keeps the selection and timeline intact. The gold outline
follows the symbol being placed. Emptying the box removes the strip. The
object editor and fullscreen presentation hide it to preserve the preview.

Each of the ten text-object shapes has a visible name. A personal object's
label identifies it in the picker and the strip. Its inscription stays on
the 3D object. Two identical names retain separate positions and actions.
The browser fixture checks wrapping at 320 CSS pixels, all five languages,
literal personal text, rotation, and selection after a save and restore.

## Expectation candidate verification

Run the exact offline browser integration and package gates from the Labs root:

```sh
node tools/light-box/test_host.cjs
python3 -m unittest discover -s packaging/test -p test_stillwater_assets.py
flutter test test/light_box_labs_test.dart test/paths_labs_test.dart
ANDROID_JAR=<android-36/android.jar> KOTLIN_LIB=<Gradle-9.5.0/lib> \
  JSON_JAR=<org.json-json-20240303.jar> bash packaging/test/run-light-box-kotlin-validation.sh
```

The real org.json JVM runtime fixture exercises the production Kotlin validator
without Android native bitmap methods. It does not substitute for native
WebView/SAF/picker/private-storage acceptance. On an isolated test Android
installation open Play → Visual practice (Labs) → Energy Conversion Box · 3D.
Use all thirteen symbols, Text object, Card marked `Friday deadline` with
caption `Work`, duplicate as Tag marked `Next week`, edit a suggested word,
import a synthetic local picture, and check distinct captions on playback.
Restore a v1 file with personal image/selection at old index 12, save v2,
restart and restore/export; confirm no old file is overwritten automatically.
Exercise the soft keyboard, portrait/landscape, full screen, app
background/resume, audio continuity, motion reduction, loop and timed playback.
Do not use or log an owner's personal text or images in tests.
