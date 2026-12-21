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

### Explicit ARM64 GitHub updater signing input

The hosted unsigned candidate, ordinary Preview, Labs, Google Play and F-Droid
recipes remain unchanged by default. Only the separately selected ARM64 Preview
recipe option `--github-direct-signing-input` adds the Android installer
capability, and only the installed authorized Preview signer and package can
use it. Do not use this option to replace an already published build number.

After an authorized signing step, run
`bash packaging/verify-signed-github-preview-update.sh <tag> <verified-unsigned-apk> <signed-release-apk>`.
The verifier checks the exact package, installer manifest, app payload,
version, established signing certificate and ABI; it prints the release's
`OCF-ANDROID-PREVIEW-UPDATE.json` inventory. Keep stdout as that inventory only
after verification succeeds. This command does not sign or publish anything.

### Shared desktop GitHub notice foundation

Desktop notices use a separate unsigned trust model. The scoped targets are the
official x64 Ubuntu/Pop!_OS 24.04 `.deb` (`ocf-preview`) and Windows 11
x64 portable ZIP (`ocf_preview.exe`). A future caller must prove its channel
with a release packaging marker and positively identify a supported running OS
and architecture. A source build, store build, unsupported desktop, or
unrecognized/disabled channel must never check by default. Notarized macOS
or other package formats are not included.

The selector accepts only the fixed project's published GitHub archive metadata
and exact per-platform checksum asset. It checks the v1 frozen plan against the
tag, source and digest of the exact version's note prefix, uses the plan's
defined alpha/build ordinal, and ignores wrong-channel/missing assets. The
package digest advertised by GitHub must agree with the verified bytes of the
published `SHA256SUMS-<platform>.txt`. GitHub metadata and SHA256SUMS are
the **same first-party publication**, not independent signatures, code signing,
or authority to run a package. The resulting notice opens only the exact
human-readable GitHub release page, not its archive URL or an installer. No
network caller, packaging marker, reminder, UI, download, elevation, extraction,
or install is enabled by this foundation.

A separate internal `checkNow` reads only the public pinned GitHub releases
list (up to four pages of five releases) and small platform checksums within
one 18-second network budget, with at most one release-asset CDN hop per
checksum. It never requests either installable asset. If a candidate's
checksum returns a transient server error or unclassified 403, a lower
candidate may be offered only if its own checksum and exact release notes
verify. With no verified candidate after such an outage, the check reports
unavailable rather than up to date. A list failure or true rate limit is not
treated as a missing asset.
It checks the positive opt-in and reserved compile-time
`OCF_DESKTOP_GITHUB_PACKAGE` marker before identification and network use, and
never derives local identity from GitHub. The Linux marker is accepted only
for the official path, Ubuntu/Pop!_OS 24.04, x64, and an exact installed
`dpkg-query` package/version record. The portable Windows marker requires the
official executable name, matching build/alpha, Windows workstation build
22000 or newer, and native x64, not x64 emulation or Windows Server.

Only the explicit GitHub amd64 Debian release recipe can set the Linux
marker. The manual Settings action still rechecks the running path,
architecture, OS, and installed dpkg version. See the GitHub Debian preview
handoff above. A portable Windows ZIP cannot acquire the Setup updater
capability from this notice foundation; it remains a manual download.
For the separate per-user Windows Setup channel, see
[Windows Setup updates](WINDOWS_SETUP_UPDATES.md). Store-managed updates remain
under the store's control. No package is started without user action.
