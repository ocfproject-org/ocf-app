# Store and hosted-build readiness

See the [Direct installers and update notices checklist](DIRECT_DISTRIBUTION.md)
for GitHub Releases alongside store distribution.

## Hosted checks, before any store enrollment

The manual [hosted checks workflow](../../.github/workflows/hosted-preview-checks.yml)
uses GitHub-hosted macOS and Windows images, a pinned Flutter commit, locked
Dart dependencies and no store secrets. It compiles an unsigned iPhone
device app, an iPhone Simulator app, a macOS debug bundle and the Windows
x64 preview bundle. No application artifact is uploaded by this first workflow.
A compile check is not an installation or playback test. In particular,
Apple's native audio bridge, microphone, lifecycle, managed storage and
distribution signing need separate work and real tests. Windows needs a
runtime and audio check after a successful build.

Run these checks from the Actions tab. The workflow uses standard
GitHub-hosted runners and does not sign, upload artifacts, or submit to a store.
Keep distribution credentials out of compile checks.

## F-Droid roadmap — separate distribution track

The existing unsigned F-Droid-oriented build is preparation, not a verified
listing. As approved for the current guided Preview and Google Play Alpha
release, do not make that future channel a blocker for the established
channels. Keep its build recipe and independent verification route; retain
all Preview and Play package, signing, update and protected release gates.

Future F-Droid milestones (after the current Android, desktop and Apple
priorities):

- [ ] Confirm current catalog submission requirements and public app identity.
- [ ] Qualify a reproducible F-Droid build including the intended guided
  visualization and locales, independently of the Play/Preview build.
- [ ] Resolve the signing/certificate and version-code compatibility path;
  verify installation/upgrade and offline backup round-trip on real devices.
- [ ] Prepare accurately localized listing metadata, source/license notices,
  screenshots, updater behavior and review submission for owner approval.
- [ ] Set up independent F-Droid CI and publish only verified catalog builds.

## Android release identity

Keep the private LAN preview ID and test signing key separate from the
public Android release. Plan one public application ID and production
signing key; do not reserve it or generate a key until that decision is
explicitly implemented. The same source revision can produce the Play
app bundle and the F-Droid APK. To permit switching channels without
uninstalling, align the public application ID, certificate and version-code
ordering. Use a developer-provided app signing key with Play App Signing
and a separate upload key. F-Droid must accept the reproducibly verified
upstream-signed APK for the shared-key path; an independently F-Droid-signed
APK is not an in-place update over Play with a different certificate.

Verify both channel packages, cross-channel upgrades with synthetic data,
ARM64 APK ELF and ZIP alignment, and playback/recording on a confirmed
16 KiB environment. Prove native preview data export/import before telling
any tester to remove the preview. Do not move, enroll or publish user data.

References: [GitHub-hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners),
[Apple submission requirements](https://developer.apple.com/support/upcoming-requirements/),
[Play signing](https://developer.android.com/studio/publish/app-signing),
and [F-Droid reproducibility](https://f-droid.org/docs/Reproducible_Builds/).
