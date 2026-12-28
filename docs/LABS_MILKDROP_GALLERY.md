# Visualizer: original MilkDrop presets

In an Android Preview or Play build that includes the Visualizer, start any audio in OCF
and choose **Visualizer** from **Now Playing**. Listening does not
require the visualizer. Closing the Visualizer leaves your audio playing. This
guide does not announce a Google Play rollout. See the [Linux Preview guide](LINUX_EYES_OPEN.md) for the supported Linux build. The presence of a Visualizer control is the way to tell whether your particular installer includes it.

Before original motion starts the first time, OCF explains that some presets
flash rapidly. Choose **Not now** to keep listening without visuals or a
download, or **Start visuals** to enable the Visualizer. OCF remembers the
decision to start on that device, independently of the preset cache.

After you start, OCF downloads about 5 MB directly from projectM on GitHub:
**552 standard MilkDrop presets plus 67 textures**, not every projectM
collection. The app verifies and caches the catalog for offline use. If it
cannot download on first use, retry once connected. You can leave the gallery or keep listening while the pack downloads. A brief on-screen message confirms when it is ready; it does not start visuals on its own. The installer does not
contain these third-party presets or textures.

Use **Original MilkDrop presets** to search by name or let shuffle play the
catalog. Original presets keep their motion, and some flash rapidly.
**Pause visuals** stops animation; turning rotation off keeps one scene.
Android Reduce Motion still applies. The three OCF-authored presets are separate.

Android fullscreen hides the app controls after a pause. Tap the artwork
to reveal them, or swipe from an edge to show Android's system bars.
Back or **Exit full screen** restores the inline view.

In supported builds, choose **Measured stereo (experimental)** in **Visual
source**. A single reliable pair controls the gentle visual envelope. When
several distinct pairs are measured without ambiguity, choose **Choose measured
layer** and select the left/right carrier pair. This follows the chosen pair,
not the list position or its difference alone. During uncertain readings,
waiting, or loss of the chosen layer, the preset continues with labeled
independent visual motion. The visual envelope is slow, is not phase-synced
to the audio, and does not change playback. A seek clears the chosen layer
until a new measurement is available.

## Exact upstream inputs

