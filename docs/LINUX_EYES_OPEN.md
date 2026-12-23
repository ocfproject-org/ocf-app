# Eyes Open in the opt-in Linux Preview

Linux amd64 builds can open Eyes Open from Now Playing while OCF audio plays.
It is optional and does not restart or take over playback. Before first motion,
the app explains that some Original presets flash rapidly. Choose **Start visuals**
to save that choice and start. **Not now** or Back does not download presets,
open the visualizer, or affect playback. An older cache or preset history is
not a record of this choice. Open it once while online to fetch the exact pinned upstream Original MilkDrop presets (552) and
textures (67) into the app's private cache. A verified cache works offline.
Use the Gallery to search and choose a preset, enter full screen, pause motion,
or choose a rotation interval. Rotation and the last preset are saved locally.
Fullscreen controls hide on idle; click the image to show them. Closing Eyes
Open leaves the track playing. Reduce Motion remains effective.

This is the pinned-renderer Linux build on Ubuntu/Pop!_OS 24.04; local
renderer-free builds omit projectM and do not download presets. The optional renderer is not part of
this Linux change on any other operating system. No Original presets/textures
are bundled. Use the existing safe graphics launcher if the GPU path stalls.

## Build and package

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

The hosted Linux job builds the pinned projectM renderer for current main
release candidates. The [proposed source-local capability policy](ORDINARY_RELEASE_CAPABILITIES.md)
would also enable the experimental sources once its workflow change is approved. It uses the same canonical DEB filename, release version,
frozen changelog, and checksum verification as other direct previews. A
manual workflow dispatch can choose **Renderer-free Linux diagnostic**;
historical replays keep their original capabilities. Manual dispatches do
not publish packages. Windows, Android and Apple are not affected by this
Linux wrapper.

## Experimental Visual source rehearsal

A development package that includes the pinned ProjectM renderer can
add the **Visual source** menu explicitly. In a clean prepared source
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
audible overlay. Measured stereo reports a candidate only for one reliable
pair and does not establish the listener's acoustic signal or a Focus
profile.

The same-repository no-publish rehearsal checks default/opt-in Dart flags,
ordinary package symbols, and the exact measured DEB's native symbols.
A synthetic 201/205 Hz stereo fixture uses a private Pulse sink, and the
packaged accessibility check exercises the five source labels after consent,
returns to Audio, closes Visualizer and checks playback remains available.
This is proposed hosted acceptance, not a physical-device result or a
Linux source-menu screenshot. The proposed normal release policy would enable these packaged modes;
older exact replays and renderer-free diagnostics retain their original capabilities.
