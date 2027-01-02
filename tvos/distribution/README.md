# Apple TV distribution source rehearsal (no Store action)

## Ordinary parity distribution candidate (pending actual qualification)

Both the unsigned archive project and the existing protected `OCFTVSigned`
archive project now select the same ordinary native SwiftUI implementation as
`OCFTVProduct`: recording catalog/cache, all guided scene modules and mixer,
MEGA Sources, encrypted local bookmark storage, explicit local transfer,
standalone backup and full guided mix export. Release activates the existing
three feature conditions without DEBUG or simulator fixture flags. The bundle
ID, App Store identity, provision/signing guards, immutable build reservation,
provider reconciliation, existing version and historical signed receipts are
unchanged. `Recordings.json` carries reviewed metadata, not audio. The exact
source-derived `GuidedNative` folder is copied by the Xcode resource phase
before signing and verified in both the archive and unpacked exported IPA. No
new session or external recording is generated, bundled or downloaded by this
pipeline.

The ordinary signed workflow's existing credential-free source stage invokes
`packaging/apple/tvos-ordinary-distribution-inputs.sh device` on its exact
released product checkout. This uses the same pinned SDK, triplet and linker
recipe as Sources proof, with only device inputs constructed; it does not
claim native qualification. The same-run standing native job separately
runs `qualification`: all earlier product/recording gates, actual guided
14-scene remote smoke, device and simulator SDK linking, and the two actual
synthetic Sources/eviction remote tests. Schema 2 standing receipts bind the
same exact source, build and run plus guided and Sources witnesses. Existing
historical product receipts and signed source path stay schema 1. Signed
archive/IPA inspection rejects missing Sources/MEGA symbols, geometry, catalog,
unreviewed files, microphone/tracking permissions and private test/export paths.
The signed recipe never uses a separate private signing workflow for a new
ordinary store candidate.

The distribution manifest adds the source-grounded disk-space reason E174.1
and the explicit local-network transfer description already in the actual
qualified native development source. This is NOT a final App Privacy review.
The historical approved manifest stays in the historical product revision; its
approval is not silently stretched to new provider behavior. The already
required one-time `TV_OS.product_parity` floor must still be populated after
actual native, unsigned archive and privacy evidence are reviewed. For this
new manifest the floor's `receipt_sha256` binds the exact reviewed file
`packaging/apple/tvos-release-draft/ordinary-privacy-review.json`, with the
following fields (no placeholder file is committed):

- `schema`: 1, `status`: `REVIEWED_TV_ORDINARY_PRIVACY`;
- `qualified_source`: actual published product source on the floor;
- `privacy_manifest_sha256`, `info_plist_sha256`: exact candidate bytes;
- `unsigned_archive_receipt_sha256`, `native_sources_receipt_sha256`,
  `guided_receipt_sha256`: actual independently verified evidence hashes.

The existing protected standing gate rejects a missing or mismatched receipt,
manifest, permission description or actual same-run native qualification. The
actual Xcode archive/link, third-party SDK/privacy review, actual signed payload
and provider readback still must pass. This local candidate has not passed
those gates. No provider upload, review submission, final disclosure change or
physical Apple TV acceptance is inferred from portable source tests.

The remainder of this document records the earlier historical no-Store
archive's original design and evidence boundary. The same production identity
and layered branding continue to apply, but the preceding candidate section
supersedes the original bundled-playback-only source membership and scope.


This **separate** release-only target `OCFTVDistribution` prepares an unsigned
device archive of the native TV product using the existing OCF production
bundle identifier. It is not an installable signed build, provider receipt,
Store listing, or permission to add a tvOS platform. Current development
target `tvos/product/OCFTVProduct.xcodeproj`, bundle
`org.ocfproject.ocf.tvos.development`, its resources, simulator UI tests and
existing CI are unchanged. No workflow accepts a credential or signs, exports,
uploads, installs, or publishes the distribution archive.

## Reproduce the no-Store archive proof

Use the exact clean reviewed source on an isolated arm64 Mac with Xcode
26.5 (17F42), tvOS 26 SDK and CMake. The isolated PR workflow uses synthetic
`0.0.2` / build `2` to exercise version inputs. **Neither is a Store build
number reservation or final marketing version.**

```sh
bash packaging/apple/tvos-distribution-archive-proof.sh \
  "$(git rev-parse HEAD)" 0.0.2 2 /tmp/ocf-tv-unsigned-archive-proof
```

The target has only Release configuration and requires an explicit device
archive action, exact commit, production bundle identity, supplied version
and build, an isolated no-Store marker, and signing disabled. Ordinary
development build/launch/test actions do not select it. The archive proof
compiles the actual native engine + FLAC, shares the exact source catalog,
captions, synthetic lesson and existing local sound resources, compiles the
actual layered TV asset catalog, validates the app archive's version,
identity, platform, resource bytes and linked required-reason boundary, then
retains **evidence only**, not the archive itself. No generated product
artifacts or native code are substituted.

