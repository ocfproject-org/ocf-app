# Live Farfield beds

**Generate live** is an optional audio source in builds with the Farfield SDK. A verified download and its live version are separate choices. An ordinary build keeps the file options and hides generation. Audio synthesis runs offline and requires no Python, Zig, EEG device or downloaded recording at runtime.

## Choosing and saving a source

Use **Generate live** beside the existing source choices. Search by preset name. On screens with preview, you can listen for up to 30 seconds before selecting a row. Leaving the picker stops the preview. The 17 matching Quick Play downloads also retain their original inline generation action.

| In OCF | Live behavior |
| --- | --- |
| Quick Play | Choose a primary sound and an independent background. Set a duration, pick a clock time or choose **Until stopped**. Favorites remember both sources and their gains. |
| Local playback and mixes | Use a standalone source or the background, tone or generated layer in a working or named mix. Voice remains independent. |
| Timeline and reusable blocks | Choose a bed per block or a continuous background. A live bed fills the block at its exact length. Adjacent sections with the same plan share oscillator state. A generated interval reminder plays a four-second excerpt. |
| Focus journeys | Select preparation beds, hold beds and continuous ambience. A live selection is independent of verified file identity. Focus 20 retains the silent sleep hold. |
| Personal and custom functions | Choose the Focus 10 and Focus 11 beds for assembled recordings without changing accepted takes. |
| Affirmations and visual practices | Generate an affirmation bed or a visual practice bed and background while keeping recorded speech. |
| Replace and reuse | The replacement tools accept compatible live sources. An excerpt tied to a specific original file or offset needs editing in the block editor. |
| Saved sessions and My Morning | Live IDs survive save, reopen, pinning and transfer. FLAC export renders the session audio. JSON and ZIP retain references without creating a recording for each bed. |
| Apple TV | In a live-enabled TV build, select a practice bed or start standalone playback. Rain remains the default. See the [TV guide](../tvos/product/README.md). |

Official recordings and Smart Play combine already mixed audio packets. They have no independent editable bed. Use an editable session with separate voice and bed sources to generate a new bed. Voice takes, premixed preparations, stereo checks and system notification sounds keep their existing formats.

The session capability `ocf.farfield.live.v1` identifies a required live source. Only a known compiled ID is portable. A build missing that plan cannot play the session. It keeps the saved reference and never silently substitutes a file or another preset. Existing file-only recipes keep their previous schema. Live timeline ZIPs omit file-window compaction and keep all selected recordings.

A pause preserves synthesis state. FFBD has no random-access API. A seek within the first second replays that prefix. A deeper seek restarts the steady generator at the requested session time. The voice, cues, fades and end time retain their positions. The generated waveform after a deep seek can differ from uninterrupted playback.

## What the 43 choices play

A live choice plays a continuous **bed** from a preset. OCF owns the session length, fades and transport. The native one-shot fallback is 20 minutes. Explicit timers and timeline blocks can extend beyond 20 minutes without replaying an audio file. Quick Play can run continuously.

