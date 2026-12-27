# Direct installers and update notices

GitHub Releases is a supported distribution channel alongside app stores. For
each approved version, attach validated installers for the platforms that are
ready; do not wait on a store rollout or on another platform. Use a prerelease
for test versions. GitHub Actions artifacts and CI ZIPs are not the download
channel. Keep current private QA builds separate from public releases.

## Publish and verify

- Build the installer from the exact tagged source. Keep Android APKs (direct
  install) separate from the Play AAB (store upload).
- For each asset record the app version/build, OS and architecture, minimum OS,
  exact byte count, SHA-256, package identity, signing status, and direct
  installation/update instructions. Publish a machine-readable inventory and
  human-readable checksums with the release. Do not include keys, private
  profiles, user data or tester device identifiers.
- Verify fresh install, in-place upgrade from the last compatible release,
  startup, and preservation of saved sessions, templates and voice recordings.
  Check the uploaded hashes and the exact download links. Record which platform
  and architecture were actually validated. Do not publish unverified assets to
  fill gaps. Keep prior verified downloads discoverable.
- Android: verify application ID, installed signing certificate, architecture,
  minimum SDK and increasing versionCode. A Play upload certificate is not
  proof of compatibility with the installed Play certificate. If no compatible
  production-signed APK can be supplied, keep the direct channel a clearly
  labeled separate build and verify backup/export and restore between channels.
  Do not advise uninstalling first. Play builds use Play's update mechanism.
- macOS: Developer ID signing, notarization and Gatekeeper verification before
  offering normal direct downloads. Use the existing Windows/Linux packages
  with platform-appropriate verification.
- iOS: an unsigned device IPA is an optional advanced self-signing download
  only after validation on hardware, and must be labeled accordingly. It is
  distinct from a Simulator build, provisioned ad hoc IPA or TestFlight. Check
  entitlements and native dependencies against the actual signing route.

## Android: verify updates in both directions

### OCF signing identities

- **Shared distribution identity:** On December 3, 2026, Play Console showed
  the OCF-owned app-signing certificate as **In use** for
  `org.ocfproject.ocf` after importing the encrypted key export. The certificate
  fingerprint starts `EB:A6` and ends `DF:7E`. This abbreviated fingerprint is
  a diagnostic hint, not a verification input. Pin and compare the complete
  SHA-256 in the approved local signing setup.
- **Play upload identity:** The AAB is signed with a separate upload key. Its
  certificate starts `BC:DC:7F:1E` and ends `6B:21:DC:66`. Do not sign a
  shared-channel APK with the upload key, or infer Play's installed signer from
  the AAB.
- **Existing private preview:** `org.ocfproject.ocf.preview` uses the separate
  preview key. Do not change that package's signer or roll its versionCode
  backward. It is not an in-place upgrade of a Play install.
- Build and verify unsigned inputs in hosted CI. Keep the app-signing key out
  of GitHub Actions and use the existing approved local signing path for an
  exact verified APK. Match the full certificate digest against a current APK
  delivered by the actual Play testing track, not Internal App Sharing. Record
  the APK's package ID, signer, ABI, versionCode and SHA-256 before publishing.
  No signing key rotation or Play upload is required merely to sign a GitHub APK.
- If a user switches between the separately signed preview and Play packages,
  export via **Settings → App backup and restore**, install the destination
  alongside the source, then import and check recordings, sessions and settings.
  Retain the original installation and backup until verified. Never uninstall
  first. This fallback does not establish a successful in-place update.


- Use one Android version-code ledger across Play and compatible GitHub APKs.
  Record the app ID, release source, channel or track, build code, and observed
  code for each shipped artifact. Check the signed APK with
  `apkanalyzer manifest version-code <apk>`; do not infer its code from a
  filename or Flutter build argument. Reject unexpected codes before upload.
- Start with a verified universal APK. Flutter can add ABI offsets to
  `--split-per-abi` outputs, so a newer Play build can still be older than a
  GitHub APK on-device. If needed, disable offsets only for the off-Play build,
  using Flutter's documented option, and assert each signed output's code.
  Do not change Play's Gradle configuration to accommodate direct downloads.
- Before advertising cross-channel updates, test three increasing observed
  version codes on an eligible QA device: install from a real Play testing
  track, update through Android's normal installer with the GitHub APK, then
  update through Play. Verify a synthetic recording, saved session, template
  and changed setting after each hop. Preserve the same app install throughout.
  Internal app sharing re-signs APKs and cannot establish Play compatibility.
  Use a separate QA account for the internal track rather than moving a
  Closed Alpha participant off that track.