## Native branding

`Assets.xcassets` contains a genuine three-layer image stack for Home Screen
(400×240 and 800×480) and App Store (1280×768); independent opaque background,
transparent figure and transparent geometric OCF wordmark. There are also
regular and wide static Top Shelf images, each at 1x and 2x. All use the exact
pinned [admitted OCF vector](../../assets/branding/README.md), with the figure
scaled uniformly and the vector letters kept distinct. No third-party artwork,
fonts, network resources or screenshots enter the icon. Source dimensions and
hashes are checked before native asset compilation. To regenerate into a new
empty catalog for review:

```sh
python3 tvos/distribution/generate_brand_assets.py /tmp/OCFTVReview.xcassets
```

References: [Apple Brand Assets format](https://developer.apple.com/library/archive/documentation/Xcode/Reference/xcode_ref-Asset_Catalog_Format/BrandAssetsType.html),
[Image Stack format](https://developer.apple.com/library/archive/documentation/Xcode/Reference/xcode_ref-Asset_Catalog_Format/ImageStackType.html),
[configuring app icon](https://developer.apple.com/documentation/xcode/configuring-your-app-icon).
Physical Apple TV focus/parallax and Top Shelf inspection remain separate.

## Required reason manifest (not a final privacy disclosure)

The separate target contains `PrivacyInfo.xcprivacy` with only reasons
supported by the current source and actual product behavior:

- UserDefaults `CA92.1`: `OCFTVProduct.swift` and
  `TVVisualPracticeView.swift` use `@AppStorage("ocftv.…")` for this app's
  local settings/favorites only.
- SystemBootTime `35F9.1`: `TVVisualPracticeView.swift` reads
  `ProcessInfo.processInfo.systemUptime` to measure elapsed independent
  visual timer time, and shared native engine/miniaudio use monotonic time
  for playback timing. No data from these timers is sent off-device.
- FileTimestamp `C617.1`: current TV playback resolves only bundled app
  resources via `Bundle.main`; miniaudio's stdio VFS uses `fstat` for file
  length and libFLAC's file length callback uses `flac_fstat`. These sizes are
  used for bundled content decoding, not fingerprinting.

See Apple's [required reason categories and reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype).
The native archive links references to needed shared static playback objects
without forcing the unused recording/import/export objects to be retained.
A disk-space/keyboard import or unadmitted export fails the actual Mach-O
gate rather than making up a reason. If a future SDK introduces a new
required-reason API or behavior, review it before admitting that archive.
This source-only manifest deliberately does **not** declare unverified
final data-collection/tracking assertions or App Privacy labels. Full
signed-payload, transitive SDK, publisher facts, legal/privacy review and
actual provider disclosure are separate outstanding gates.

## Before a real signed distribution

1. Confirm exact live app record and explicit owner decision before adding
   the tvOS platform; do not create a second record as a workaround. Existing
   iOS/macOS identities, records, signing and workflows stay separate. Apple
   [same-record platforms](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-platforms/)
   use the same bundle identity but independently versioned native targets.
   Once two or more platform versions have been approved, their universal
   purchase relationship cannot be removed. Read back the editable tvOS/version
   record and reserve the independent version/build through a reviewed ledger.
2. Admit a **separate** actual signing configuration and restricted workflow
   after exact unsigned archive proof; pin the real source and Xcode/SDK,
   matching tvOS profile, certificate/team, requested/actual entitlements,
   absence of unintended extensions/Labs, archive version, resource hashes
   and final signed/re-exported app identity. No automatic provisioning or
   upload retries for accepted or ambiguous submissions.
3. Verify final installed physical Apple TV remote/hold/seek controls, actual
   playback and stereo behavior using synthetic bundled resources, native
   home icon/Top Shelf and TV focus, layout, accessibility, reduced motion,
   local favorites/settings and independent visual/audio transport. Capture
   clean native screenshots in the five supported text locales at 1080p or
   4K; overlays were previously tested in English, translated captures must
   be checked. Do not use simulator receipt as physical acceptance.
4. Confirm effective Apple TV-specific privacy policy **text** and truthful
   TV data practices from the signed payload, not the separate iOS/Mac
   policy URL. The app currently includes bundled captioned lesson and
   written guides, optional visual practice, not the full official
   recorded catalog, network downloads, synced arbitrary recordings, Labs,
   or custom recordings. Listing disclosures, actual privacy manifest,
   policy and feature claims must match the exact final version.
5. Only after profile/signature, native device and metadata/regulatory
   gates, follow the separately authorized TestFlight or App Store
   workflow. [Apple TestFlight](https://testflight.apple.com/) currently
   requires tvOS 18+ on the tester device (different from the source SDK
   minimum). Email invitation uses the Apple TV Redeem flow; public link
   starts on iOS/iPadOS with the same account. Neither invitation nor
   availability is implied by this evidence.

Apple TV platform creation, signed archive, final privacy disclosures,
enrollment, uploads and physical TV measurements are not part of this
rehearsal.
