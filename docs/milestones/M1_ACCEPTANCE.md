# Acceptance matrix
All rows are NOT RUN until verified on a named build and target. Android emulator does not validate ARM64 execution; a Linux bundle launch is not a package installation test.

| Gate | Android | Linux |
| --- | --- | --- |
| Package identity, checksums, ABI, signing and/or Debian metadata | NOT RUN | NOT RUN |
| Clean packaged install and launch | NOT RUN | NOT RUN |
| Offline playback, import, recording, mixer and recipe persistence | NOT RUN | NOT RUN |
| Stereo, gain, headroom and audio-clock scheduling | NOT RUN | NOT RUN |
| Timer, pause, fade and all-layer stop | NOT RUN | NOT RUN |
| Lifecycle, media controls and route changes as applicable | NOT RUN | NOT RUN |
| Microphone denial/cancel and recording persistence | NOT RUN | NOT RUN |
| Verified official asset, interruption and offline replay | NOT RUN | NOT RUN |
| Two-way portable demo transfer and playback | NOT RUN | NOT RUN |
| Malformed/unsupported pack, duplicates and missing media | NOT RUN | NOT RUN |
| Update with local media and settings preserved | NOT RUN | NOT RUN |
| Assistive tech, keyboard as applicable and enlarged text | NOT RUN | NOT RUN |
| Final real-time playback soak, 45–60 minutes | NOT RUN | NOT RUN |
| Permissions, dependency notices, network and artifact audit | NOT RUN | NOT RUN |

## Early-package evidence (not final M1)
- **Linux package existence / metadata: PASS** for the early noise build, 0.1.0~alpha.1-1 amd64. SHA-256 `471cb940ca16c5ddfe74ce363912e28ccd9f21c207315bf2b501c8e02aa5f9da`. Verified Debian ordering alpha.1 < alpha.2 < stable.
- **Linux isolated package install/launch smoke: PASS** in disposable user-namespace dpkg root, dependency database bypassed on purpose inside that empty root, installed launcher actually opened `OCF Preview` via Xvfb on Pop!_OS 24.04. Verified installed binary linked to bundled Flutter and available host libraries. Normal desktop environment and actual playback are unverified.
- **Native deterministic core: PASS** on Linux; separate NDK compile passed AArch64 and 16 KiB ELF LOAD alignment for the OCF library. Android APK/device gates remain unverified.
- **Flutter analyzer / unavailable-engine UI test: PASS**, no issues and one widget test. Full acceptance rows above remain open.

## Second early preview: 0.1.0-alpha.2
- Android **PASS, artifact inspection only**: ARM64-only release APK, 16,836,945 bytes, SHA-256 `51ec9d78066a81607feff2b74657b7c17abb8c66ec0b1ec3108c7ea38cbe0cda`. Application ID `org.ocfproject.ocf.preview`, versionCode 2002, test certificate SHA-256 `768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c`, APK signing v2, verified 16 KiB ZIP and ELF alignment. No Android runtime, TalkBack, screen-lock or upgrade test performed.
- Linux **PASS, isolated installer smoke and file-preservation smoke**: 7,885,392-byte amd64 Debian package, SHA-256 `c01f10182ec016704928990a6e453bc6fa27fb2e98fb639a66944db7fa8f3b1c`. Alpha.1 → alpha.2 in user-namespace dpkg root, launcher outside checkout produced the named window in Xvfb. A test data file in the app’s XDG location survived the upgrade and removal. This is not the final in-app recipe/media upgrade gate or actual desktop-launcher test.
- **PASS, software/native behavior**: read and loop deterministic WAV without frame skips, stereo WAV/FLAC within PCM reference tolerance, MP3 decode and measured length, malformed-file rejection, worker queue ordering across concurrent wraps. Dart media test used the actual Linux native library and three real codec fixtures, verified original hash retention after deletion, rejected a malformed WAV and reopened catalog metadata. Native callback played the imported fixture into an isolated ALSA file sink and produced only zeros from the 0.35 s deadline onward in the capture. This proves software output, not physical sound, device clock or M1 end-to-end use.

## Active candidate: 0.1.0-alpha.7

Source `b3177ff18a76efed67f3e066c70d7cde536a94f1`. The status is
**BUILT / VALIDATION INCOMPLETE**. Diagnostic evidence from alpha.6 is
identified below. Neither a virtual audio device nor an emulator establishes
audible playback or successful recording on a physical Pixel.