| Pack | Pinned commit | ZIP bytes | ZIP SHA-256 |
|---|---|---:|---|
| [Standard MilkDrop](https://github.com/projectM-visualizer/presets-milkdrop-original/tree/e03b83e3338d8f1ed6cbcf908c719f249ef24288) | e03b83e3338d8f1ed6cbcf908c719f249ef24288 | 1,422,296 | `4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d` |
| [MilkDrop textures](https://github.com/projectM-visualizer/presets-milkdrop-texture-pack/tree/6368812f27bc747b517218fbf89d21d59afce4d9) | 6368812f27bc747b517218fbf89d21d59afce4d9 | 3,490,286 | `38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a` |

Use the commit-specific codeload ZIP links in `LabsMilkDropOriginalPack`;
branch-based ZIP layout and bytes differ. The stager checks the entire outer
archive, caps expansion, requires the full count and known extensions, and
never follows archive directory paths into the app's filesystem. The stager removes its temporary ZIP after success. On failure the
private stage is removed. Android moves the verified stage into app-private, no-backup storage only after both archives pass. The smoke runner
requires a fresh private staging parent and owns cleanup of that parent.

The [projectM renderer](https://github.com/projectM-visualizer/projectm/tree/v4.1.8)
and upstream preset/texture content are separate distributions. The [Original
pack README](https://github.com/projectM-visualizer/presets-milkdrop-original)
identifies the content and texture dependency, not a grant covering all
files. The [Cream of the Crop notice](https://github.com/projectM-visualizer/presets-cream-of-the-crop/blob/master/LICENSE.md)
explicitly notes missing individual preset licenses. [MilkDrop's author](https://www.geisswerks.com/milkdrop2web/index.html)
mentions the original code's BSD license separately from collecting preset
rights. Don't bundle, mirror, or publish any of these media/visual assets
under OCF's license on that basis. The separate first-use download from upstream avoids putting those assets
in the OCF package.

## Tests and remaining gates

- The standalone Kotlin acceptance runner staged both real, pinned archives
  before enumeration: 552 names and 67 files. Mutated, oversized, wrong and
  reversed source cases left no files behind. It also verifies a catalog
  lookup refuses a path. No Android SAF, persistence or UI is enabled by
  the stager alone.
- `python3 -m unittest discover -s packaging/test -p test_audit_projectm_presets.py`
  tests the read-only diagnostic inventory. It does not extract or run input.
- The native probe, with projectM 4.1.8 and a headless Mesa GLES3 pbuffer,
  loaded the real files and texture directory, sent fixed synthetic PCM, and
  read back eight frames per entry. **541 succeeded, 11 failed.** Standalone
  fresh instances reproduced ten per-frame and one per-pixel equation
  compilation failures. Each reported an unexpected variable token at a
  boundary where a numbered equation line split an identifier mid-token.
  The [original MilkDrop 2 source](https://sourceforge.net/p/milkdrop2/code/ci/f05b0d811a87a17c4624170c26c93bac39b05bde/tree/src/vis_milk2/state.cpp)
  confirms the renderer removes editor linefeed sentinels and fragment comments
  before compiling expressions. The proposed fallback runs only after the raw
  Original pack preset fails; it reconstitutes two numbered equation families
  in memory and leaves shader source and all archives unchanged. The whole
  batch with this fallback rendered **552/552**, with 11 fallback loads.
  Both ARM64 and x86-64 JNI translation units compiled for Android API 24;
  JNI and texture routing still require device/runtime checks.
- The native probe intentionally returns nonzero on any failure. Build it
  against the pinned source with `ENABLE_GLES=ON`, then run with the staged
  `Milkdrop-Original` and `textures` directories. Example (Mesa):
  `EGL_PLATFORM=surfaceless LIBGL_ALWAYS_SOFTWARE=1 ./probe ORIGINAL_DIR TEXTURES_DIR`.
  Append `--compat` to test the same in-memory fallback as the Android JNI.
  Use a timeout so failures cannot hang the batch. More frames, distinct
  audio dynamics, resolved texture references and physical Android GPU runs
  remain necessary. The probe is not a flash, crash or full-playback guarantee.

The Android client keeps the built-in rotation separate. The historical
still-preview Labs build asked for download confirmation before staging
and showed verified catalog names in a searchable list. The Android fullscreen bars and Back restoration have been
checked on API 36. A signed API 36 emulator also downloaded the original pack, displayed the
gallery, and selected Dragon Science with the audio player still playing.
Physical-device performance and animated-output review remain separate
gates. Do not enable third-party
motion or put the stock presets into automatic rotation on headless load
evidence alone. Preserve the Labs signing identity and users’ saved data.

See the current Android Preview examples: [inline controls](screenshots/visualizer-inline-android.png) and [immersive fullscreen](screenshots/visualizer-fullscreen-android.png). Both use the OCF-authored Orbital Glow preset.

## Private Labs.6: automatic setup and shuffle

The private `OCF_LABS_ORIGINAL_MOTION` build starts in Original MilkDrop when
the listener opens the Visualizer. That action starts the roughly 5 MB verified
upstream download only when the pack is missing. The installed pack is reused
offline. If the first open has no connection, retry once connected. The APK
does not redistribute the separate presets and textures.

The first preset avoids the last one shown. The next presets come from a
shuffled deck containing every Original by verified name, without repeats
inside the deck. Each new deck avoids an immediate repeat at its boundary.
Rotation defaults to 30 seconds; pause, Off, and the existing interval controls
still work. The private Labs runtime does not filter the Original animations.
Android Reduce Motion still takes precedence. This describes the private
Labs.6 behavior before feature-enabled Android Preview packaging.

Regression checks (existing default suite plus the private feature flag):
`flutter test --dart-define=OCF_LABS_ORIGINAL_MOTION=true test/labs_milkdrop_gallery_test.dart test/labs_projectm_viewer_test.dart`.
The private test covers fetch-on-open, cache reuse, retry, full 552-name
shuffle, pause, and distinct starts. Other tests cover the unchanged fallback
and fullscreen controls.

In the private motion build, Original rotation choices (including Off) are
remembered on this device independently from the curated preset timer. Off
stops switching presets; it does not pause the visualizer.

## Feature-enabled Android Preview packaging

The opt-in Preview build uses the same optional
Now Playing surface for verified official recordings, local audio, Smart Play,
Quick Play and custom sessions. It reads only a bounded copy of OCF's own
post-mix audio; opening or closing it does not need microphone or system
audio capture. The renderer remains optional and failure leaves audio alone.

The isolated packaging trial uses the exact ABI-matched
`OCF_LABS_NATIVE_LIBS` inputs together with Gradle property
`ocf-main-projectm=true` and Flutter define
`OCF_MAIN_PROJECTM_ANDROID=true`. It preserves the normal Preview/Play app
IDs and separate signers. Feature-enabled Preview also sets
`OCF_LABS_ORIGINAL_MOTION=true`. Stock preset archives are not included.
Check the exact package identity, upgrade and saved data, playback and
visualizer lifecycle, and renderer licensing files before publishing.
Store review and Desktop/Apple packages are separate from this Android
Preview build.

## Linux Preview (opt-in)
The Linux Now Playing viewer uses the same upstream pack and existing local
history semantics. See [the Linux Visualizer build and packaging guide](LINUX_EYES_OPEN.md)
for the optional DEB path and its scope.
