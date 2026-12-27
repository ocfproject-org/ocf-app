# Initial iOS and macOS product readiness — observation, not submission

The existing production app is `org.ocfproject.ocf` (App Store Connect
6852250373); the two existing platform draft IDs and five reviewed locale
copies are fixed in [apple-initial-draft.json](apple-initial-draft.json).
Do not create a second app or silently edit other records. **A metadata
readback, capture, archive, upload, TestFlight processing, and public review
approval are distinct events.**

At the 2026-12-27 source checkpoint the exact listing plan returned zero
remaining writes after the five-locale draft apply. Both initial platform
version records were originally 1.0. Known actual production marketing
version 0.1.0 has iOS .294 (internal-only) and the distinct Mac .295
signed-package rehearsal; signing was not itself an upload. The automated
audit below re-reads current Apple facts; it never assumes these earlier
states remain current.

## Readiness matrix

| Gate | Evidence available now / action before submission |
|---|---|
| Shared name, subtitle, descriptions, keywords, promotional text and URLs | Reviewed five-locale copy saved for iOS/Mac, exact readback. Reconcile with the selected eligible product, not an Android/Labs feature list. Draft descriptions retain original recording language; translations are practice text, not official translated audio. The adopted Apple legal URLs are public; four localized legal pages were reviewed and Chinese has approved English fallback. No new legal translation is claimed. |
| Marketing version / exact build | Compare existing platform drafts with the exact signed candidate's CFBundleShortVersionString. Current 1.0 vs known 0.1.0 is a mismatch, not grounds for silent relabeling. Only a later reviewed draft version alignment to the chosen public build may mutate the record. A processed build must be VALID, unexpired, APP_STORE_ELIGIBLE on the same app/platform/marketing version and selected for that draft. INTERNAL_ONLY .294 cannot be promoted to a public build. Mac .295 proof is not evidence of an uploaded eligible build. |
| Primary category | Health & Fitness is the ordinary discoverability recommendation because Apple explicitly lists meditation and stress management there. OCF is independent audio practice, not health monitoring, medical diagnosis or treatment; avoid Medical and any claims of clinical efficacy. Lifestyle is an alternative only if it accurately reflects the primary product. Verify actual category and correct Mac category metadata in the candidate. Current Apple requirements include a regulated medical-device declaration in US/UK/EU/EEA for Health & Fitness or Medical (and certain frequent medical-content ratings); do not choose a category to evade compliance or answer legal classification without confirmed facts. |
| Age rating and reachable content | Apple's questionnaire covers capabilities and the content actually accessible. Ordinary source has offline/imported personal media, external intentional file sharing, no required account, and no source advertising/tracking feature. Meditation, wellness themes and claims in reachable guided content must be assessed; generated practice text and local imports are not automatically public social UGC. Audit the actual shipped catalog, all reachable recordings/scripts and all current questionnaire definitions before answering; do not infer a 4+ rating or declare unknown fields absent. |
| Privacy disclosure | In the source iOS and Mac `PrivacyInfo.xcprivacy` declare no tracking, no collected-data types and three sets of required-reason APIs. This is source evidence, not a completed Store privacy nutrition label. The approved policy acknowledges IP address/content delivery logging by public GitHub/website infrastructure; local microphone, practice information, optional diagnostics, user-initiated file sharing and Apple backup/feedback choices. An audit of the selected binary, SDKs and actual server/partner retention is necessary before deciding disclosure. Do not assume Data Not Collected from an empty manifest. The public API schema 4.6.1 has no documented App Privacy nutrition-label management endpoint; confirm actual App Privacy answers/published label in the authorized UI, or use a subsequently documented supported API. |
| Copyright and third-party content rights | `LICENSE` credits Open Consciousness Functions contributors (2026) and is Apache-2.0 source; `native/third_party/README.md` and `assets/ambience/FIELD_RECORDINGS.md` document third-party notices and CC0 sounds. Official audio is separately distributed under its own terms. These facts alone are not worldwide permission to all artwork/audio/recordings, third-party claims or a legal owner-name attestation. Verify actual candidate assets and reachable content, permission and intended copyright holder/entity. Apple requires rights to any third-party content the app contains, displays or accesses; do not mark the declaration false merely because OCF is open-source. |
| Pricing and territories | Free is the design/user direction; ordinary source has no required account, ads or payment/subscription flow. Confirm current App Store price schedule and actual availability/territory restrictions; the report counts current manual price rows classified free/paid/unknown, not a full audit of every automatically derived territory price. No pricing, tax or territory update performed. Regional content restrictions, DSA trader declarations, regulated medical-device status, tax category and agreements are account/legal requirements, not inferred from source or the app's category. The documented API has no direct reads for most these legal/owner fields in schema 4.6.1. |
| Export compliance | Existing iOS declaration submitted for Apple review; no approval inferred. Ordinary app's Dart HTTP/TLS dependency uses standard encryption outside Apple's own OS stack, and SHA-256 integrity is distinct; preserve the actual approved classification and any country-specific document requirements. Read both app declaration states and exact build-linked declarations; never switch exemption or exclude France solely to route around review. |
| Screenshots / assets | Native iPhone Dynamic Island required medium or other currently accepted equivalent per Apple, 13-inch iPad for support, and native Mac accepted dimensions. Credential-free actual Apple capture work is independent; must validate exact real product/locale, size, source and hash, current App Asset Library reference specs, committed image processing and ordered placement readback. Existing placement counts are observation only and cannot certify required group/spec/visual quality. Do not reuse Android or constructed UI. |
| Review contact and routing | Existing Apple draft review-detail fields may be read only for completeness; contact names, email, phone, notes, credentials never printed. No required account in ordinary app; if exact candidate truly has no login, review notes should state that and reproducible offline/online, playback and user-recording steps. Confirm owner-approved reachable contact, rights and any regulator documentation and exact build before selecting demo-required status. A future workflow may create/submit the exact App Review submission only after all candidate and legal gates; existing active review states must be reconciled first. Keep release type manual until real approval and approved public-release policy are verified; don't accidentally distribute a candidate simply by changing draft metadata. |