| Gate | Status and evidence |
| --- | --- |
| 1. Package identity | **PASS.** ARM64 APK versionCode 2007 verified with persistent test certificate and 16 KiB ZIP/ELF alignment. amd64 .deb `0.1.0~alpha.7-1` metadata and desktop entry validated. The disposable Android 36 x86_64 APK uses versionCode 4007. |
| 2. Clean install and launch | **PASS for disposable targets; BLOCKED for physical Android.** Actual x86 Android APK installed and launched, including offline alpha.6 before upgrade. Paired Linux package application launched outside its source using disposable package roots; alpha.7 desktop entry launched via GIO in isolated X11, with only the launcher's path prefixed. No system install or physical desktop test. |
| 3. Offline personal workflow | **PASS for packaged Linux with an isolated software route; NOT RUN end to end on physical devices.** Managed audio/import/share, local noise, mixed playback and persisted recipes were verified separately in packaged app flows or native tests. Linux also recorded and replayed a saved synthetic take across process restart. A physical microphone take is still outstanding. |
| 4. Stereo, mix and scheduling | **PASS deterministic Linux software capture.** Separate L/R test signals, ramps/clipping, real WAV/FLAC/MP3, bounded streaming, loop/crossfade and sample-clock scheduled speech. No physical headset or DAC result. |
| 5. Sleep timer | **PASS specified deterministic checks and alpha.6 packaged short timer.** Audio-clock tests include pause, fade and cutoff of all layers/queued events. The actual alpha.6 Linux runtime removed its stream near the chosen ten seconds; alpha.6 x86 app reached timer expiry screen-off and released its service. Alpha.7 long checks below. |
| 6. Lifecycle and output | **PASS limited tests; NOT RUN for the remainder.** x86 foreground/session controls and display sleep; app re-open while already running kept the same media session (not activity recreation). Linux window-hidden audio and timer teardown exercised in software. Physical headset disconnect/interruption and true activity-destruction/recreation remain open. |
| 7. Capture | **PASS packaged Linux synthetic route; NOT RUN with a physical microphone.** Alpha.7 subscribed to the isolated 48 kHz stereo capture source, recorded a non-silent 2.25 s WAV, auditioned and saved it, then reopened and replayed it after process restart. Actual Android emulator denial left playback usable. Cancel and physical-mic playback remain unverified. |
| 8. Official content | **PASS Linux transfer, fault recovery and offline playback code.** Exact verified Comfort OCF-BOD-003, en-US, 0.3.0 from release manifest, 56,812,929 bytes, SHA-256 `a3514e59d9c139f53b24df7afee136a3e2fb0bfa54983057b28d76f1bc19a3cc`. Alpha.7 downloaded again; the network-disabled software PCM route emitted sound samples and stopped at the deadline. Injected interruption, checksum failure and cancellation left no partial file; retry succeeded. Finished recording, not separable stems or official generated DSP. |
| 9. Portable transfer | **PASS for the exercised alpha.6 Linux ↔ x86 Android path.** Real Android Files import/re-export, then packaged Linux file chooser/import preview/accepted media. Exported settings, title, optional metadata and exact synthetic WAV hash compared. Physical Pixel transfer still open. |
| 10. Import faults | **PASS local test paths.** Unsafe/truncated/damaged packages, missing media, extension handling, and overwrite-resistant/cancelled imports. Identical hash does not overwrite the original local title/role. |
| 11. Upgrade | **PASS for matched Android x86_64 builds.** In-place alpha.5 → alpha.6 retained the mix and supported re-export. Alpha.6 → alpha.7 retained the same synthetic file and mix without uninstalling. Linux isolated installer upgrade smoke and app storage persistence proved independently. Physical ARM64 update not yet tested. |
| 12. Accessibility | **PASS limited checks; NOT RUN end to end.** Android 170% controls and volume semantics reachable. Linux isolated Orca detected the app frame, AT-SPI exposed navigation labels, and keyboard focus opened Sessions. Physical TalkBack and full Linux Orca play/import/stop still open. |
| 13. Real-time soak | **PASS for alpha.7 on the two available test environments; BLOCKED for physical Android.** Linux installed x86_64 package and Android API 36 x86_64 emulator each stopped at 3601 s. Linux used an isolated 48 kHz stereo software sink; Android screen was off and its native foreground service shut down normally. These runs do not establish audible lock-screen playback or overnight reliability on a phone. |
| 14. Permissions and payload | **PASS artifact inspection.** Signed APK contains microphone, Internet, foreground playback and wake-lock permissions. Exact bundled WAV matches the synthetic source. No private audio or signing files in APK/demo kit. Public content requests are opt-in. Physical-device network runtime activity not independently captured. |
