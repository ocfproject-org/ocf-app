# Native Apple TV development product

This separate SwiftUI/Xcode target advances OCF's Apple TV product after the
[credential-free engine feasibility proof](../qa/README.md). It is **not a
signed TestFlight or App Store build, does not install on a physical Apple TV
from these artifacts, and does not replace the iPhone/iPad app**. Its development
bundle identifier is `org.ocfproject.ocf.tvos.development`. No Store record,
release workflow, account, signing certificate or profile is created by this
lane. The tvOS 17+ deployment target is a source target, not a verified minimum
device compatibility claim; hosted Xcode tests must establish actual runtime.

## A small real offline product slice

- **Library:** a single explicitly labeled one-minute *Settle and return*
  caption-guided practice. It is not an official Focus recording, spoken
  narration, Energy Ball/REBAL implementation, or the full OCF catalog.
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
  lane changes. Full narration and Focus-bed mixing remain future native TV
  features. Left/right stereo check uses the existing ordinary OCF files; this
  does not certify physical headphone routing, HDMI or Bluetooth.
- **Guide:** exact selected sections from the repository's OCF listening help,
  explicitly labeled as general reference excerpts. The native local guide
  and all controls/lesson captions are available in en-US, Spanish, pt-BR,
  French, and Simplified Chinese, with automatic OS locale and saved manual
  selection. No online link or catalog completeness is implied.
- **Settings:** native UserDefaults retain app volume, independent next-session
  rain/cue gains, language and reduced motion across process launches. Respect
  the system accessibility Reduce Motion preference. The screen wake override
  is limited to active animated playback, released for pause, seek, stop,
  static presentation and background. No account, cloud service, recording,
  third-party analytics, network or microphone access.

The lesson's `Copy.json`, current source-bound `Guide.json`, original rain loop,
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
and cue without modifying the canonical help source:

```sh
python3 tvos/product/generate_resources.py --check
python3 tvos/product/generate_resources.py  # when intentionally updating guide/source
python3 -m unittest discover -s packaging/apple/tests -p 'test_tvos*.py' -v
```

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
persistence across a process restart and five localized library/guide routes. Native real
screenshots and sanitized test evidence only are uploaded, never a device
package, signed binary, test runner or Store installer. Failure or missing SDK,
runtime, tests or screenshots fails the lane, rather than admitting a compile
only result. Xcode native/remote results are pending until actual CI returns.

The actual product work after this slice includes a full source-bound catalog,
full local/download integrity and purgeable-cache handling, all applicable guide
and custom session data contracts, true independent Focus+narration+ambience
controls, guided scenes with captions and aphantasia options, physical remote
and stereo headphone routing/audio interruption/HDMI acceptance, accessibility
and full locale review, and proper native layered app icon/Top Shelf assets.
No Store submission until the actual native device product and separate Apple
platform, entitlements, provisioning, signing and review gates are verified
and authorized. Experimental Labs visuals remain out of this ordinary TV slice.
