# Apple TV distribution source rehearsal (no Store action)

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
