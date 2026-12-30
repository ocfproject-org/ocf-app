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

This is an unsigned, credential-free rehearsal only. The held release-routing implementation checks the exact selected product-source
`packaging/android-release-abi-policy.json`, not a branch-local switch or the
latest checkout. Missing historical markers and the committed `held` marker
select the original ARM64/x64 pair. The `qualified` state requires distinct
SHA-256 references to separately reviewed physical-TV, Play split/runtime,
direct update/rollback, required-CI and activation receipts. Never populate
those references provisionally or from the unsigned rehearsal. The normal
protected-main review is the authority for a future activation commit; an
arbitrary draft, QA run, dispatch or local flag cannot activate publication.

On an exact original protected-main push after reviewed activation, the
candidate matrix retains both prior direct inputs and adds a separate
`preview-armv7` input. Its ordinary Play AAB contains all three ABIs and uses
the same pinned bundletool plus six synthetic device-spec checks before
retention. The protected Play admission independently derives the AAB filename
and native membership from the candidate source's Git blob, verifies the
frozen tag/notes/artifact, then binds the profile to the signed split check.
The ordinary dual AAB filename and historical admission are unchanged.

The local `prepare-local-preview-pair.py --armv7-only` selects the original
protected-main ARMv7 artifact only; `--sign` remains the existing separately
controlled local signer and is refused under the held marker. The original
pair continues to use its byte-identical two-entry receipt and legacy aliases.
The third APK has its own `OCF-ANDROID-PREVIEW-UPDATE-ARMV7.json` and exact
`.apk.sha256` sidecar. Do not replace the paired receipt/aliases or existing
global checksum/installer assets when appending the third route. Prepare and
verify the exact same-certificate physical update/rollback for the exact
candidate before publication; preparation deliberately reports
`publication_authorized: false` even after static signing.

After separately authorized append, use `verify-armv7-public-readback.py`
with the exact pre-append release JSON, resulting release and tag-ref JSON,
verified preparation directory and independently downloaded three public
files. It verifies the separate receipt/sidecar/APK bytes, exact public URLs,
asset metadata and unchanged frozen body plus every existing asset identity.
This verifier does not upload, sign, admit or mark runtime verified. The
changelog admission now expects exactly the three separate added public assets
only for an exact qualified source, leaving the original 13-asset contract
unchanged for historical and held releases.

Physical TV navigation/playback/renderer, real Play/generated-device split
runtime, direct updater install/upgrade/rollback, protected current-source CI
and actual authorized release activation remain required. No current release
or Play delivery is broadened by the committed held policy.

A private unsigned packaging or native compile is not a published installer.
Real 32-bit device startup, remote navigation, offline playback, renderer,
and an update/rollback exercise must be verified before a public ARMv7 release
lane or Play split is enabled. No current public release is altered.
