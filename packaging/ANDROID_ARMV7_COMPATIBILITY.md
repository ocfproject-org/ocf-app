# Android ARMv7 Preview compatibility (candidate)

Some Android TV devices run a 32-bit Android userspace even on 64-bit-capable
hardware. A single-ABI `armeabi-v7a` Preview is built with Flutter's
`android-arm` target and the same pinned OCF audio engine, ProjectM, and
ordinary locale payload as the other Preview targets. The existing public ARM64/x64 Preview pair and normal Play release routing
remain unchanged. The explicit held Play qualification route below builds
all three ABIs without signing or distribution.

Android's [16 KB page-size documentation](https://source.android.com/docs/core/architecture/16kb-page-size/16kb)
limits 16 KiB page-size kernels to ARM64, with x86_64 test emulation. ARMv7
uses a 4 KiB userspace. The pinned 32-bit NDK `libc++_shared.so` is independently
checked against its installed NDK source bytes and 4 KiB-or-greater alignment;
app-built native libraries continue to require 16 KiB alignment, and APK ZIP
alignment stays 16 KiB. Existing ARM64 and x64 requirements remain unchanged.

The 32-bit update receipt name is `OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json`,
separate from the existing paired receipt so already-installed 64-bit clients
continue receiving the exact two-ABI format. ARMv7 refuses the legacy receipt
and the 64-bit clients refuse ARMv7 receipt entries. All existing package,
signer, SHA-256, system API, version, ZIP-member, and installer checks apply.

## Held Play qualification

`stage-android-projectm.sh` accepts `armv7-arm64-x64` and
`rehearse-play-aab.sh --include-armv7` requires the full pinned measured
renderer and regular locale payload. `check-play-bundle-splits.sh
BUNDLE CODE SHA --include-armv7` generates short-lived synthetic signing keys
and verifies all three device ABIs on API 24 and 36; API 23 is rejected. The
usual invocation still rejects ARMv7 and retains both existing 64-bit ABIs.
The explicit pinned `BUNDLETOOL_JAR` or `BUNDLETOOL_CLASSPATH` route requires
version 1.18.3 and avoids an ambiguous local Gradle dependency classpath.

This is an unsigned, credential-free rehearsal only. The actual hosted
candidate workflow, artifact/admission identity and separate release receipt,
public updater round-trip, physical TV navigation/playback/renderer and rollback
must all be qualified before enabling the third ABI in releases.

A private unsigned packaging or native compile is not a published installer.
Real 32-bit device startup, remote navigation, offline playback, renderer,
and an update/rollback exercise must be verified before a public ARMv7 release
lane or Play split is enabled. No current public release is altered.