### Suggested App Review notes (draft, must match actual selected candidate)

OCF is an independent open-source audio application for relaxation, focus and
self-directed practice. It has no OCF user account. Internet access is used to
retrieve the public catalog, guides and selected audio; downloaded eligible
material can subsequently be played offline. In Play, choose a catalog
recording, download it, then play it while wearing stereo headphones where
appropriate. In Create, build a custom session or record your own spoken
material; the microphone permission is requested when recording and can be
declined. Personal audio remains in local storage unless explicitly exported
or shared. The five localizations include provisional translated guide text;
published audio retains its original recorded language. No claim is made for
medical diagnosis, prevention, treatment, translated recordings, or experimental
Labs features. Confirm the selected build actually includes each listed route,
and provide reviewers safe runnable test steps and contact details separately;
this text is not an App Review submission.

## Read-only provider audit

`apple-public-store-readiness.yml` exposes no mutations. Its PR job runs
credential-free synthetic tests. Only the exact protected main, single
`workflow_dispatch` with matching reviewed SHA can enter the existing
`apple-store-listings-autonomous` environment, and it reads only its already
approved App Manager key. The short-lived token, private temporary key and
responses never appear in reports. The audit uses only HTTPS GETs to exact
known app/initial platform relations and typed child IDs; no redirects,
pagination links, raw bodies, contact values, asset IDs, credentials, or
provider free text are reported. Any failed/incomplete response is visibly
unknown, not empty, and exact identity mismatch stops entirely. No POST,
PATCH, DELETE or App Review action exists. The current report is for the
initial fixed draft IDs/known marketing candidate identity; later versions
need reviewed new binding rather than guessing.

