# Apple native listing screenshots — capture and review lane

**Review captures, not App Store admission.** This lane builds the immutable ordinary public product source with production bundle identity and genuine verified production locale resources on disposable GitHub-hosted Apple runners. It adds the integration driver only in a scratch archive. The source is not a Labs binary, Android screenshot, mockup, signed installer, eligible processed build or public Apple listing. No App Store Connect key, personal data, private audio, developer signing or Store API is used. No screenshot produced by this lane has automatic upload permission. The separate signed product parity, App Store eligibility and visual/factual review gates remain required.

## Cohesive capture plan

Use the same existing dark OCF theme, genuine app typography, actual native status bar (Simulator clock 9:41, full battery and Wi-Fi), no overlays, no device frames or stock imagery. The debug-only ribbon is suppressed in the isolated build, because it is absent in ordinary release. Actual app window sizing is used for Mac, not resizing image pixels. Capture these eight screens in order for en-US, es-ES, pt-BR, fr-FR and zh-Hans with the genuine production locale receipt (provisional translated text remains labeled where app already does so):

1. Play home: approachable entry into guided audio practice.
2. Official Browse: actual bundled catalog, not a fabricated list or claim of offline ownership.
3. Quick Play: real configurable audio setup, not simulated playback.
4. Library: one built-in synthetic stereo reference saved through the existing UI; no personal recording.
5. Timeline: real editable session-builder options.
6. Focus journey: actual starter journey setup.
7. Custom function: actual template authoring controls.
8. Settings/language: user choice and app-native locale support.

No clinical claims, guaranteed results, private sessions, audio waveforms invented for marketing, translated official recording claims, external commercial artwork downloads, or non-Apple-exclusive renderer promises. A screenshot does not prove that all native audio/provider/export paths work. The independent Apple native/signed runtime tests remain mandatory; excluded Labs or unsupported features must never appear in copy or captures.

## Native sizes and outputs

Apple [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) checked 2026-12-27 explicitly identifies Dynamic Island **medium** as a required iPhone display and 13-inch iPad where supported, and describes scaling from larger families. Capture both native iPhone sizes rather than relying on scaling of a different viewport, plus iPad and Mac:

| Slot | Accepted native PNG/JPEG pixel dimensions (portrait mobile) | Hosted capture |
|--|--|--|
| iPhone medium | 1179×2556 or 1206×2622 | Actual iPhone 17 Pro/17/16 Pro Simulator |
| iPhone large | 1260×2736, 1290×2796, 1320×2868 (accepted large fallback sizes also retained) | Actual iPhone 17 Pro Max or supported older large Simulator |
| iPad 13-inch | 2064×2752 or 2048×2732 | Actual iPad Pro 13-inch Simulator |
| Mac | 1280×800, 1440×900, 2560×1600, 2880×1800 | Actual hosted native app window, sized at capture; only app-owned window ID |

Each family uses one native size for all locales, eight shots per locale (Apple's maximum is 10); no screenshot is upscaled, cropped, composited or annotated. The output `original/*.png` contains unmodified native compositor screenshots, and `review-jpeg/*.jpg` their same-size opaque JPEG conversions (high quality Apple image decoder/exporter). The JSON receipt binds exact source SHA, control SHA, platform/slot, actual runtime/device, Xcode version, app/bundle/binary digest, production locale receipt digest, native and derived image digests, route identity and actual observed locale. The actual Dart route widget and locale are verified before a bounded native capture handshake. The host checks the native shape, leaves the original intact, verifies the derived dimensions and opacity, and refuses mismatched resolutions. A partial job cannot emit a complete 40-image receipt.

### Explicit saved-language quality gate

Locale matching alone is insufficient: a device fallback may still resolve to English after a saved-language read fails. The isolated integration driver must first observe the actual `ListeningPage` explicit language enum, actual persisted `LocalLanguageStore` enum and initial `Localizations.localeOf` for each of the five synthetic choices; it refuses initial read/save error status. Before every native compositor capture it rechecks actual persisted and selected enums, underlying and visible-route locale, warning/error flags, and that the route is current without a covering dialog. Settings capture additionally requires the actual language dropdown selection. The atomic schema-2 host marker contains this exact structured proof; the host independently validates the five enum/tag combinations, all error/modal booleans and Settings selection, before capturing or acknowledging pixels. The completed receipt records all 40 language proofs and five initial witnesses, and the offline placement planner rejects earlier schema-1 review-only receipts without this evidence. The already completed .329 review captures remain useful held visual evidence; none is retroactively promoted. Targeted ordinary iOS Preview startup diagnostic #546 reproduced five clean actual cold launches but did not reproduce the one first large English screenshot warning, so no product timeout or behavior was changed. Future exact native run plus signed eligible product parity and independent visual review remain mandatory.

The first draft control workflow targets exact published Alpha.302, `993ccf622285838e3ce22bc719adbe137003731e`, as independent native review evidence; **not a claim that Alpha.302 is the public Store candidate**. Future workflow dispatch from protected main requires an exact published source SHA and build, stages the existing public note/locale receipt, and captures without downloading or altering any user profile. Artifacts contain screenshots and receipt only (three-day retention); partial evidence is review-only too. CI screenshots are user-visible source/app review evidence only; they require independent actual signed/eligible matching product parity and visual review (correct screen/locale, readable content, no blank/error/permission overlay, exact branding, no misleading claims) before the separate listing uploader could accept them. If the hosted Mac has no usable screen compositor or the required Simulator is unavailable, fail that slot visibly; do not replace it with a Flutter widget image or a different device size. Use only the actual matching eligible app on an authorized isolated Mac in the subsequent admission process. No public Store mutation is included here.

## One-off held schema-2 native proof

The separate `apple-listing-schema2-proof.yml` is a protected-main-only,
manual, read-only diagnostic for the exact held #548 helper commit
`f7231714f05802a056202b0d13a3663d7ba29d4c` and exact published ordinary
Preview .329 source `754dafaf077607460b30ebfcf5ee31a6c7514d5b`.
It leaves the ordinary native review workflow and its default four-family
matrix unchanged. The diagnostic dispatch accepts only that source/build
and an explicit family (`all`, `mac`, `iphone-large`, `iphone-medium`,
or `ipad-13`); it checks the live held PR identity, exact protected workflow
ref and SHA, exact helper checkout, source/base ancestry, and the existing
public tag/release and production locale staging gate before native capture.
No signing, Store secrets, alternative identity, or Store API action is
introduced.

The unmodified candidate capture helper runs on the pinned disposable native
runner. The original capture receipt reports the actual protected-main
workflow control SHA; a separate `schema2-diagnostic-binding.json` binds
its exact SHA-256, driver receipt, all 40 actual route/language proofs,
image hashes, family, public product source and helper commit. Partial
evidence never gets a completed binding. The native receipts and images
remain review only; the diagnostic expressly does not grant Store upload
permission or stand in for independent signed-product parity and visual
review. A targeted family proves only that family, not parity across all
four.
