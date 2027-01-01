# Live Farfield beds in Quick Play

Choose **Quick Play → Presets → Generate live** under a supported bed. The normal row still downloads or opens a verified audio file. Live selection is temporary, so choose the file version for favorites. This is a build option. Standard builds use the existing file picker actions.

## Build locally

From the app root with Zig 0.17.1, uv, CMake and a C++17 compiler, use a separate clean checkout of [Farfield](https://github.com/kybos-science/farfield). These commands reproduce the tested source revision.

```sh
git clone https://github.com/kybos-science/farfield.git ../farfield-ocf
git -C ../farfield-ocf checkout --detach c76465ae9c8537693e491a67e44a85c225de42b5
uv run --locked --project ../farfield-ocf python tools/build_farfield.py \
  --farfield ../farfield-ocf --output build/farfield
cmake -S native -B build/native-live -DOCF_FARFIELD_ROOT="$PWD/build/farfield" \
  -DOCF_TEST_FARFIELD=ON
cmake --build build/native-live --parallel 4
ctest --test-dir build/native-live --output-on-failure
flutter test test/quick_play_realtime_test.dart
```

The test build sends output to a clock-paced null device. **Keep OCF_TEST_FARFIELD off for listening.** Use a fresh build directory when changing SDKs or disabling the option. Keep the SDK outside Flutter's build tree if you run `flutter clean`.

- On Linux, run `OCF_FARFIELD_ROOT="$PWD/build/farfield" flutter run -d linux` from a fresh Flutter build. The native CMake cache takes its initial value from the environment.
- On macOS or iOS, set the Runner build settings `OCF_FARFIELD_ROOT` to the absolute SDK directory and `OCF_FARFIELD_ARCHIVE` to `$(OCF_FARFIELD_ROOT)/lib/libfarfield.a`. Clean the build folder when switching options. The archive must match the selected platform and architectures. For an Apple Silicon simulator append `--target aarch64-ios.15.0-simulator` to the Python command and use a distinct output directory. For an arm64 iPhone use `--target aarch64-ios.15.0`. For Apple Silicon macOS use `--target aarch64-macos.12.0`. Use a single matching architecture for local testing.
- Android needs a separate SDK per ABI. For example, generate with `--target aarch64-linux-android` and pass that root to CMake for arm64-v8a only. Automated mobile packaging remains separate.

No Python, Zig compiler, EEG device or network is needed for synthesis at runtime. Before distributing an enabled build, include Farfield's LICENSE and NOTICE from the SDK in the distribution and verify each target on device.

## Integration notes

The build script reads the two app catalogs and compiles the first steady segment from each matching preset. The two filename aliases live in the generator. Rebuild whenever the catalogs, presets or engine change. Only trusted, compiled-in plans can be selected. No binary blobs or audio downloads belong in this repository.

Dart queries `ocf_farfield_available` per catalog ID. On selection it passes `ocf-farfield:<id>` as the primary Quick Play source. The existing native stream prebuffers stereo at 48 kHz and transfers the Farfield handle to its producer. The device callback drains the same bounded queue as file playback. A single pass uses a 1,200-second hold. Repeat runs continuously with no loop seam. OCF controls pause, gain, interval cues, backgrounds, fades and deadlines.

The live stream uses seed zero and 0.2 gain with a linked 0.5 peak ceiling before mixing. File mastering differs. Compare levels with the existing downloads and check sustained playback, power usage and interruptions on a physical device before enabling by default. See the [app test matrix](APP_TEST_MATRIX.md).
