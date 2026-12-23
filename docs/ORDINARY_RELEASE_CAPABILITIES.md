# Ordinary release capabilities

Release candidates keep the existing exact source, version plan, frozen
changelog and checksum validation. They do not authorize signing or
publication on their own.

The proposed workflow wiring is saved as `packaging/ordinary-release-workflow.patch`;
it is intentionally not applied by the source-helper branch. Review that
patch and enable it through the normal approved workflow change process.
Until then, the existing workflow behavior and release notes remain unchanged.
The source-local `packaging/ordinary-release-capabilities.json` policy marks
which normal build lanes require these capabilities. Historical source without
that policy retains its original packaging only for manual replay; main
release builds fail rather than silently downgrade.

## Android

For a new ordinary build, the same committed source must supply its data
and renderer. `packaging/stage-regular-locale-payload.sh` reproduces the
17 reviewed Spanish and Brazilian Portuguese resources and verifies five
unchanged English assets from pinned public source revisions. The receipt
is bound to the target channel, exact app source, version name and version
code. The build helper validates that identity again before adding assets
to a fresh disposable source archive. The receipt and the measured renderer
source notices accompany the unsigned signing input.

The proposed normal release workflow stages ProjectM with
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

Under the proposed release workflow, ordinary Linux GitHub DEBs opt in to the pinned renderer
and its experimental sources when building the marked package. An old exact
manual replay keeps the features in its source; an explicitly requested
renderer-free historical diagnostic remains renderer-free. Native exports
are checked in the packaged DEB. The normal desktop publication and checksum
gates remain unchanged.

The locale attachment in this revision is Android-specific. Desktop locale
registration and package-specific native evidence must be integrated from
the separate reviewed desktop work before those capabilities can be enabled
on Linux, Windows or Apple. No desktop package is given a fictitious Android
receipt. Mac signing and notarization remain separate.