The catalog covers all 43 YAML files at [the tested revision](https://github.com/kybos-science/farfield/tree/50777cfcd56735820e2ebf48c35fe2b2822ea695/presets). The original 17 download IDs and titles are preserved and 26 additional presets have live entries only. The app maps `focus-11` to `focus-11-gamma-theta-pink.yaml` and `wake-beta` to `wake.yaml`. All other IDs match the source filenames.

Farfield's `compile_bed` chooses the default steady section for 41 presets. The two remaining programs have multiple stages and no default bed. Their live entries explicitly identify the selected section.

| Choice | Zero-based segment | Audio |
| --- | --- | --- |
| SAM gamma | 0 | Closed path at 40 Hz |
| Sleep 90 | 3 | Sustained delta at 1 Hz from the 40–65 minute section |

These selections do not perform the full staged programs or add a return sequence. The eight 44.1 kHz definitions compile directly onto OCF's 48 kHz clock before synthesis, preserving frequencies and timing. Some upstream arrangements are unverified approximations. See the [Farfield notice](../native/third_party/farfield/NOTICE).

## Build and test locally

Use Python 3.12, Zig 0.17.1, CMake 3.18 or newer and a C++17 compiler. In an isolated Python environment, install the compiler dependencies with `python -m pip install numpy==2.3.5 PyYAML==6.0.3`. Place `zig` on PATH. From the app root, use a separate clean checkout of [Farfield](https://github.com/kybos-science/farfield).

```sh
git clone https://github.com/kybos-science/farfield.git ../farfield-ocf
git -C ../farfield-ocf checkout --detach 50777cfcd56735820e2ebf48c35fe2b2822ea695
export FARFIELD_SOURCE="$PWD/../farfield-ocf"
python -m unittest -v tools.test_build_farfield
python tools/build_farfield.py --farfield "$FARFIELD_SOURCE" --output ../farfield-sdk
cmake -S native -B build/native-live -DCMAKE_BUILD_TYPE=Release \
  -DOCF_FARFIELD_ROOT="$PWD/../farfield-sdk" -DOCF_TEST_FARFIELD=ON
cmake --build build/native-live --config Release --parallel 4
ctest --test-dir build/native-live -C Release --output-on-failure
flutter test test/quick_play_realtime_test.dart test/farfield_sources_test.dart
# Linux only, exercise the actual Dart-to-native boundary on a null device.
OCF_FARFIELD_PACED_NULL=1 LD_LIBRARY_PATH="$PWD/build/native-live" \
  flutter test --concurrency=1 test/farfield_sources_test.dart
```

The native tests use a clock-paced null device. **Keep OCF_TEST_FARFIELD off for listening.** Use a fresh build directory when switching SDKs or disabling the option. Keep generated SDKs outside Flutter's build tree so `flutter clean` preserves them.

## Enable a listening build

- **Linux** uses the host SDK. Run `OCF_FARFIELD_ROOT="$PWD/../farfield-sdk" flutter run -d linux`. For a different CPU, pass `--target x86_64-linux-gnu` or `--target aarch64-linux-gnu` when generating the SDK.
- **Windows** uses an MSVC SDK. In PowerShell, run `python tools/build_farfield.py --farfield ../farfield-ocf --target x86_64-windows-msvc --output ../farfield-windows`, then `$env:OCF_FARFIELD_ROOT = (Resolve-Path ../farfield-windows).Path` and `flutter run -d windows`. ARM64 uses `aarch64-windows-msvc`.
- **Android and Android TV** use `python tools/build_farfield.py --farfield ../farfield-ocf --bundle android --output ../farfield-android`. Run `OCF_FARFIELD_ROOT="$PWD/../farfield-android" flutter run` with an Android device selected. For a separately staged native engine, set the same environment variable during native staging. CMake selects `arm64-v8a`, `x86_64` or `armeabi-v7a` for the active ABI.
- **iOS, macOS and tvOS** use `python tools/build_farfield.py --farfield ../farfield-ocf --bundle apple --output ../farfield-apple` on a Mac with Xcode. Set the absolute path of `../farfield-apple` as the Runner build setting `OCF_FARFIELD_ROOT` or export it when configuring the TV engine. CMake folds the matching archive into `libocf_engine.a`. Device and simulator SDKs stay separate. The macOS and simulator archives include both arm64 and x86_64.

A single matching SDK generated with `--target` also works. Example targets include `aarch64-ios.15.0`, `aarch64-ios.15.0-simulator`, `aarch64-macos.12.0` and `aarch64-tvos.17.0`. Keep separate output directories per target and bundle.

The pinned Zig source indexes its FFT lookup table with a masked 64-bit integer. For 32-bit Android only, the build tool uses a temporary copy of the source with an explicit `@intCast` after the mask. This leaves the upstream checkout unchanged. Remove the adaptation when upgrading to a revision supporting 32-bit indices directly.

## Integration and maintenance

The generator reads both file catalogs and the live-only titles. It checks that every upstream YAML file maps to exactly one ID, compiles trusted plans and checks the generated Dart catalog and bundled notices. To update a pin, review source names, section selections, titles, notices and the ARMv7 adaptation. Pass `--update-catalog` to regenerate `lib/farfield_live_catalog.dart`, review the changes and rebuild every SDK. Keep SDK binaries and PCM out of source control.

Dart checks `ocf_farfield_available` for each ID before offering it. Native playback resolves `ocf-farfield:<id>` against the embedded plans. The existing stream producer prebuffers stereo at 48 kHz and the audio callback drains the same bounded queue as file playback. The live stream uses seed zero and one fixed gain per bed for both ears. A linked 0.5 peak ceiling guards both channels before mixing.

### Provisional level calibration

The host engine measures each bed's first 30 seconds of stereo PCM with seed zero. The fixed multiplier targets −24 dBFS RMS across both channels. This preserves the stereo balance and avoids large jumps when switching presets. The app reads the compiled gain without a measurement pass. Equal RMS does not guarantee equal perceived loudness. File mastering differs.

After changing audio definitions or the engine, add `--calibrate` to the SDK command and review `tools/farfield_gains.json`. This builds a matching host library in Farfield's `zig-out` directory and measures one second at a time. The catalog tests check the first three seconds of every bed against the target and the peak ceiling.

Compare levels with the existing downloads and check sustained playback, power usage and interruptions on physical devices before enabling by default. See the [app test matrix](APP_TEST_MATRIX.md).

The optional [Farfield workflow](../.github/workflows/farfield-native.yml) runs on manual dispatch only. It builds test binaries and does not sign or distribute apps. Successful cross-compilation verifies target artifacts. Device playback, interruptions, audio routing and battery behavior still need hardware checks.

## Future Smart Play option

A future narration-only distribution could package verified voice clips with their cue times and preparation choices. Smart Play could then assemble those clips against an independently adjustable Farfield bed on the device. That needs a separate catalog of narration, exact clip boundaries and timing checks against the published mixes. Current Smart Play continues to use the original mastered recordings.