The 2026-11-18 official OpenAPI specification (4.6.1) was used for documented
fields and routes: [API and download](https://developer.apple.com/documentation/appstoreconnectapi/).
Privacy nutrition labels and private regulatory owner facts are outside this
API audit. A completed observation, even if all observed fields are present,
is **not** admission for signing, upload, submission or public distribution.
The parent release supervisor coordinates any subsequent exact mutation
independently once the source, policy and real Store facts are confirmed.

Official references: [category](https://developer.apple.com/app-store/categories/),
[age rating](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating),
[regulatory compliance](https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information),
[privacy details](https://developer.apple.com/app-store/app-privacy-details/),
[privacy management](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/),
[content rights](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/),
[tax category](https://developer.apple.com/help/app-store-connect/manage-app-information/set-a-tax-category/),
[screenshots](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/),
[asset-library migration](https://developer.apple.com/documentation/appstoreconnectapi/migrating-to-the-app-asset-library),
[complete review](https://developer.apple.com/help/app-review/before-submitting-for-review/complete-review/),
[submit app](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app/).

## 2026-12-27 actual provider observation and documented read refinement

Exact protected-main read-only run
[52059935152](https://github.com/ocfproject-org/ocf-app/actions/runs/52059935152)
returned 5 exact shared + 5 iOS + 5 Mac localizations, existing 1.0 draft
version strings on both platforms versus known signed 0.1.0 marketing
identity, no selected build, no eligible public build, no copyright or review
notes, incomplete review contact, release mode AFTER_APPROVAL, zero placement
counts for each locale and no actual review submission. iOS .294 was
INTERNAL_ONLY / VALID; Mac .295 was not present in the observed build
collection. These observations are time-bound, not permanent claims. The
observed direct API calls for availability, encryption declarations and
manual prices each returned HTTP 404. The categories were not verified and
the earlier raw age-attribute count was two; some non-question override fields
can account for that count.

The refined audit uses the following *documented* independent relationships:

- [App availability relationship ID](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-relationships-appavailabilityv2) followed by its exact returned [v2 resource ID](https://developer.apple.com/documentation/appstoreconnectapi/get-v2-appavailabilities-_id_) and territory availability collection. Only a successful independent explicit null proves no relationship; a failed direct call is still unknown.
- [App info primary category](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-appinfos-_id_-primarycategory) and its documented relationship ID (same for secondary). It distinguishes confirmed null linkage from present category and unavailable response.
- [Age declaration](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-appinfos-_id_-ageratingdeclaration): typed boolean/frequency answers for **26 documented content/capability question fields** are counted independently of the kids band and rating overrides, with explicit unanswered/invalid field names. Under-13 social media restriction is marked conditional; the UI may omit conditional fields. Neither counts nor source assumptions establish a rating. The API does not document GET of the age declaration resource by ID; its AppInfo include is used only against an exact observed relationship ID.
- [Encryption declarations filtered by the exact app](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-appencryptiondeclarations) after the direct relationship 404. Every result must independently link to the exact app, or the declaration's documented app relation must prove it. The build linkage is separately observed, so an app-level declaration is never mistaken for a linked build declaration.
- [Price schedule detail](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apppriceschedules-_id_) and [manual price identifiers](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apppriceschedules-_id_-relationships-manualprices), plus the analogous automatic-price relationship. Direct 404 may be followed by the corresponding documented relationship; only an independently complete returned ID collection or exact matching full included resources supports a count/value observation. Missing or truncated related rows are unknown; values are never inferred from counts. Exact returned manual price points may be read up to eight times, and automatic points are not expanded into unbounded requests.

Original errors stay in the unknown map even when a separate authorized
relationship supplies a more specific observation. No alternate read is
attempted after 403, authentication failures or incomplete direct collections.
No provider links, response IDs, or error message bodies are printed.

## Source-only next draft plan

[apple-initial-draft-followup-plan.json](apple-initial-draft-followup-plan.json)
contains source-grounded candidate values for the routine remaining draft
fields; the audit emits a pure proposal with mutations_authorized false.
The proposal preserves nonempty provider text; unknown and noneditable
records stay held. The proposed copyright wording is the exact year and
contributor label in the repository's LICENSE, not a determination of the
legal copyright owner; owner-confirmed rights/holder are necessary before
draft write. Review notes are suitable only after the specific public
candidate's real native routes and reviewer contact have been verified.
Marketing version alignment is held even for a Store-eligible number until
the independent exact signed product and build-selection receipt exists.
No release type, privacy label, age, regulatory, category, pricing, review
submission or distribution setting is changed by these proposals.
