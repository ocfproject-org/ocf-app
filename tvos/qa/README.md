# Apple TV native SDK feasibility (QA only)

**This is an engineering proof target, not the OCF tvOS product, a TestFlight
build, a macOS/iOS replacement, or an installable distribution.** Flutter
explicitly does not support tvOS as described in the
[official iOS deployment guide](https://docs.flutter.dev/deployment/ios).
The existing iPhone/iPad Runner must remain unchanged. A native Apple TV
product is a [separate platform](https://developer.apple.com/tvos/get-started/)
and requires a distinct Xcode target for actual distribution.

This source-only QA lane links the existing OCF C++ stereo audio engine
against the actual tvOS device SDK and tvOS Simulator SDK. The separate native
SwiftUI simulator-only app has a small remote-focusable playback surface and
the project's existing public, synthetic two-second stereo FLAC fixture. It
does **not** contain official recordings, guided lessons, Stillwater, an app
catalog, credentials, or user data. There is no Store upload, production
bundle identity, signing key or provisioning profile access. A device SDK
link is not a physical Apple TV install.

## Reproduce on an authorized macOS ARM64 runner

Use Xcode 26.5 with the installed Apple TV Simulator runtime and CMake. The
credential-free draft PR workflow pins the exact reviewed source, uses
read-only repository access, and runs:

```sh
bash packaging/apple/tvos-native-feasibility.sh "$RUNNER_TEMP/ocf-tvos-qa"
```

The directory must be empty and owned by the caller. The proof:

1. Uses `xcrun --sdk appletvos` and `appletvsimulator` independently, and
   compiles the same native engine with `CMAKE_SYSTEM_NAME=tvOS`.
2. Links Swift against the C engine archive and the existing FLAC archive,
   checks the actual Mach-O platform via `vtool`, and checks the existing
   engine's Play/Pause/Seek/Resume/Stop and position symbols.
3. Stages only a simulator QA bundle with `UIDeviceFamily=3` and an independent
   `org.ocfproject.ocf.tvos.qa` bundle identifier. No device app is packaged.
4. Creates one uniquely named Simulator from a real installed tvOS runtime
   and deletes only that Simulator after the test.
5. Launches the native simulator app with an explicit self-test argument. It
   calls the actual C engine for local fixture duration, clock advancement,
   paused clock stability, paused seek, resumed clock advancement and stop.
   The app reports pass only after each condition actually holds. The test
   receipt is a transient local QA cache file and screenshot; the workflow
   uploads evidence only, not installers.
6. On a missing SDK/runtime, compile/link/clock/seek failure, or failed
   Simulator route, the workflow fails closed and retains available
   diagnostic receipts. A native link success does not imply Simulator or
   physical remote/audio acceptance.

The screen's Play/Pause/Seek/Resume/Stop buttons are a native tvOS focusable
feasibility surface. The automated engine test does not simulate a real
Siri Remote or certify accessibility, physical stereo headphones, interruption,
HDMI routing or production-grade lifecycle handling.

## Product work after feasibility

Use shared public OCF catalog/guide/session formats and the existing stereo
engine where it actually passes tvOS gates. Implement the full applicable
native TV app, not this QA screen as a substitute. Preserve independent Focus
bed, narration, background source and layer levels, a living playback clock,
saved preferences, transport, local file/cache integrity, privacy and complete
localization. TV-specific import/recording capabilities must be presented
accurately. Use the native Apple TV focus engine for all interactive controls.

For a couch-first guided visualization later, keep a self-contained approved
scene/caption/audio set available offline even when purgeable media caches
are cleared. Optional downloads are explicitly re-downloadable; no account
or iCloud dependency. Actual scene/caption timing, remote navigation,
play/pause/seek, display wake release, independent narration and Focus bed,
reduced motion, and a visible stereo test require separate native and
physical-device proofs. Existing Stillwater and Energy Bar experimental
assets remain Labs-only and are not bundled here.

A separate tvOS target, platform metadata, correct signing/provisioning,
actual TestFlight/public-review authorization and real TV acceptance remain
independent work. Do not upload this feasibility target or declare the iOS
IPA compatible with Apple TV.
