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

## Native distribution runtime and exact production rehearsal (source preparation)

The ordinary reviewed Apple engine contract is derived from the exact product's
Dart/native build source, not a hardcoded old symbol subset. Current source
requires 59 ordinary audio FFI exports and excludes the non-admitted Labs visual
and Android shared-engine exports. The Apple-hosted iOS archive diagnostic
proved Xcode's default strip-all behavior can remove **every required runtime
export**, although an ordinary unsigned build appears healthy. Apple's
[build settings reference](https://developer.apple.com/documentation/Xcode/build-settings-reference)
describes non-global stripping as retaining external symbols. A target-local
Mac Runner Release non-global strip setting and genuine runtime checks are now
prepared; the Mac setting itself is **not yet confirmed by a Mac archive**.
The Mac Store signed archive and future exact uncredentialed archive require:

- Exactly ARM64 and x86_64 slices in the app, Dart and Flutter frameworks; actual
  MACOS build-platform metadata in both architectures.
- Independently extracted thin app executables, correct CPU type, actual bounded
  Mach-O export trie, genuine Apple dyld export listings and all exact ordinary
  exports in each architecture. Debug symbol table names alone, reexports,
  missing or non-local ordinary functions and unadmitted visual/Android exports
  cannot satisfy the gate.
- Exact source-derived native localized microphone permission dictionaries,
  exact privacy manifest, reviewed locale bytes and frozen changelog. Source
  sandbox entitlements must be narrow and reviewed; actual signed entitlements,
  production profile/certificate match, package fingerprint and signature
  remain separate credentialed guards.

The manual-only `apple-mac-app-store-native-rehearsal.yml` is a separate
credential-free real-product workflow. Once this source is reviewed and has a
published exact immutable release, it stages production identity and bundled
text, builds the pinned Xcode/Flutter universal archive with signing explicitly
disabled, inspects both architecture runtime exports, builds/expands an unsigned
`productbuild` installer, requires the exact payload and refuses the unsigned
installer at the production signature guard. No Store environment, secret,
signed package upload, notarization or App Store mutation is in this workflow.
Actual hosted terminal evidence must be obtained before considering Store
admission; the existing synthetic package fixture remains only a fixture. The
existing two hard holds and protected owner-reviewed credential environment are
unchanged. Before a real Mac upload, independently reconcile its **MAC_OS**
version/train, completed and pending builds, no competing uploader, and unique
number; the iOS-only ledger does not admit Mac uploads by implication. Obtain
actual Apple validation, processing status, tester availability and real install
evidence separately, without retrying an uncertain upload.

### Mac Store screenshots and public listing

Apple's current [screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
require Mac screenshots at one of 1280×800, 1440×900, 2560×1600 or 2880×1800
(16:10), with 1–10 screenshots. Prepare an exact production-native 1440×900
or 2560×1600 capture session after actual archive runtime proof, using synthetic
local recordings and a new disposable user/container only. Capture the actual
current app home/Play, library/favorites, timeline editor, Journey/custom
function, and language/settings/help as applicable. Keep platform claims
accurate: do not substitute Android ProjectM/Labs or unsigned-preview identity
screenshots, display personal files, or add invented controls. Record the exact
source, version, locale, dimensions, image hashes and functional witness with
each capture. Native locale text and permission behavior must be checked in
the actual build; screenshots are not permission or installation proof. Match
approved listing copy, privacy/support links and existing production app record.
Public listing metadata, App Review and public release remain separately
reviewed account operations, never part of this preparation.

## Exact Alpha.295 signed-only proof proposal (held and independent of delivery)

Actual credential-free [native run 52020040115 / job 160842623200](https://github.com/ocfproject-org/ocf-app/actions/runs/52020040115/job/160842623200)
used the exact published Alpha.295 product
9018df3f1065520885e96a1d0026b493d4daf676, release 498928665,
Xcode 26.5/17F42 on Intel. Archive and expanded unsigned installer both
contained all 59 actual dyld ordinary runtime exports for each ARM64 and
x86_64 architecture, no unadmitted Labs/Android exports, exact native
permission resources in five languages, exact privacy/locale/frozen notes and
verified payload bytes. Unsigned package was refused by the production
installer signature guard as intended. The independently verified native log
SHA256 is da9d8f2457c8785397cb8510665bcd663971c56d2f688b4da3b5261347697e4e;
public-stage log e73647ebaa0c405032a90e00c3ec936f37458ad3c9be86aeba773a6277f06e9a;
sanitized native evidence receipt
79c10861c5a2516b5f480f9d94c40cce77e94f6f7fae70732ca08ce065a5e7f4.
This is actual universal uncredentialed package evidence, not a signed Mac
production acceptance, physical installation, public review or notarization.

A separate exact, manual Mac signed-only proof route is proposed in
apple-mac-app-store-signed-proof.yml. This candidate change admits only the
pinned .295 proof in its source policy; the distinct repository flag
APPLE_MAC_STORE_SIGNED_PROOF_ENABLED remains unset and the genuine existing
owner environment approval is still required. It requires the
exact .295 frozen product and independently verified required same-tree CI,
actual exact native job/run receipt, unchanged signing/profile/runtime helpers,
protected canonical main workflow SHA and current shared apple-testflight
owner reviewer/branch/no-admin-bypass policy. The owner review remains genuine:
the separate iOS no-repeat internal policy does not grant autonomous Mac
credential access. The public Mac Store and direct Developer ID/notarization
holds remain unconditional. Other Apple delivery flags must stay off.

The proof's hosted credential job imports only the existing app/installer
distribution identities and Mac profile; no upload key is referenced.
Shared private signing/package functions were mechanically extracted from
the exact existing production script. The original public gate and complete
upload operation remain byte-identical and cannot select the proof scope.
The narrow proof verifies actual distribution signature and profile, exact
certificate/installer leaf, both architectures' runtime exports, identity,
native permission/privacy resources, exact signed source sandbox entitlements,
and exact expanded package tree. It records only a private-package SHA256
terminal witness and removes the actual signed app/package/keys. No signed
artifact is published or delivered, and no upload, notarization, App Store
Connect or tester mutation is possible from this route. This is a way to
establish the missing **real signature/package capability**, not a way to
declare the app installable before native functional acceptance, provider
compliance or public review.

At the actual December 26 provider read, there were zero completed MAC_OS
builds across all history and the 0.1.0 train; both exact pending-upload API
paths rejected the scope, so pending absence is **not** established. Current
iOS exclusive uploader ledger is not a Mac upload authorization. A later
Mac upload must use separately reviewed unique-build/provider reconciliation,
actual exact production identity, and its own audience and Store readiness
review. Existing standard productbuild path does not prove an INTERNAL_ONLY
marker; do not label a standard eligible Mac upload as internal-only.

The actual iOS 294 build has processed VALID / INTERNAL_ONLY; the owner has
confirmed France distribution and obtained ANSSI declaration evidence, but
Apple compliance/installer eligibility remain separate. France export
compliance documentation is not a prerequisite for this local signed-only Mac
package proof, since no upload, distribution or installation occurs. Any
later upload, beta tester eligibility or public release must satisfy Apple
compliance and approved listing/availability facts. Existing iOS/Mac records
are editable 1.0 drafts; align actual marketing version before selecting a
standard public build, not by guessing. Physical Mac import/recording,
playback/file-save, cold restore and current locale/About acceptance are still
separate real-device evidence before public delivery; do not reinterpret this
signed-only proof as those checks.

Official [Mac packaging](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution),
[Mac TestFlight](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/),
[beta export compliance](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-export-compliance-information-for-beta-builds)
and [app metadata roles](https://developer.apple.com/help/app-store-connect/create-an-app-record/view-and-edit-app-information).
