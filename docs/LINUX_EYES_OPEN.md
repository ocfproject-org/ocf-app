# Visualizer in the Linux Preview

Current verified amd64 GitHub DEBs for Ubuntu/Pop!_OS 24.04 include the pinned ProjectM renderer. Start audio and choose **Visualizer** from Now Playing. Older replays and intentionally renderer-free diagnostics may differ.
It is optional and does not restart or take over playback. Before first motion,
the app explains that some Original presets flash rapidly. Choose **Start visuals**
to save that choice and start. **Not now** or Back does not download presets,
open the visualizer, or affect playback. An older cache or preset history is
not a record of this choice. Open it once while online to fetch the exact pinned upstream Original MilkDrop presets (552) and
textures (67) into the app's private cache. A verified cache works offline.
Use the Gallery to search and choose a preset, enter full screen, pause motion,
or choose a rotation interval. Rotation and the last preset are saved locally.
Fullscreen controls hide on idle; click the image to show them. Closing the
Visualizer leaves the track playing. Reduce Motion remains effective.

This is the pinned-renderer Linux build on Ubuntu/Pop!_OS 24.04; local
renderer-free builds omit projectM and do not download presets. The optional renderer is not part of
this Linux change on any other operating system. No Original presets/textures
are bundled. Use the existing safe graphics launcher if the GPU path stalls.

## Build and package (developer guidance)

Obtain projectM v4.1.8 (commit
`4967dc003e5206d7df3ff447287f7609c47d2343`) and initialize the pinned evaluator
submodule (`e8c311e86f4d8c082e96e02b6a33525034eee6d4`) in a private build
prefix under `src/`. Build the unmodified source into `build/`:

```sh
cmake -S "$PROJECTM_PREFIX/src" -B "$PROJECTM_PREFIX/build" \
  -DCMAKE_BUILD_TYPE=Release -DENABLE_GLES=ON \
  -DENABLE_SYSTEM_PROJECTM_EVAL=OFF -DENABLE_PLAYLIST=OFF \
  -DENABLE_INSTALL=OFF -DBUILD_TESTING=OFF
cmake --build "$PROJECTM_PREFIX/build"
OCF_LINUX_VISUALIZER_PREFIX="$PROJECTM_PREFIX" flutter build linux --release \
  --dart-define=OCF_MAIN_PROJECTM_LINUX=true \
  --dart-define=OCF_LABS_ORIGINAL_MOTION=true
packaging/build-deb.sh build/linux/x64/release/bundle \
  "$DEBIAN_VERSION" "$OUTPUT_DEB" "$PROJECTM_PREFIX"
```

In addition to the regular Flutter Linux toolchain, install the EGL/GLES,
libcurl and libarchive development headers. The official direct DEB script
checks that the enabled executable actually links to projectM, both exact
source pins match, and the bundled library matches the pinned build. It
includes the renderer/evaluator source and notices alongside the dynamically
replaceable projectM library. Omit the prefix for a renderer-free local
diagnostic, and never bundle downloaded preset or texture assets. Start a separate
build directory when switching optional renderer flags.

Automated QA uses synthetic stereo audio with a null audio sink and actual
Flutter/native rendering. It does not measure audible or physical-device
audio behavior.

## Main release candidates

The normal hosted Linux job builds the pinned ProjectM renderer and enables
all five Visual source choices for marked main release candidates, as in the
public Alpha.277 and Alpha.278 DEBs. See the [source-local capability policy](ORDINARY_RELEASE_CAPABILITIES.md).
It uses the same canonical DEB filename, release version, frozen changelog,
and checksum verification as other direct previews. A
manual workflow dispatch can choose **Renderer-free Linux diagnostic**;
historical replays keep their original capabilities. Manual dispatches do
not publish packages. Windows, Android and Apple are not affected by this
Linux wrapper.

## Visual sources and local rehearsal

In Now Playing, open **Visual source** and choose Audio, Independent signal,
Focus profile reference, Measured stereo, or Smooth flow. Smooth flow uses
its own animation; Independent signal and the manual Focus reference drive
MilkDrop differently from Audio. The Focus reference is not phase-synced.
Measured stereo follows a single reliable candidate pair automatically; for
layered beds, choose a measured layer when the pairs are distinct and the
measurement is not ambiguous. An uncertain or missing layer uses labeled
independent motion until a reliable choice is available. No sources change
the audio. Alpha.278 fixes movement during untimed loops.

A development package with the pinned ProjectM renderer can enable these
choices explicitly. In a clean prepared source
checkout, with the same renderer prefix and pinned tools:

```sh
OCF_LINUX_VISUALIZER_PREFIX="$PROJECTM_PREFIX" \
  OCF_LINUX_EXPERIMENTAL_VISUAL_SOURCES=1 \
  bash packaging/build-linux-preview.sh "$OUTPUT_DEB"
```

The ordinary build stays unchanged when the experimental switch is absent.
CMake requires the matching renderer/experimental/analysis capability flags;
the package helper checks the native dynamic symbols before packaging.
The existing first-use choice, original preset behavior, and Audio default
remain intact. No visual source changes the audible signal or adds an
audible overlay. Measured stereo follows a single reliable pair, or a manually selected
layer from an unambiguous set of pairs. When uncertain or the selected layer
is absent, it switches to labeled independent visual motion. It does not
establish the listener's acoustic signal or a Focus profile.

The same-repository no-publish rehearsal checks default/opt-in Dart flags,
ordinary package symbols, and the exact measured DEB's native symbols.
A synthetic 201/205 Hz stereo fixture uses a private Pulse sink, and the
packaged accessibility check exercises the five source labels after consent,
returns to Audio, closes Visualizer and checks playback remains available.
The actual verified-source Alpha.278 public Linux DEB was also extracted and
run on Pop!_OS 24.04 using a clean profile, isolated 1280×720 Xvfb and
process-local ALSA null output, with an existing synthetic WAV. The five
choices appeared and Smooth flow moved during untimed Quick Play, paused
and resumed. This is installed-package runtime proof, not a physical GPU
or audio-device check. Older exact replays and renderer-free diagnostics
retain their original capabilities.

<img src="screenshots/linux-visual-source-278.png" alt="Actual Alpha.278 Linux Now Playing showing the five available visual source choices" width="760">

<img src="screenshots/linux-measured-layer-picker.png" alt="Actual isolated Linux measured-layer candidate offering two measured carrier pairs for the released Focus 11 older preset" width="760">

The measured-layer candidate was also exercised against the official checksum-verified Focus 11 older FLAC, with the existing paced-null test backend and a disposable profile. The actual chooser showed two distinct measurements and explicitly selected one; see the [README screenshots](../README.md#visualizer-android-preview). This is local runtime QA, not distributed-package or physical-device proof.