- If the eligible Play version is behind the GitHub build, explain that
  returning to Play requires waiting for a newer eligible version. Do not
  offer a downgrade or require uninstalling to switch sources.

References: [Flutter split APK version codes](https://docs.flutter.dev/release/breaking-changes/flutter-gradle-plugin-variant-api#keep-a-single-version-code-across-split-apks),
[Play testing tracks](https://support.google.com/googleplay/android-developer/answer/9845334),
and [Internal app sharing certificates](https://support.google.com/googleplay/android-developer/answer/9844679).

## In-app notice

- Settings → About → Check for updates is available for direct builds; a
  dismissible notification can link to the exact compatible GitHub Release.
  Never silently download or install. A check uses only public release metadata,
  without authentication, telemetry, device identifiers or access to user data.
  An offline or rate-limited check must not interrupt startup or playback.
- Sort by parsed version, not string order or the repository's newest asset.
  Stable users see stable releases by default; preview users can opt into
  prereleases. GitHub's latest endpoint excludes prereleases, so the preview
  path must explicitly read the release list. A newer tag with no compatible
  signed installer for the current platform/channel is not an install offer.
- Show release notes, size and signing compatibility before pointing to the
  external download. Explain backup/export and migration if the app identity
  changes. Keep the installed app in place; do not advise uninstalling first.
- Play builds should link to Play for updates and must not fetch or install
  replacement APKs. Keep any separate GitHub release information outside the
  Play update flow. Using a Play app signing identity for an off-store build
  only makes sense if the authorized signing route is verified independently.
- Start with full signed installers. Flutter does not ship a cross-platform
  Electron-style delta updater. Third-party code push is a separate choice, not
  a substitute for full installers when OCF changes its native audio, plugins
  or storage integration.

References: [Android app updates](https://developer.android.com/google/play/app-updates),
[Google Play update policy](https://support.google.com/googleplay/android-developer/answer/16559646),
[Flutter FAQ](https://docs.flutter.dev/resources/faq), and
[GitHub release API](https://docs.github.com/en/rest/releases/releases).

### Unsigned desktop release inventory and trust

The desktop notice selector covers the marked Ubuntu/Pop!_OS 24.04 amd64
Debian package (`ocf-preview`) and Windows 11 x64 portable ZIP
(`ocf_preview.exe`) only. It checks the installed channel, architecture,
supported OS and update preference; source builds, store builds, unknown
channels and unsupported platforms are not eligible. The exact published
release's v1 frozen plan binds its tag, source, version-note digest and alpha
ordinal. The advertised package SHA-256 must agree with the verified bytes
of the matching `SHA256SUMS-<platform>.txt`; ambiguous, incomplete,
wrong-channel or older releases do not qualify. GitHub release metadata and
its checksum receipt share one first-party trust domain: the digest verifies
integrity against that publication, not an independent signature or
permission to execute code. Inventory notices link to the exact human-readable
release page. The separately implemented Debian handoff and
[Windows Setup update path](WINDOWS_SETUP_UPDATES.md) have additional local
package checks and explicit user/OS confirmation; a portable ZIP notice is
not a Setup offer. These selectors do not establish macOS notarization or
installed-device validation.

For an explicit manual `checkNow`, the typed checker reads the pinned public
OCF GitHub release list (up to four pages of five releases) and small platform
checksum receipts only. It uses one shared 18-second network budget, allows
at most one redirect per checksum to GitHub's release-asset CDN, and never
requests either installable asset. Inventory responses are bounded to 512 KiB;
checksum responses are bounded by the advertised receipt size (at most 512
bytes). An exact stored Linux tag can be checked separately to reverify a
previously downloaded package on restart; it never changes the local identity.

If a candidate's checksum returns a server error or unclassified HTTP 403, a
lower candidate is eligible only after its own checksum and exact release notes
verify. If no candidate verifies after such an outage, the check reports
unavailable rather than up to date. A release-list failure, a confirmed rate
limit (429 or a 403 carrying the relevant GitHub rate-limit/retry header), and
an offline/timeout error are not treated as a missing checksum.

The checker requires positive opt-in and the compile-time
`OCF_DESKTOP_GITHUB_PACKAGE` marker before any identity probe or HTTP. The
marker, version and build must agree; identity is local, never taken from a
release response. The Linux probe requires the exact installed launcher
`/usr/lib/ocf-preview/ocf_preview`, Ubuntu/Pop!_OS 24.04 x64, and the matching
installed amd64 `dpkg-query` package/version record. The portable Windows
probe requires the official executable basename, matching version/build,
Windows workstation build 22000 or later and native x64, not x64 emulation or
Windows Server. These are selector admission requirements, not evidence that
a candidate installer has been published or actually installed. Verify each
marked artifact and negative unmarked/source/store/unsupported cases on its
target; actual Windows runtime evidence must come from Windows.

Source: [metadata transport](../../lib/desktop_update_transport.dart),
[local identity probe](../../lib/installed_desktop_preview.dart), and
[transport and identity regressions](../../test/desktop_update_transport_test.dart).

### GitHub Debian preview handoff

Settings → About OCF shows the manual GitHub check only for the marked,
installed Ubuntu/Pop!_OS 24.04 amd64 preview package. Older or unmarked builds
must first download the compatible preview from GitHub manually. Other Linux
stores and distributions keep their normal update path. No preferences or
metadata checks are scheduled in the background by this action.

The check reads the first-party release inventory and receipt, showing only
the offered version's exact notes. After explicit download approval, the app
stages the exact downloaded package in a private temporary directory and
checks its size, SHA-256, Debian identity, target version, and architecture.
Opening Settings after an app restart within the same login recovers only
a completed, reverified package. It is not downloaded again. Reopening the
installer rechecks the exact GitHub release and checksum receipt, the local
file’s size, SHA-256, Debian metadata, and installed channel; older or already installed builds cannot be reopened. Signing out
still clears the session's temporary files.
The installed distribution is checked again before handoff. The normal
operating-system handler decides whether it can show the package and request
authorization; the app never runs an elevated command. A GitHub receipt is
not an independent package signature. Installation success is not inferred
from the handler's exit status. Use the visible verified path with your system
installer, or use the exact GitHub release link, if the handler fails.

The release candidate workflow alone supplies the marker through the
canonical build script. The marker is not a reason to bypass the local
installed-package and OS checks. The update path does not remove app data. One temporary download is allowed
per user runtime directory. Validation failures remove the owned staged file
and reservation; a verified file is kept even if the external process rejects
handoff so the manual path works. OCF never removes that file automatically
while another process may need it. After closing the installer, the user can
explicitly remove the staged copy. The runtime directory is managed by the
system and is normally removed after sign-out. Hosts without this runtime
directory use the exact GitHub release fallback.


- Settings → About → Check for updates is available for direct builds; a
  dismissible notification can link to the exact compatible GitHub Release.
  Never silently download or install. A check uses only public release metadata,
  without authentication, telemetry, device identifiers or access to user data.
  An offline or rate-limited check must not interrupt startup or playback.
- Sort by parsed version, not string order or the repository's newest asset.
  Stable users see stable releases by default; preview users can opt into
  prereleases. GitHub's latest endpoint excludes prereleases, so the preview
  path must explicitly read the release list. A newer tag with no compatible
  signed installer for the current platform/channel is not an install offer.
- Show release notes, size and signing compatibility before pointing to the
  external download. Explain backup/export and migration if the app identity
  changes. Keep the installed app in place; do not advise uninstalling first.
- Play builds should link to Play for updates and must not fetch or install
  replacement APKs. Keep any separate GitHub release information outside the
  Play update flow. Using a Play app signing identity for an off-store build
  only makes sense if the authorized signing route is verified independently.
- Start with full signed installers. Flutter does not ship a cross-platform
  Electron-style delta updater. Third-party code push is a separate choice, not
  a substitute for full installers when OCF changes its native audio, plugins
  or storage integration.

References: [Android app updates](https://developer.android.com/google/play/app-updates),
[Google Play update policy](https://support.google.com/googleplay/android-developer/answer/16559646),
[Flutter FAQ](https://docs.flutter.dev/resources/faq), and
[GitHub release API](https://docs.github.com/en/rest/releases/releases).

### Android direct Preview update inventory (foundation)

Only a build identified locally as the GitHub-distributed Android Preview is
eligible. Play continues to use Play; Labs is not part of this channel. The
inventory reads at most twenty public releases and requires the exact APK for
the device ABI plus `OCF-ANDROID-PREVIEW-UPDATE.json`, both with GitHub's
uploaded state, digest and byte count. Release URLs are restricted to the OCF
app repository and exact tag. An alpha tag remains opt-in even if GitHub lists
it as a regular release. Drafts, source archives, legacy releases without a
receipt and desktop-only releases cannot offer an Android update.

After building signed APKs, use
`python3 packaging/android-update-receipt.py --build-tools ANDROID_BUILD_TOOLS --tag TAG --build ANDROID_VERSION_CODE --cert-sha256 PINNED_PREVIEW_CERT APK [APK ...] > OCF-ANDROID-PREVIEW-UPDATE.json`.
Use the pinned Preview certificate from release configuration, never a value
derived from the candidate. Use the actual Android version code, not the
version suffix. A receipt describes the verified package, APK filename, ABI,
build code, minimum SDK, signer, SHA-256 and bytes. Publish the receipt
beside the exact matching APKs only once verified; do not add an APK that was
not part of the verified set.

This foundation does not fetch, notify, install, or alter defaults. Later
wiring must stream with response limits, avoid arbitrary origins/redirects,
honor separate persistent Automatically check for updates and Show update
notifications controls, and leave manual Check now available. With automatic
checks off there must be no automatic HTTP; with notifications off the result
remains visible in Settings. Before handing off an explicitly approved update,
verify the downloaded APK's bytes and SHA-256 and independently inspect the
actual Android package, version code, minimum SDK, architecture and signing
certificate. The hosted receipt is not a package signature and must never
authorize an automatic install.

The update dialog must show only the changelog entry for the exact target
version, even when several updates were skipped. Link to full history separately.

The update settings component is dependency-injected and is not present in
production until an actual checker is connected. Direct Preview can persist
both preferences independently; missing settings default to off. A manual
check still works with both preferences off. The current dialog can open the
exact GitHub release (no installer invocation) and renders only the matching
version section of the injected project changelog. It never displays
cumulative GitHub-generated notes when the exact entry is missing.

The Android manual lookup reads only public GitHub release metadata and
matching update receipts after Check now is pressed. It scans up to four
five-release pages, validates advertised receipt bytes/digests, and follows
at most one receipt redirect to GitHub's release-asset CDN. Locally read
package metadata stays on-device. Offline, GitHub rate limits and an empty
match are distinct. Only version-headed project release-note sections before
the release's source footer enter the dialog; there is no cumulative view.
Until receipts are added to future Android releases, no Android update can
be offered automatically or manually from legacy tags. The update flow never
installs or downloads APKs.

Eligible Android Preview installs can opt in to foreground automatic checks,
as well as a separate in-app update notice. Both are off by default. The app
checks at most once per 24 hours on opening or returning to the foreground,
with no timer, background service, notification permission, or system
notification. Manual Check now does not depend on either preference. Failed
automatic attempts are throttled too; a manual retry is still available.
An availability notice is displayed at most once per compatible build, and
dismissal does not remove the offer from Settings. Backgrounding or turning
off automatic checks cancels the in-progress automatic network lookup.

An internal, unexposed APK preparation step fixes the verified offer and URL,
streams at most the advertised bytes to private cache, verifies SHA-256, and
checks the archive independently through Android's package manager. Preview
identity, actual package version/name, minimum SDK, native ABI and the same
pinned Preview signer must match. The app removes rejected stages and expires
abandoned ones. It does not request unknown-app installation permission, expose
an installer button, return an external URI or start the Android installer.
A later handoff must use a Preview-only permission/provider, issue only a
read-only app-private URI grant, reverify before handing off, and require
Android's system confirmation. Play/Labs must not inherit these capabilities.

### Installer capability isolation (not enabled in shipped builds)

Only a release build with the exact signed Android Preview application ID may
opt into the system installer overlay, with `OCF_GITHUB_PREVIEW_INSTALLER=true`
(or `-Pocf-github-preview-installer=true`). This is separate from usual builds:
Play and F-Droid flags reject the opt-in, the Labs package ID is rejected,
and default Preview/dev builds do not receive the installer implementation,
permission, provider, or intent query. Before publishing any opt-in artifact,
check its actual manifest with `packaging/check-android-installer-manifest.py`
and check Play/F-Droid/Labs manifests negatively against the same script.

The internal opt-in handoff re-verifies the private archive on the running
Preview before granting only temporary read access on a single URI to the
system Android installer. It never chooses an arbitrary APK handler, uninstalls,
installs silently, requests a settings change, or claims installation succeeded.
When Android does not allow installations from Preview, it stops. Only the explicitly opted-in build can show Download verified update.
Android confirmation/cancel and in-place data retention still need installed-device
evidence before enabling the opt-in for any public release build. Google Play-distributed builds keep their Play update mechanism.

Disposable Android acceptance before enabling any public opt-in:
1. Check the actual signed opt-in APK manifest and actual Play, F-Droid,
   default Preview, and Labs artifacts with the manifest guard. On a fresh
   dedicated emulator, install a same-signer opt-in build whose versionCode
   is lower than the verified GitHub target. Seed a named local session and
   a Settings value to check data retention.
2. With install-source permission denied, Check now and tap Download verified
   update. Verify the denied-source message, zero APK transfer, no system
   activity, no Settings screen launch, and working Open GitHub release.
3. For this disposable test only, use Android Settings yourself to approve
   Preview as a source. Return and tap the action. Verify named version,
   progress, cancellation/cleanup, and no permission grant or unattended
   update. With Download pressed again, verify Android's own confirmation.
4. Cancel at Android's confirmation and confirm build/data are unchanged.
   Retry and confirm the OS prompt explicitly. Verify the target build code
   and signed package replaced the app without uninstall, the seeded session
   and Settings survived, and no update is offered at the installed build.
   The real package installer (not an injected state) must make the decision.

### Explicit single-ABI GitHub updater signing input

The hosted unsigned candidate, ordinary Preview, Labs, Google Play and F-Droid
recipes remain unchanged by default. Only the separately selected ARM64 or x64 Preview
recipe option `--github-direct-signing-input` adds the Android installer
capability. Build each ABI separately; the combined manual APK remains
available without updater capability. Only the installed authorized Preview
signer and package can use the updater. Do not use this option to replace an already published build number.

After the authorized signing step, use the combined verifier to check both
final APKs against their exact unsigned inputs and produce a single inventory:

```sh
bash packaging/verify-paired-github-preview-update.sh TAG \
  ARM64_UNSIGNED ARM64_SIGNED X64_UNSIGNED X64_SIGNED \
  > OCF-ANDROID-PREVIEW-UPDATE.json
```

The verifier checks each package, installer manifest, app payload, version,
pinned certificate and ABI independently. It then binds the exact tag, ABI,
filenames, SHA-256 and byte sizes in one inventory. Use the exact release APK
filenames. Keep the inventory only after verification succeeds. The ordinary
combined/manual APK is not a receipt entry. This command does not sign, upload
or publish anything. Expose the paired inventory only once both verified
APKs have matching public GitHub asset metadata for the exact tag. Never
amend or reuse a published build number.

### Local ordinary Preview preparation (no cloud key)

The local release operator can prepare both exact ordinary hosted Android
Preview signing inputs together, using the existing local PKCS12 test identity.
From the reviewed App repository on the prepared Linux host, fetch main and run:

```sh
python3 packaging/prepare-local-preview-pair.py \
  --tag v0.1.0-alpha.N --source FULL_SOURCE_SHA --run-id ORIGINAL_MAIN_RUN_ID \
  --output /private/existing-parent/new-pair-directory
```

The output parent must exist, be owned by the local operator and not be writable
by other users. The final directory must not exist. The command independently
checks exact original attempt-one plan/tag/freeze/ABI job success, retained
artifact IDs and ZIP digests, published freeze replay, exact package identity,
ABI/ELF and alignment checks, exact staged translations, source guides, legal
assets/screenshots, native locale receipt and compiled notification resources.
An unrelated matrix failure or later retry is not used as a substitute for an
original successful Preview job. No arbitrary local APK or caller-supplied
verification receipt is accepted. It refuses incomplete or duplicate pairs.

Append `--sign` from a clean reviewed main-line checkout to perform these checks
again and sign both inputs locally. If either signed release asset or the
updater inventory already exists remotely, stop rather than overwrite it.
The pre-existing `OCF_ANDROID_SIGNING_DIR` (default
`~/.local/opt/ocf-m1/android-signing`) supplies `test-identity.p12` alias
`ocf-preview` and the `secret` password file to the SDK signer. The password
is supplied as an opaque file reference once, never printed or transferred.
The local signer and immutable payload checks must pass for both ABIs before
an atomic, no-overwrite directory promotion. Only the established Preview
certificate and the generated paired updater inventory are accepted. No
remote signing or uploading is performed by this command. Do not publish
unsigned files or `.idsig` sidecars. The signed pair still needs the existing
exact disposable runtime, update/rollback and public release asset gate; static
preparation is not installation readiness or permission to publish. If the
local command is interrupted, the output never contains a partially admitted
pair; a hidden transient work directory can be inspected and removed afterward.
