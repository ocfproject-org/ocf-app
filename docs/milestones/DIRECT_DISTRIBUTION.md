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
