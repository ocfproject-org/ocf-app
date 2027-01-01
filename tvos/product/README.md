# Native Apple TV development product

This separate SwiftUI/Xcode target advances OCF's Apple TV product after the
[credential-free engine feasibility proof](../qa/README.md). It is **not a
signed TestFlight or App Store build, does not install on a physical Apple TV
from these artifacts, and does not replace the iPhone/iPad app**. Its development
bundle identifier is `org.ocfproject.ocf.tvos.development`. No Store record,
release workflow, account, signing certificate or profile is created by this
lane. The tvOS 17+ deployment target is a source target, not a verified minimum
device compatibility claim; hosted Xcode tests must establish actual runtime.

## Native offline product milestones

- **Library:** a single explicitly labeled one-minute *Settle and return*
  caption-guided practice. It is not an official Focus recording, spoken
  narration or Energy Ball/REBAL implementation.
- **Player:** the existing native `ocf_play_timeline_v2` engine assembles an
  original quiet rain bed and three simple timing markers at 20, 40 and 55
  seconds. The caption and slow decorative visual use the native consumed-frame
  clock. Start, pause, resume, ±10-second seek (including paused seek), Stop,
  Menu/back, and Play/Pause use Apple TV's native focus and remote commands.
  Captions are always present and the picture is optional; the visual is not a
  forced breathing clock. There is no autoplay.
- **Audio:** live app-volume control uses the existing native master gain.
  Rain and cue levels are independently adjustable before the next practice,
  including complete mute for either source; the timeline ABI currently mixes
  these lanes at assembly, so the UI honestly does not promise live independent
  lane changes. Optional Farfield builds can substitute a live preset for
  rain. Left/right stereo check uses the existing ordinary OCF files; this
  does not certify physical headphone routing, HDMI or Bluetooth.
- **Browse functions:** all 59 current public written function guides and 73
  canonical documented cue procedures, grouped in 12 categories, in five
  exact source-pinned languages (non-English text retains its provisional
  status). The remote-friendly grid has category, page and local-favorite
  filtering. Detail pages show preparation, purpose, current cue steps, usage,
  explanations, tips, duration and related functions. The native display
  preserves original English recorded-cue identity and the reviewed native
  display cues; none of the written translations is presented as localized
  audio. No recording URLs, raw audio assets, transcript downloads, old
  procedures, private Labs kits or catalog network access are included.
  Favorites are locally saved stable public function IDs; this is not
  cross-device sync or an audio-library favorite.
- **Visual practice:** an optional silent, original procedural horizon scene
  opens from Library or over the existing audio lesson. The native public
  Focus, Relax and Reset guide command IDs resolve to their exact source-pinned
  current written steps in the selected locale, one manually advanced step at
  a time. Missing source data falls back to a silent timer, not invented or
  automatically timed instructions. A monotonic timer offers 5, 10, 20 and
  30 minutes, pause/resume, ±30-second seek, stop and optional repeat. Neither
  timer progress nor repeating advances the authored steps. Never hold the
  breath for this timer; follow the manual instructions only as comfortable.
  Fullscreen scene mode retains visible couch controls and source text;
  static mode, system and saved app Reduce Motion settings are honored.
  Duration, repeat, motion, fullscreen mode and stable guide selection are
  independently retained locally. The overlay adds **no audio** and does not
  stop, seek, pause, restart or adjust the underlying native audio lesson on
  entry or exit. It can coexist with running or paused lesson audio; remote
  Play/Pause within the overlay controls only the visual timer, and returning
  restores the original audio controls. Backgrounding retains existing app
  audio safety behavior and pauses the visual timer. There is no official
  recording narration, cue timestamp synchronization, private Labs scene,
  breathing metronome or claim of a complete Focus visualization library.
- **Guide:** exact selected sections from the repository's OCF listening help,
  explicitly labeled as general reference excerpts. The native local guide
  and all controls/lesson captions are available in en-US, Spanish, pt-BR,
  French, and Simplified Chinese, with automatic OS locale and saved manual
  selection. No online link or official recording availability is implied.
- **Settings:** native UserDefaults retain app volume, independent next-session
  rain/cue gains, language and reduced motion across process launches. Respect
  the system accessibility Reduce Motion preference. The screen wake override
  applies to active animated playback and standalone live listening. It is
  released for pause, seek, stop and background. No account, cloud service, recording,
  third-party analytics, network or microphone access.

The lesson's `Copy.json`, current source-bound `Guide.json`, reviewed public
`Catalog.json`, original rain loop,
original short nonmusical cue, OCF launcher art and stereo checks are bundled
resources, not purgeable media caches. The user can repeat this single lesson
without internet or previously downloaded catalog files. The quiet marker is
an authored 250 ms 620 Hz single-frequency tone with a raised-cosine envelope;
no music, third-party sample or protected recording is assembled or reproduced.
The project uses OCF's existing Cosmic Path artwork in the app itself, not a
production layered tvOS icon or Top Shelf submission asset. The synthetic rain
provenance is in [`assets/ambience/README.md`](../../assets/ambience/README.md),
and the branding provenance in [`assets/branding/README.md`](../../assets/branding/README.md).
The added copy, cue and code are Apache-2.0. Regenerate and validate the guide
and cue without modifying the canonical help source. `project_catalog.py`
verifies the same eighteen exact English/localized guide/index/browse/prose
input SHA-256 pins as the admitted ordinary app; it generates only current
written guide fields and never rewrites English or generates a translation:

```sh
python3 tvos/product/generate_resources.py --check
python3 tvos/product/project_catalog.py --check
python3 tvos/product/generate_resources.py  # when intentionally updating guide/source
python3 tvos/product/project_catalog.py      # when intentionally updating reviewed guide pins
python3 -m unittest discover -s packaging/apple/tests -p 'test_tvos*.py' -v
```

