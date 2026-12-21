# Normal App release candidate gates

Keep the auto-bump and tag allocator on the exact approved first-parent
source. Older releases used as notes baselines need immutable published
installer and checksum records for at least one actual installer channel.
An owner-delivered private version, an internally signed number and a
published release are different states. Preserve the privately delivered
version/code against collisions; undistributed QA at a candidate's version
does not validate the candidate's bytes.

For each candidate record the actual compiled App revision, test-harness
revision, channel, version/native code, platform/ABI/native identity,
artifact digest, and frozen changelog digest. A staged variant also needs
its content/registry pins and staged-source digest. A test-only overlay
can add evidence while the runtime stays unchanged. Do not substitute the
test revision or give a replay credit if it actually built older source.

| Channel | Evidence gate |
|---|---|
| Android GitHub Preview | Exact APK, actual ARM64 libraries and native manifest/version, Preview signer, frozen notes, and upgrade/data preservation from distributed Preview. A private locale or x86_64 test package is not a substitute. |
| Google Play | Exact AAB/code, separate Play signer and installed update. Keep provisional locale switches/assets out; a signed GitHub Preview APK is not a Play build. |
| Linux, Windows | Verify actual installer identity and ABI, installed launcher, English behavior, notes and data retention. Keep renderer-enabled and standard variants distinct. Each platform verifies independently. |
| iPhoneOS and iOS Simulator | An iPhoneOS historical receipt needs the exact native ARM64 personal-signing filename and SHA256SUMS-ios.txt, both with uploaded digests. It does not demonstrate signing, device installation or locale admission. Simulator and unsigned compile results cannot fill those gaps. |
| macOS | Debug compile and launch do not stand in for the intended distribution installer, Developer ID, notarization or installed release. |
| Other channels | Keep separate actual-package receipts. Do not infer qualification from another platform or store. |

Use native-format checks against each real candidate. Passing ordinary
English platforms can proceed independently after their own checks and
approval. Don't enable provisional locales for Play or untested targets.
Widget runs, Simulator results and targeted installed smokes are not
physical-device or full-app locale acceptance.

The release-contract tests use synthetic metadata; they do not qualify
a device, package, signing process or publication. Native verification
jobs own the actual payload.
