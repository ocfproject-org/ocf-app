# Ordinary release capabilities

Release candidates keep the existing exact source, version plan, frozen
changelog and checksum validation. They do not authorize signing or
publication on their own.

The earlier workflow wiring proposal is preserved as `packaging/ordinary-release-workflow.patch` for history. The current normal main workflow uses the activated source-local policy. The historical branch `fix/release-ordinary-capability-rehearsal-20261224` exercised
both Preview ABI paths and Play without tagging, publishing, signing or submitting.
Main activation and each release remain subject to normal review and verified results.
The source-local `packaging/ordinary-release-capabilities.json` policy marks
which normal build lanes require these capabilities. Historical source without both
that policy and its activated workflow wiring retains its original packaging
only for manual replay; main release builds fail rather than silently downgrade.
The earlier source-helper-only releases that contained the policy but not its
activation therefore retain their frozen historical packaging.

## Android

For a new ordinary build, the same committed source must supply its data
and renderer. `packaging/stage-regular-locale-payload.sh` reproduces the
33 reviewed localized resources for Spanish, Brazilian Portuguese, French and Simplified Chinese and verifies five
unchanged English assets from pinned public source revisions. The receipt
is bound to the target channel, exact app source, version name and version
code. The build helper validates that identity again before adding assets
to a fresh disposable source archive. The registration CLI requires all four release identity arguments and returns the verified receipt digest. The explicit `--test-use-receipt-identity` compatibility mode is only for disposable hosted fixtures and cannot be combined with any explicit identity argument. Never use that mode for release inputs. The receipt and the measured renderer
source notices accompany the unsigned signing input.

The normal release workflow stages ProjectM with
`--measured-regular` for both separate single-ABI GitHub Preview APKs
and the dual-ABI Play AAB. Preview receives installer capability only through
`--github-direct-signing-input`; the Play AAB retains its existing package
and label and does not get that installer capability. The package inspectors
check the exact embedded locale bytes, native BuildConfig generation,
renderer library/notice inventory, native 16 KiB alignment, measured
and timeline engine exports, and Play manifest identity.

The original F-Droid unsigned APK lane is unchanged. Do not invent a
Play receipt for an independently signed F-Droid release.

The normal Play helper builds the **final unsigned signing input** using
the existing AGP `bundleRelease` path with the store-unsigned build setting;
it checks there is no bundle signature. The strict hosted no-sign-task
rehearsal instead stops at `:app:packageReleaseBundle`, inspects the
intermediary and rejects any signing/finalization/install/upload/publish
task. The intermediary is **not** a final distributable or a signing input.

Neither path is a Play upload or a signed GitHub Preview. Use the established
authorized signing process separately; do not weaken its source and
attestation trust checks. In particular, the existing hosted Play input
verifier is pinned to its approved workflow; a different workflow does not
become trusted merely because it retained a checksum. Verify the signer,
installed update, actual localized routes and visualizer on appropriate
devices before claiming those runtime checks.

## Linux and other desktop targets

Under the current release workflow, ordinary Linux GitHub DEBs opt in to the pinned renderer
and its experimental sources when building the marked package. An old exact
manual replay keeps the features in its source; an explicitly requested
renderer-free historical diagnostic remains renderer-free. Native exports
are checked in the packaged DEB. The normal desktop publication and checksum
gates remain unchanged.

Current ordinary Linux and Windows Preview packages attach the verified four-locale projection plus unchanged English data. Public Alpha.294 desktop and signed GitHub Android Preview packages passed package checksum/admission, with actual installed Android upgrade and isolated Linux packaged UI evidence. Google Play Closed Alpha.289 is published under its separate delivery channel; the Alpha.294 AAB's Maven Central rate limit did not affect the independently verified desktop and Preview APKs. Apple uses its own explicit native identity and receipt. The exact signed production Alpha.294 iPhone archive and internal-only TestFlight processing passed; internal eligibility/compliance, external and public App Store distribution, physical devices, Mac Store and notarization remain separate. Use [desktop packaging](DESKTOP_LOCALE_PAYLOAD.md) and [Apple packaging](APPLE_LOCALE_PAYLOAD.md), not a fictitious Android receipt.

## Apple release-history receipts

The version allocator accepts only exact, uniquely uploaded personal-signing IPA receipt pairs on an eligible published first-parent release: historical `ocf-preview_<version>_iphoneos_arm64_personal-signing.ipa` with `SHA256SUMS-ios.txt` or `SHA256SUMS-iphone.txt`, and the newer `ocf-v<version>-iphone-arm64-personal-signing.ipa` with its exact `.sha256` sidecar. These observed public asset names are release-history metadata, not an assertion of Apple signing, installation, or locale acceptance. Simulator, mismatched sidecar, duplicate or undigested assets do not qualify. Other independently verified installer channels retain their existing receipt checks.
