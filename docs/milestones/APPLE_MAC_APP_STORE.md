# Native macOS Mac App Store preparation (held)

This is a separate native macOS delivery channel, not the iOS Simulator, iOS TestFlight, unsigned Mac preview, nor Developer ID / notarized direct-download path. **No signed package has been built, no credentialed job dispatched and no upload/review/release performed.** The shared native production hold in `packaging/apple/production-readiness.py macos` and independent `packaging/apple/mac-app-store-readiness.py` Store hold fail before any credential-bearing job or source signing helper can run. Repository variables cannot lift them. A future direct-download release does not implicitly admit Store signing.

## Account-side setup and existing authorization boundary

Use the already verified production bundle ID `org.ocfproject.ocf` and existing team. Add the macOS platform to the **same** OCF App Store Connect app record for universal purchase/free distribution; do not create a second bundle ID or confuse the preview identity. Apple documents that platforms share Apple ID, SKU and bundle identifier, and that universal purchase cannot be undone after platform release. Owner performs the platform/App Store account actions and approves submissions. Direct notarized and Mac Store distribution deliberately share a production bundle ID, but signing designations and app-container/permission handling differ. Prove saved-data migration and user-consented replacement in both directions before claiming the channels interchangeably update one another; do not install both over a single user’s real data during QA. A Developer-role upload key is enough to upload a build, not to choose/store-submit it for review.

- [Apple: Add platforms](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-platforms)
- [Apple: Create an App Store provisioning profile](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/) — use **Mac App Store Connect**, select explicit production App ID and the existing Apple Distribution certificate. Do not use iOS profile or Developer ID profile. The locally verified owner profile must also pass the Mac profile guard (OSX platform, exact team, Mac application ID, current expiry, one distribution certificate, no device registry/debug).
- [Apple: Certificates overview](https://developer.apple.com/help/account/certificates/certificates-overview/) — Apple Distribution signs the app; issue the additional **Mac Installer Distribution** certificate for signing its Store package. Developer ID Application and Developer ID Installer are for non-Store delivery, not this route.
- [Apple: Packaging Mac software](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution) — productbuild wraps the signed app into an installer signed by the distinct Mac Installer Distribution identity; then Xcode altool or Transporter can send it to App Store Connect.
- [Apple: Upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/) — Developer role may upload, actual platform validation and processing remain pending until a reviewed build is accepted.
- [Apple: TN3125 provisioning profiles](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles) — macOS profile path and entitlement naming differ from iOS; App Store re-signing is not local developer-signature proof.

## Secure configuration

Reuse the canonical protected `apple-testflight` environment (only the protected `main` branch, no admin bypass, owner deployment review). Existing non-secret variables `APPLE_BUNDLE_ID`, `APPLE_TEAM_ID` and existing secrets `APPLE_DISTRIBUTION_P12_BASE64`, `APPLE_DISTRIBUTION_P12_PASSWORD`, `APPLE_UPLOAD_KEY_ID`, `APPLE_UPLOAD_ISSUER_ID`, `APPLE_UPLOAD_P8` are shared with the existing App Store Connect upload lane. The three additional environment secret **names only**:

- `APPLE_MAC_APP_STORE_PROVISIONING_PROFILE_BASE64`
- `APPLE_MAC_INSTALLER_DISTRIBUTION_P12_BASE64`
- `APPLE_MAC_INSTALLER_DISTRIBUTION_P12_PASSWORD`

No real secrets belong in Git or this preparation. Only the owner/explicitly approved secure setup may add them. Do not use the notarization environment or copy private keys. Keep `APPLE_MAC_APP_STORE_SIGNING_ENABLED` and `APPLE_MAC_APP_STORE_UPLOAD_ENABLED` unset/off alongside existing flags. The two new flags and explicit upload-to-App-Store-Connect input are per-lane controls, not a route around the production hold. App Store Connect may reject a reused build number; only choose the next unused number matching the exact published Preview alpha series.

## Actual gates

1. Credential-free source tests and a standard hosted macOS synthetic fixture exercise test exact platform/identity/profile/entitlement rejection, package signature fingerprint checks, and actual `productbuild`/expand identity on a tiny universal ad-hoc **fixture** with an unsigned installer. No production signing claim, no artifact upload.
2. Production hold: exact normal Mac functional and privacy evidence still needs review — native managed import/export, playback clock, recording permission/capture, locale and production Preview identity separation, cold restore/portable-file workflows, required-reason and user privacy review. Existing source-only or false-green harness is not evidence.
3. When separately reviewed and admitted, owner-approved exact protected main source + published Preview version and frozen notes produce only the public stage. Credential job uses pinned Xcode 26.5/build 17F42 and macOS SDK 26+, same Flutter revision, source archive only. Validate actual `xcodebuild` / altool compatibility on current runner and Apple's current submission rules before use.
4. A private ephemeral keychain contains exactly the two valid scoped identities. Verify exact signed archived app (profile byte equality, certificate DER equals profile leaf, production identity/build/SDK, both architectures and native exports, four-language asset tree, frozen notes, packaged privacy manifest, source-reviewed sandbox grants, no debug/broad filesystem rights). Verify separate trusted Mac Installer Distribution signature and exact leaf fingerprint with `pkgutil`; expand package and ensure one component payload containing only the verified `OCF.app`, install location /Applications, no scripts, exact regular file hashes/modes and symlinks; verify bundled signature again.
5. `--validate-app --type macos` must pass for the exact package before optional upload; both flags and explicit owner approval required. No upload until actual capability/credentials and approved source verified; no review submission, release, tester invitations or store publication in script. Apple processing, beta testing and installation are distinct subsequent evidence. A successful command is not a Store review.
6. Only public-safe no-secret digests/status in logs. No signed artifacts, downloaded certificates or raw Apple errors in Actions artifacts; cleanup owner-only private keychain/profile/package/source/logs. Do not silently retry an uncertain upload using the same build number. Direct Developer ID/notarization route stays separate.

## Held public-stage and package guard hardening (source-only)

The exact public text projector uses the same seven pinned dependencies as
ordinary release CI. The standard iOS, Mac Store and optional Developer ID
public-staging jobs now prepare isolated dependency environments before the
projector; no credential is involved. The explicit production and Store holds
remain unconditional. Package inspection requires exact semantic equality of
the bundled app-owned privacy manifest, not merely that the plist parses;
this does **not** replace transitive SDK/privacy/network and owner data-practice
review. Standard package routes reject a true or ambiguous signed TestFlight
Internal Only marker. Mac Store additionally requires a separately reviewed
category UTI in the exact source and checks it against the installed signed
package Info.plist; no category was selected here. Actual existing source lacks
that property, so the future owner category decision and source review are
still needed. Maintain current production identity and all package signature,
entitlement, content and installer guards.

Credential-free tests exercise two genuine self-signed synthetic DER certificates
solely for exact leaf-byte/fingerprint binding and mocked platform signature-log
parsers, with no Apple trust, private production material, signing workflow or
actual Store package claimed. No native Mac runner duplicated; actual Apple
validation and processing remain held.