## Optional live Farfield playback

The Apple TV product uses the same embedded plans and native engine as the
Flutter app. With a matching SDK, open **Library → Farfield · Generate live**
or the background button on the practice page. Browse the 43 presets using
the page arrows. Select a preset, then use **Start** or the remote Play/Pause
button. Standalone playback defaults to **Until stopped**. Select the duration
button to cycle common times and use −/+ for individual minutes, up to 24 hours.
Pause freezes the native timer. Back stops playback.

**Use in practice** saves only the selected preset ID as the background of
the one-minute lesson. It retains the caption clock, cue positions, seek,
volume and the separate visual practice. **Use rain in practice** restores
the bundled rain file. Standalone listening never overwrites this choice.
The default build shows only the original rain practice. When a saved live
preset is unavailable, the lesson shows and plays rain without erasing the ID.

Build the [Farfield SDK](../../docs/FARFIELD.md) with `--bundle apple`.
Set `OCF_FARFIELD_ROOT` to its absolute output directory before running
the existing development rehearsal. CMake picks the `appletvos` or
`appletvsimulator` archive and includes it in the static engine. All TV
projects include Farfield's LICENSE and NOTICE. Use a clean build when
switching SDKs. Do not enable the null device on TV.

To check the Swift transport on a Mac, use a separate **host** Farfield SDK,
the null output device and the same Swift playback source as the TV app.
From the app root, with `OCF_HOST_FARFIELD` pointing at that SDK, run

```sh
work="$(mktemp -d)"
cmake -S native -B "$work" -DOCF_FARFIELD_ROOT="$OCF_HOST_FARFIELD" \
  -DOCF_TEST_FARFIELD=ON -DCMAKE_BUILD_TYPE=Release
cmake --build "$work" --target ocf_engine --parallel 2
cp tvos/product/Resources/SettleCue.wav assets/ambience/rain.flac "$work/"
xcrun swiftc -parse-as-library -import-objc-header native/engine.h \
  tvos/product/TVPlayback.swift tvos/product/Tests/Farfield/main.swift \
  -L "$work" -locf_engine -Xlinker -rpath -Xlinker "$work" -o "$work/playback"
"$work/playback" --expiry
```

The exercise checks every live source, pause/resume with and without a
timer, natural expiry after a minute, a paused lesson seek, caption selection
and switching back to rain. Omit `--expiry` for a shorter test.
The executable also accepts `--file-only` when linked to a plain engine to
check that the live picker is hidden. Test actual remote focus, playback
quality, routing and wake behavior separately on Apple TV.

## Evidence and verification

On a local Linux development machine, use an isolated build directory. The
optional native mixer verifier calls the existing offline native renderer for
the exact 60-second lesson configuration and checks the two independently
muted lanes and all three cue positions; it requires `flac` and never opens an
output device or uses any external audio. Its temporary outputs are deleted.

```sh
cmake -S native -B /path/to/owned-tv-native -DCMAKE_BUILD_TYPE=Release
cmake --build /path/to/owned-tv-native --target ocf_engine --parallel 2
python3 packaging/apple/tvos-product-offline-audio.py /path/to/owned-tv-native/libocf_engine.so
```

On an authorized ARM64 Mac or hosted GitHub runner with Xcode 26.5, CMake and an
installed Apple TV Simulator runtime:

```sh
bash packaging/apple/tvos-product-rehearsal.sh "$RUNNER_TEMP/ocf-tvos-product"
```

The isolated credential-free draft PR workflow checks exact reviewed source,
compiles the existing engine and actual native Xcode product for both Apple TV
device and Simulator SDKs, validates Mach-O platforms, exported native symbols,
bundle identity and byte-identical assets (the native development target disables Xcode PNG
compression and text stripping to preserve the original brand bytes), then
creates an owned Simulator. The
actual XCUI tests drive the native library and remote focus, read the actual
player clock/status derived from the C engine and check pause, paused seek,
resume, Stop, return to library/guide, reduced-motion and independent gain
persistence across a process restart and five localized library/guide routes. The catalog tests additionally drive
source-bound guide selection, category/page changes, cue instructions, favorite
filtering and cold-restart retention, and localized catalog/detail routes.
The visual stage adds an executable production Swift timer/selection acceptance
harness (strict on the authorized native host), plus real remote tests for
20/30-minute setup, repeat, manual cue selection, static/fullscreen display,
paused seek, cold persistence and unchanged running/paused native audio.
The prerequisite catalog native gate passed three real Simulator tests and 30
verified 1080p captures in [run 52099485395](https://github.com/ocfproject-org/ocf-app/actions/runs/52099485395)
before the catalog merged. The visual stage may now run the existing
credential-free rehearsal only from its explicitly named same-repository
branch targeting main. Linux source checks do not establish native UI behavior;
an absent Swift compiler is reported as a skipped local model test, never as a
completed runtime test.
Native real
screenshots and sanitized test evidence only are uploaded, never a device
package, signed binary, test runner or Store installer. Failure or missing SDK,
runtime, tests or screenshots fails the lane, rather than admitting a compile
only result. Xcode native/remote results are pending until actual CI returns.

The actual product work after this slice includes verified official recording
downloads, full local/download integrity and purgeable-cache handling,
complete preparation/transcript/learning histories, all applicable custom
session data contracts, true independent Focus+narration+ambience
controls, broader authored guided scenes with captions and aphantasia options, physical remote
and stereo headphone routing/audio interruption/HDMI acceptance, accessibility
and full locale review, and proper native layered app icon/Top Shelf assets.
No Store submission until the actual native device product and separate Apple
platform, entitlements, provisioning, signing and review gates are verified
and authorized. Experimental Labs visuals remain out of this ordinary TV slice.
