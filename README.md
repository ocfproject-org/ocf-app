# OCF Preview

See the [app changelog](CHANGELOG.md) for what changed in each preview and release.
Offline native Open Consciousness Functions preview, independent of the OCF
audio edition version. Documentation: [M1 plan](docs/milestones/M1_PLAN.md),
[status](docs/milestones/M1_STATUS.md), [acceptance](docs/milestones/M1_ACCEPTANCE.md),
and [recipe interchange](docs/SESSION_PACKS.md).

## Download
Open [OCF app releases](https://github.com/ocfproject-org/ocf-app/releases)
and choose a published build with an asset for your platform. Each release
lists its available packages, checksums, and install instructions. Not every
release has every package.

| Platform | What to look for |
| --- | --- |
| Android (ARM64) | Signed Preview APK. The GitHub Preview is a separate app from the Google Play Closed Alpha. |
| Linux (x86-64) | DEB for Ubuntu/Pop!_OS 24.04-class systems. |
| Windows (x64) | Portable ZIP for Windows 11. Extract the full archive before launching. |
| iPhone (arm64, iOS 15+) | Advanced personal-signing IPA. Follow the release's iPhone instructions; it is not a TestFlight or App Store build. Physical-device compatibility has not been verified. |
| macOS | No signed and notarized installer is published yet. |

Back up your local data before switching install channels or signing
identities. Do not uninstall an existing app to switch channels until you
have verified your backup.

## Listening
- **Quick tour:** the first-run card is optional. Dismiss it or finish the tour
  to hide it; reopen it from Settings any time.
- **Play:** play local stereo audio or generic noise; choose independent mixer
  levels, a measured spoken-clip offset and repeat gap, and an optional silent
  sleep timer. A pause freezes session time. A new process starts stopped.
- **Library:** import WAV, FLAC, or MP3 through the system picker, add a bundled
  synthetic stereo reference, or explicitly download an official recording.
  Imported copies retain their original bytes and hash; deleting the external
  file does not remove the managed copy. The official path verifies the live
  catalog's matching release manifest and the complete recording before offline play.
- **Create:** record and audition a spoken clip, optionally save a text note
  with an affirmation, build a mix, or exchange a recipe JSON or a ZIP with
  explicitly selected audio. ZIPs may contain personal recordings and notes
  only if you choose them. An imported mix does not auto-play.
- **Settings → Appearance:** System follows the device light/dark setting.
  Choose Light or Dark to set and keep an override on this device. Settings
  also lists local privacy and licenses, and opens session interchange.
- **Settings → About OCF → App diagnostics:** review or clear a small,
  rotating log of predefined app steps, failure codes and safe frame
  categories. No raw error text, file paths, account or device identifiers,
  recordings, titles or settings are logged. The report can include OS
  version, app version/build and architecture; device make/model is
  optional and off by default. An optional note stays in memory until you
  leave the report. Review before copying, opening an email draft, or
  opening a public GitHub draft (paste the reviewed text yourself).
  Android, Linux and Windows can preview an optional PNG or JPEG in the
  report without saving the original. On Android, Share on this device
  opens the system share sheet with the reviewed text and selected preview
  image after you tap it. The image is temporarily cached with read-only
  access for the app you choose. The email and GitHub draft buttons do not
  attach images; attach one yourself if you like. The app never sends a
  report for you.

Android foreground playback uses one shared native engine. Audio focus loss
pauses, and reconnecting does not automatically resume private speech.
On Linux, closing the window stops playback; ordinary minimization does not
close the app. OS force-stop, process kill, or system suspension is not playback.
Device-specific validation status is in the acceptance matrix.

## Build and verify
Flutter 3.50.1 (Dart 3.14.0); `pubspec.lock` locks the Dart packages.
Run `flutter pub get --enforce-lockfile`, `flutter analyze --no-pub`, and
`flutter test --no-pub --concurrency=2` before packaging. The **Default app
tests** workflow runs these checks on pushes and pull requests, with a
separate named check for the Android picker handoff regression. These tests
do not replace the installed Android document-picker journey or other
platform-specific device checks.
`tool/check-native.sh` generates deterministic fixtures and tests the native
clock, stereo mixer, bounded stream, loop/crossfade, and recorder worker.
The default workflow runs it in a separate Linux job without audio hardware.
FFmpeg is needed only for these developer fixtures, not for recording or playback.
See the acceptance file for packaged/device test commands and limits.

### Linux x86_64
On Pop!_OS/Ubuntu 24.04 amd64, build with clang, a GNU C++ development
toolchain, GTK 3 development headers, pkg-config, CMake, and Ninja.

```sh
flutter build linux --release --no-pub
packaging/build-deb.sh build/linux/x64/release/bundle 0.1.0~alpha.8-1 ocf-preview_0.1.0~alpha.8-1_amd64.deb
```

For normal installation on the supported baseline use your package installer
or `sudo apt install ./ocf-preview_0.1.0~alpha.8-1_amd64.deb`. Open **OCF Preview**
in your launcher. The package requires no Flutter SDK or compiler to run.

### Android ARM64
Use JDK 21, Android SDK 36, NDK 27.1.12297006 and SDK CMake 3.22.1. Gradle's
wrapper distribution is pinned. Release builds use a **local testing** identity,
not a production publisher key. Set `OCF_ANDROID_SIGNING_DIR` to a private
persistent directory with `test-identity.p12` and its password in `secret`
(both mode 0600). Use alias `ocf-preview` and the same password for store and
key. Back up the identity securely outside the project; never publish the key.

```sh
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64
packaging/check-apk.sh build/app/outputs/flutter-apk/app-arm64-v8a-release.apk \
  "$ANDROID_HOME/build-tools/36.0.0" EXPECTED_CERT_SHA256
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Application ID: `org.ocfproject.ocf.preview`. ARM64 ABI-split version codes
are monotonic (for example 2007 → 2008). Use the same identity for updates.
Do not use an x86 emulator APK to replace the ARM64 device test.
iOS and macOS scaffolds are not verified platform support.

### Windows x64 preview path (native runner verification pending)
Build on Windows 11 x64 with Flutter 3.50.1 and Visual Studio's **Desktop
development with C++** workload and Windows SDK. Verify these with
`flutter doctor -v`. Then run:

```powershell
.\packaging\build-windows-preview.ps1 -SmokeLaunch
```

The script produces an unsigned portable ZIP and SHA-256. Extract the whole
ZIP, keep its DLLs and `data` directory together, then open `ocf_preview.exe`.
The [Microsoft Visual C++ x64 runtime](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist) must already be installed. No Flutter
SDK or account is needed to run the resulting app. App data is stored below
`%LOCALAPPDATA%\OCF Preview`. Closing the window exits the app. The optional
smoke verifies the extracted executable opens a window; real audio output,
sleep timer, recording, and Windows file dialogs need separate native tests.
Cross-compiling the engine library alone does not verify the app.

## Translations

See [Contribute translations](localization/CONTRIBUTING.md) for draft PRs,
review and release rules.

## Privacy and licensing
The app makes network requests only on explicit official catalog/download
actions. It has no login, telemetry, required backend, voice model, subscription
or automatic uploads. Personal recordings and imported media are stored separately
from public pinned downloads. The sample and generic noise are test/generic audio,
not an official OCF or Farfield generator. The downloaded official edition is
a complete recording and not split into stems.

Application source and original synthetic fixtures: Apache-2.0. The
[miniaudio notice](native/third_party/README.md) is separate. Public OCF audio
continues to carry its release's own terms and is not bundled with the app
or the synthetic portable demo.
