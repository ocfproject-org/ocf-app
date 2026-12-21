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

### Desktop GitHub update notices (foundation only)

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

**The marker is not set by any build in this draft.** Before exposing a desktop
check, bind that marker only in the respective exact signed-out GitHub
packaging workflows, then test both actual distributables and negative
source/default/store/unknown variants. For Linux, verify the post-install
dpkg record and exact launcher using an isolated test system. For Windows,
verify the Win32 runtime probe in an extracted, package-marked portable ZIP on
Windows 11 x64; native runtime execution is not covered by Pop!_OS tests.
Settings/preferences, periodic checks, UI/notifications, opening the verified
release link and installs remain separate. There is no desktop auto-install,
privilege change or new package format.
