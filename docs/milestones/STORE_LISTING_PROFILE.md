# Store listing package — version-bound review draft

**Not a store submission or a claim of public availability.** Prepared for the
existing Open Consciousness Functions product (OCF). Retain the existing
app name, identity, SKU/package IDs and account settings. Do not use Preview
or Labs product identities in store metadata.

## Baseline and claims

- Android Play candidate: [Alpha.284](https://github.com/ocfproject-org/ocf-app/releases/tag/v0.1.0-alpha.284),
  exact app source `a0eb0d732fa7e0ae66e9a04dbb2458a790dc70e7`,
  package `org.ocfproject.ocf`, version code 284. The matching unsigned AAB
  SHA-256 is `a7cd48b398bd8d60e4d52318d1ca6a6221f7354edbb14d6867b2366f1751a7d8`.
  Actual disposable test-signed, bundle-derived APKs verified the .282 → .284
  upgrade and French settings/home relaunch. Preview Android, Linux and Windows
  installers are public; this is **not** evidence of a Play Console submission.
- Apple draft baseline: [native parity #459](https://github.com/ocfproject-org/ocf-app/pull/459),
  exact source `75bf09b5776c48cea7a9852b8b16419d60a8297e` and candidate QA
  `9b1ffda3998e5d5fc9af737e0d42a61fadb9ac36`. Native iPhone/iPad
  configuration and macOS compilation/startup rehearsals exist; actual signed
  App Store release is not admitted. Actual production identifier is planned
  as `org.ocfproject.ocf`; preview identifier is distinct. No upload or
  publication is authorized here. Rebind copy, screenshots and disclosures to
  the exact future signed production source and version before entering them.
  Confirm the existing version's marketing-version field matches the reviewed
  candidate strategy; do not create a second app record or change its identifier.
- User-facing draft copy and measured limits for English, Spanish, Brazilian
  Portuguese and French: [alpha284-draft.json](../store-listings/alpha284-draft.json).
  Localized copy needs editorial review; do not claim officially translated
  recordings. The language choices described are bound to an admitted package
  carrying the exact four-language receipt. The current Apple public listing
  is not ready. Any initial internal TestFlight candidate has separate,
  explicitly reviewed admission and known limitations; not public-ready.

| Capability | Android Play .284 | Apple #459 source / unsigned native QA | Publication rule |
| --- | --- | --- | --- |
| Browse official recordings, cues/guides/transcripts, favorites | Source and Play-derived/Preview runtime support; favorite entry and four-language package verified | Shared source; native build and startup proved; full installed feature exercise outstanding | Capture actual production entry and verify offline cached audio |
| Quick Play, timer, optional noise and nature audio, Smart Play | Packaged new sweep/field sounds; signed Preview actual runtime; Play-derived package and shared gates | Shared engine and scoped per-operation Files lease; native route/actual playback verification pending | No claim of exact Apple playback parity until installed acceptance |
| Custom functions, Focus journeys, reusable timeline blocks, fades, local recordings | Source/regression and release packages passed; physical microphone route remains distinct | Shared source and scoped native picker/permission; no signed device acceptance | Rehearse actual navigation, selected files, record, export before promoting Apple copy |
| Offline audio / personal local Library and backups | Verified public source, signed Preview synthetic backup import and cold retention | Native bounded provider streaming/selection/digest guards; actual provider Save/readback needs acceptance | Do not claim unrestricted files or cloud sync; Apple per-operation picker only |
| EN, ES, PT-BR, FR | Exact four-language receipt; actual ES retained/FR selected and cold restart in Play-derived candidate, other locales package verified | Exact staged text & native startup, actual marked picker/language interaction separately tracked | All languages provisional text where indicated; original recording language unchanged |
| ProjectM / Eyes Open visuals | Present in Play candidate verified native artifact; opt-in consent and source controls | Not admitted; no renderer/measurement tile | Apple text/screenshots MUST exclude until verified native implementation and actual rendered runtime |
| Native practice reminders | Android only on supported devices | Not admitted | Do not show in Apple listing before actual permission, schedule, cancellation, action and delivery acceptance |
| Direct APK updater | Preview only, **not Play** | Store updates, no Preview updater | Never advertise in either store |
| Private Visual practice (Labs) / cinematic renderer | Experimental separate Labs, not ordinary Play | Not admitted | Never use Labs or illustrative videos as store screenshots |

The common description is candidate copy, not blanket verified Apple feature
parity. If a release omits any capability, remove or revise that sentence
before listing. Prefer keeping the screenshots and language labels aligned
with the actual installed version over promising a roadmap. In particular,
future ProjectM and reminder copy becomes eligible only after each platform's
real native renderer/scheduler, package admission and actual user route
passes, with a new reviewed screen for that platform. Do not place placeholder
screenshots or promises on a live page.

## Intended storefront fields and character validation

Keep title **Open Consciousness Functions** (28 characters, existing local
Play listing draft and installed production package label both match).
Do not rename a live record. Apple subtitle ≤30 characters, promotional
text ≤170, description ≤4,000, search keywords ≤100 **UTF-8 bytes**.
Play title ≤30, short description ≤80, full description ≤4,000. Prepared
localized Play release notes are under 500 characters and describe the
cumulative change from the last .282 delivery. Verify actual active test
track/version before using those notes. Apple initial version does not
provide a What's New field; derive it for subsequent version updates.

| Locale | Apple subtitle | Promotional | Keywords bytes | Apple full | Play short | Play full | Play notes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| en-US | 22 | 152 | 81 | 1235 | 69 | 1519 | 409 |
| es | 28 | 146 | 80 | 1357 | 71 | 1686 | 390 |
| pt-BR | 30 | 140 | 82 | 1289 | 66 | 1579 | 370 |
| fr | 28 | 150 | 76 | 1524 | 75 | 1859 | 398 |

Use the locale variants supported by the console (for example, French
France, Spanish Spain or Latin America as appropriate). Do not create
additional localized names that imply different apps. Review the existing
record before changing any category. Suggested category: Health & Fitness
(Apple's category guidance explicitly includes meditation; Google describes
well-being apps separately in its Health declaration). This is not a clinical
or therapeutic app or a substitute for medical care; do not claim treatment,
guaranteed results, health data integration or health outcomes. On Mac confirm
the selected App Store category matches the actual Xcode
`LSApplicationCategoryType` rather than adding metadata without review.

## Identity, support, privacy and permission gates

Public site, install page and privacy page returned HTTP 200 at review:
- Marketing: <https://ocfproject.org/>
- Support candidate: <https://ocfproject.org/get-involved/#feedback>; verified
  HTTP 200 public page provides feedback anchor and app issue tracker. Support email
  is published in [the bundled Android policy](../../assets/legal/android-privacy.md):
  `ocf-app@ocfproject.org`. Confirm the public support page has direct
  actionable contact information appropriate to Apple/Play (including
  any contact details required by jurisdiction); no personal address or
  phone is invented or published.
- Google Play privacy: <https://ocfproject.org/privacy/>. The actual
  public page is titled **Android app privacy policy** and includes
  connection/IP information and intentional file sharing. Preserve that
  nuance; never assert “no data collected” merely because recordings are local.
- **Apple privacy policy submission gate:** existing public policy explicitly
  addresses Android, not iPhone/iPad/macOS. It cannot silently serve as an
  Apple-specific declaration. Prepare platform-accurate policy wording
  against exact native files, provider selection, storage, microphone,
  opt-in diagnostics and network request behavior. Owner review and actual
  public HTTPS URL/contents verification are required before setting the
  Apple privacy URL. Do not alter Android policy or the owner's existing
  declarations without that review.
- Apple App Privacy, content rights, age rating, encryption/export
  compliance, pricing/territories, accessibility disclosures and review
  contact are separate from marketing copy. For Play, recheck health app
  declaration, Data safety and ads, permissions and rating against the
  actual candidate and official public-host request behavior. All relevant
  disclosures need owner confirmation and exact source/SDK review; do not
  fill in legal/account declarations from a marketing draft.
- Existing App Store Connect team key used for build uploading is a
  Developer-role credential. Apple's metadata and screenshot workflow
  requires Account Holder, Admin, App Manager or Marketing role. Do not
  broaden, reuse or expose the upload credential for listing writes. Verify
  existing draft record/access using an authorized owner or narrowly
  appropriate role, and use Play Console existing app only. No live
  metadata/screenshot update, review submission, pricing, signing or
  publication is performed by this PR.

## Visual direction — existing OCF Cosmic Path

Use the established midnight-blue, cyan and gold brand, unmodified
production emblem, and consistent actual app theme. Retain product identity.
No price badge, rankings, awards, third-party marks, “download now”,
testimonials or therapeutic language. Show real product screens; optional
short captions only when needed and not at the expense of the app UI. The
first three screenshots should emphasize the core experience, not settings
or a large branding splash.

Existing exact brand-kit source is
[`bdef77bdf5d91e4f5fcf0bd95070708d7c421da3`](https://github.com/ocfproject-org/open-consciousness-functions/tree/bdef77bdf5d91e4f5fcf0bd95070708d7c421da3/brand/imports/ocf-cosmic-path-brand-kit-v1).
Use [the existing brand asset script](../../packaging/build-play-brand-assets.sh):

```sh
bash packaging/build-play-brand-assets.sh /path/to/verified/ocf-cosmic-path-brand-kit-v1 NEW_EMPTY_OUTPUT_DIRECTORY
```

The script expects hydrated PNG bytes; Git LFS pointer files are not images.
Verify the pinned source SHA-256/size before using:
- `ocf-app-icon-512.png`: `6c536adb5db122934dbb800e6fccde2700102197b8274f7026f3d4c2f3c0d1b0`
- `ocf-primary-dark-1600x600.png`: `0d49f21cdb937c0a8ae0a5b4f6c7cad536591940c77e34e0369595b795c8166c`

Actual generated review output: icon 512×512 RGBA PNG
(129,781 bytes, SHA `474ab3edbbd15d02973dc34165fe57140e60176936c8195ceb8dd15d29f4dbf6`);
feature graphic 1024×500 RGB PNG (234,527 bytes,
SHA `7708b655908abe3bb90c7ba5a7858f1a8420ca4697d438228e3152e76a6b4f48`).
Artwork derives from the existing brand without invented UI or screenshots.
Feature graphic alt: "OCF Cosmic Path emblem and Open Consciousness Functions wordmark on a deep-blue background."
Reconfirm same asset is approved for the actual production package; the
existing README's branding evidence concerns preview assets.

## Next candidate — unified wordmarked OCF icon (not Alpha.284)

[Branding PR #464](https://github.com/ocfproject-org/ocf-app/pull/464), exact source
`8f95f8781da02471df84247fcff54e12c5566e0e`, preserves the Cosmic Path
geometry and adds an OCF wordmark to Android (including adaptive and themed),
iOS/iPadOS, macOS, Windows and Linux artwork. Treat this as an artwork candidate,
not a change to the Alpha.284 evidence or to an existing store record.

| Asset | SHA-256 |
| --- | --- |
| `assets/branding/ocf-app-icon-full-1024.png` (RGB; Apple catalog master shared on iOS/macOS) | `8f05188a1752422744d10a57712e7e6314b9d47142a8c6c784d90d653cb95c94` |
| Newly generated Play 512×512 icon | `9858b39b362d834619a9599ea6461009313328d61dcb5ff790d51db02e2fb959` |
| Existing unchanged Play feature graphic 1024×500 | `7708b655908abe3bb90c7ba5a7858f1a8420ca4697d438228e3152e76a6b4f48` |

Exact source generation and manifest checks passed; native compiled catalog and
full installer/AAB gates remain separate. Do not use this candidate artwork in a
store listing until the actual matching source is integrated, packaged, and
admitted. Replace the original review archive's placeholder Apple icon and old
Play artwork with the verified new assets at that point. The App Store derives
its icon from the built app; do not substitute manually resized screenshots or
a fake device mockup. Capture actual installed screens again on all supported
platforms after packaging; the earlier three .284 screenshots remain .284-only.

## Actual screenshot capture plan (not a completed store screenshot set)

### Size targets (checked against current platform documentation)

| Slot | Native capture target | Count |
| --- | --- | --- |
| Apple iPhone Dynamic Island medium | 1206×2622 or 1179×2556 portrait | 6–8; at least 1 required |
| Apple iPhone large optional | 1320×2868 or accepted native large format | 6–8 if distinct layout; platform may scale smaller sizes |
| Apple iPad 13-inch | 2752×2064 or 2732×2048 landscape | 6–8; at least 1 required for iPad |
| Mac App Store | 1440×900 or 2560×1600, native 16:10 | 6–8; required |
| Google Play phone | 1080×1920 portrait, no alpha | 7–8; 2–8 allowed, ≥4 high resolution recommended |
| Google Play tablets | Actual 7/10-inch supported 1080+ native 9:16 or 16:9 | 4 each where supported |

Apple accepts JPEG/PNG without alpha, up to ten screenshots per device
size. Play phone images JPEG/24-bit PNG, no alpha, ≤8 MB, dimensions
within 320–3840, standard phone/tablet long-to-short ratio ≤2.3.
The high-resolution 1080×1920/1920×1080 size supports recommended Play
placement. Use an actual native-resolution device or simulator; do not
upscale, stretch, crop away defects, fabricate system UI, or mislabel desktop
screenshots as mobile/tablet. Check console requirements again immediately
before upload because the platforms can change them.

### Storyboard and caption/alt text

Capture these in a clean disposable profile, with standard text scale and
consistent theme. Use synthetic or already-public project content only,
no account or personal files. Dismiss onboarding first unless it is the
intent of the shot. In a localized listing, capture the actual localized
interface; screenshots should not have a language label substituted by editing.

| Order | Real app screen | Alt text (≤140 characters) |
| --- | --- | --- |
| 1 | Browse official recordings, showing named entries | Browse guided audio recordings by function, with clear titles and recording details. |
| 2 | Quick Play setup and selected Focus bed/background, or Now Playing | Set up playback with a Focus sound bed, optional background sound and playback controls. |
| 3 | Editable timeline with 2–3 named blocks and transitions | Create a personal session with reusable timeline blocks, individual durations and transition settings. |
| 4 | Favorite recording or saved-session list with synthetic item | Revisit saved recordings and custom sessions from the Favorites screen. |
| 5 | Focus journey or custom OCF function editor with short synthetic text | Build an editable Focus journey or custom function from preparation and listening steps. |
| 6 | Language and practice script/guide with real translated label | Read guides and practice scripts in a selected app language; official audio keeps its original language. |
| 7 | Local recording or playback/export route with only synthetic file (when tested) | Keep personal recordings on the device and manage a saved session in the Library. |
| 8 (Play only, optional) | Actual Now Playing visualizer once consented and renderer verified | Optional Eyes Open visualization during playback, with controls for visual source and pausing motion. |

For Apple, replace shot 8 with a verified provider import or file-selection
route if useful, not an unavailable Android feature. For tablets and Mac,
show actual larger layout rather than a phone canvas. An app preview video
is optional; only record real installed UI, no unrelated cinematic video or
protected music. Keep the user-selected silent or synthetic fixture sound
unless separate rights permit public audio.

### Existing evidence and exact capture job

The private review package contains **three .284 Android Play-derived QA
images** (Spanish home after upgrade, French cold home and French language
settings). They are original 1080×1920, all opaque, verified against the
release QA file hash manifest. RGB conversions remove only the unused alpha
channel without changing RGB pixels. These are proof candidates, not a
cohesive final visual listing; they are restricted to their actual language
and platform. Main English and PT-BR screens, content/timeline/favorites/
player and tablet screens remain to capture. Earlier README screenshots,
Linux/Windows images, widget-rehearsal UI and Preview/Labs captures may
guide the storyboard but cannot replace actual store-flavor screenshots.
No Apple marketing screenshot has been admitted yet.

Run a separate credential-free capture job after current native/locale QA,
without competing for the disposable Android test emulator:
1. Read exact production build/receipt and artifact hash; use its admitted
   store-specific identity (Android Play-derived exact split with disposable
   QA signer for visual review, later confirm signed candidate; iOS/iPadOS
   actual marked Simulator product and macOS actual reviewed native app).
2. Android: boot an isolated profile at native 1080×1920, set locale via the
   real Settings path, exercise actual screens and use `adb exec-out screencap -p`
   to a new screenshot file. For 7/10-inch tablets use actual AVD sizes and
   responsive layout; do not resize phone images. Restore QA settings only.
3. Apple: select an actual supported Dynamic Island medium simulator and
   13-inch iPad simulator via `xcrun simctl list devices available`,
   build/run the exact reviewed production-equivalent source without credentials,
   capture native PNG using `xcrun simctl io <UDID> screenshot <new-file>`
   after real UI exercise. Validate app version, exact receipt and successful
   presentation. On macOS capture actual app window/screen at an admitted
   16:10 resolution via the reviewed native hosted QA capture route; no Linux
   or Windows substitution. Any preview identity label must not be hidden by
   editing; recapture production-equivalent candidate when available.
4. Dismiss onboarding, move to actual populated routes with only synthetic
   approved fixture data, ensure no private names/history/system credentials,
   clipped text, debugger banners or unsupported controls. For playback,
   use silent/synthetic fixture or project-provided authorized material.
5. Verify PNG dimensions, color type, absence of alpha (remove an entirely
   opaque alpha channel losslessly if needed), exact file size and SHA-256,
   actual app package/version, build source and receipt, native runtime
   path, locale, theme, viewport and screenshot route. Keep untouched original
   captures and separate derivatives; review side-by-side at phone scale.
6. Preserve selected screenshot manifest and exact artifact/copy SHA in a
   private release receipt. Do not upload real user data, private workspace
   paths, test keys, credentials or draft screenshots to public stores.

## Store-side update checklist

- [ ] Confirm exact actual signed/reviewed candidate platform and feature matrix.
- [ ] Select the matching existing product record; keep current app name,
  ID, SKU and account settings. Read back current draft metadata first.
- [ ] Verify platform-specific descriptions, release notes and localization
  counts; remove all unimplemented features. Review against actual package.
- [ ] Obtain authorized metadata access independently of signing/upload
  credentials; verify owner-reviewed existing legal/privacy/contact fields.
- [ ] Select only real, visually inspected, marketplace-compliant screenshots
  from the exact admitted build. Verify the icon/graphic and SHA manifest.
- [ ] Enter only reviewed draft metadata and assets, preserving the owner’s
  existing values until inspected. Read back draft localized product page
  preview on each platform and compare asset order/name/title.
- [ ] Keep public publishing, signed upload/distribution, review, rollout,
  legal agreements, availability and data disclosures separate. Google Play
  listing is shared across testing tracks, not only the new bundle; don't
  update it to a capability unavailable on existing testers' build. No store
  submission by implication.
- [ ] On every feature/release change: update app/platform/source/version,
  feature truth matrix, exact localized copy and real affected screenshots;
  recheck policy, current size/field limits, contacts/privacy URL, readback,
  previous release notes and actual package. Add ProjectM/native reminder
  imagery and descriptions only after native acceptance for that platform.

## Primary references

- [Apple screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)
- [Apple product page guidance](https://developer.apple.com/app-store/product-page/)
- [Apple app information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/)
- [Apple platform version fields](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)
- [Apple app information permissions](https://developer.apple.com/help/app-store-connect/create-an-app-record/view-and-edit-app-information/)
- [Apple screenshot roles/upload](https://developer.apple.com/help/app-store-connect/manage-app-information/upload-app-previews-and-screenshots/)
- [Apple privacy setup](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy)
- [Apple category guidance](https://developer.apple.com/app-store/categories/)
- [Google Play store listing fields](https://support.google.com/googleplay/android-developer/answer/9859152?hl=en)
- [Google Play preview assets](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en)
- [Google Play metadata policy](https://support.google.com/googleplay/android-developer/answer/9898842)
- [Google Play category guidance](https://support.google.com/googleplay/android-developer/answer/9859673)
- [Google Play health app declaration](https://support.google.com/googleplay/android-developer/answer/14738291)
