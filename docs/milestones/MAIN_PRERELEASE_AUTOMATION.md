# OCF App main → GitHub prerelease

The app's protected release pipeline should treat every promoted main merge
as a candidate: pick the next version, build from that exact source, generate
the build changelog, and publish only validated installers. GitHub prereleases
are independent of Google Play, TestFlight, F-Droid and stable releases.

## Version and changelog

- Before first enablement, bring the tested app baseline onto main and reconcile
  the highest version previously handed to users, even if it was only a private
  build. Do not initialize from the historical default branch's pubspec or infer
  the floor from an empty GitHub Releases list.
- Serialize publication for the repository and re-read tags under that lock.
  Plan the next version with the checked-in train, reconciled floor and peeled
  tags. Retries of the same source verify and resume that release rather than
  consume another version. Recheck tag target and release asset hashes and never
  move an existing tag. The helper performs no reservation or mutation.
- Use the planned version as a build input on all target jobs. Do not write
  recursive version commits to main. Use reviewed changelog fragments grouped
  by user-facing changes, with the exact previous-tag-to-source comparison.
  Changelog generation must not include branch secrets, raw CI logs, or private
  issue text. Attach the same notes and version as the packaged app.
- Android versionCode is a separate coordinated ledger shared with compatible
  Play builds. Do not substitute the prerelease number or a CI run counter.

## Publication gates

- Pull-request and ordinary verification jobs require no signing credentials
  and cannot create tags or releases. Run publication only for a verified
  canonical main commit with the required checks and authorized credentials.
- Build and test per OS/architecture. Only list an asset after validating its
  exact package identity, minimum OS, signer, checksum, install/update path,
  and preservation of app data. Publish a human-readable checksum and the
  machine-readable compatibility inventory. Allow ready platforms to ship
  independently; do not put unsupported platforms or placeholder downloads
  into the release.
- A GitHub Release is a public installer channel, not an Actions artifact.
  Managed distribution remains separate: no automatic Play upload, TestFlight
  upload, App Store submission, or public macOS/iOS assets without their
  platform-specific signing and validation gates.

## First checkpoint

The checked-in dry-run planner is read-only and has synthetic tests. It does not
enable auto-publishing; the app's present hosted main predates recent previews.
The next steps are the main-baseline reconciliation, checked-in changelog
generator, candidate build jobs, and publication job with exact-asset checks.

## Linux rehearsal

The manual Linux rehearsal combines the exact checkout, peeled release tags,
a reconciled delivered alpha floor, and a reviewed previous source. It passes
the planned version to a Debian package without changing pubspec or Android
versionCode. It checks package identity, architecture, version, and checksum.
GitHub does not retain the installer; this workflow cannot reserve a version,
write a tag, publish a release, or upload to a store.

Do not use a successful rehearsal as release eligibility. Compare the exact
candidate with the previous delivered build, not merely the last public source.
For the current desktop preview, verify visible Play/Keep download controls in
short windows at 200% text, cold offline playback, cancellation and existing
data retention. Apple native storage/playback, signing, and Android signing
identity and versionCode are separate platform checks.
