# First public Spanish locale canary: release gates, not authorization

Start with Spanish. Repeat the same gates independently for Brazilian Portuguese; Spanish success never authorizes or stands in for Brazilian Portuguese. Keep standard production defaults and the established reviewed-document path unchanged. A canary uses an explicitly verified set of languages in a clearly identified Preview build, not a system language change, a store rollout, a declaration of native proofreading, or a website deployment.

## Durable canonical work first

1. Reconcile one coherent exact Core change for the locale: 59 complete function resources and their stable function/command IDs, all 18 shared narration resources, and the named OCF-SHARED-SESSION-003 binding. Resolve its duplicate prompt keys to the named revision with separate locale-native Access open and close state symbols before exporting. Check the known held optional resources stay excluded. Merge source and any required manifest/revision registrations through normal protections after parity checks; do not copy provisional generated text back as a second authority. Replay latest Core English build and compare source, function/command indexes, resolver behavior, and canonical session plan bytes.
2. Pin the App and site exports to that accepted Core revision (not today's private source branch). Regenerate Personal draft receipts without retranslation; the verifier requires every one of the 59 plans, 2,556 event triples in order, and 235 prompt identities, without replacing timing or existing saved take identity. Regenerate App affirmation projections by stable ID from the accepted Audio text source and the exact English catalog source hash. Validate 783 stable IDs and field/order parity, including archived entries. Keep the hosted English source/corpus unchanged. Revalidate whenever the pinned source or text changes.
3. Keep guide and site status truthful. Current staged guides have matching canonical source hashes and complete 59/73/264 identity coverage per locale, but are marked translation-draft. They are not accepted by the production reviewed loaders, and no code may fabricate reviewed_by, reviewed_on, or a reviewed status. If using an approved provisional Preview path, keep the reviewed directories and readers intact, use separate exact draft receipts and a visible Draft badge, and fail closed on missing or invalid data. Promote through the reviewed channel only after a genuine project review attests to that exact artifact; an external native proofreading wait is not a prerequisite for a technically verified, visibly provisional canary. Corrections can be reported via the normal issue channel after canary release.
4. Reconcile remaining content not covered by these three text-pack sets: remaining Morning editor chrome and source-category labels, shared preparation explanatory prose, function/browse/notification/download status and platform strings. Preserve canonical spoken cues attached to real English official audio, label that audio as English, and use the established locale-native cues where the user's actual Personal recording and locale-native routine authoring expect them. Do not show a foreign option in the English UI. Do not silently fill missing localized copy with English; document and test intentional canonical-only content separately. Obtain exact current artifacts and decide genuine content gaps before a public release.
5. The app-website relationship is a separate publish gate: stage the new website, check both current public app and exact new Preview against it, compare all existing English pages/index/playback export and asset links, and prove distinct locale URL pages and explicit chooser behavior while the existing production site remains live. Keep existing website data formats and installer links working. Rehearse rollback. App staging does not publish or approve the site.

## Canary acceptance and rollout plan

- Standard production build: only current approved choices, zero provisional App asset paths, no changed English source, route text, layouts, guide/recording identity, settings migration or audio behavior. Compare with current Play/direct APK and Linux base wherever applicable. Test private flag absent, incomplete/mismatched asset bundle, unsupported device locale (including pt-PT), and explicit switch back to English.
- Exact signed canary build: the explicit Spanish and Brazilian Portuguese settings in one Preview, visible provisional status, saved explicit choice takes precedence over Follow device, and exact per-locale asset pins in a paired receipt for App source, Core, Audio, website compatibility and expected canonical digests. Use the established Preview authorization/version/signing path, preserve package upgrade and rollback safety, and share a named limited Preview artifact only after the required release gates. Do not reclassify it as standard Play/stable or send a store submission.
- Compare the canonical and projected IDs and access policies for all function/cue/detail/stack manifests and affirmations. Verify English metadata, canonical spoken cue spellings, official audio checksum/links, relationships, and as-authored text unchanged; use exact projected plan event order/durations and provider source hashes. Verify held resources never enter recorder/build/website exports.
- Run both full locale sweeps in apps. From Settings device → English → candidate locale → English, run phone/tablet and desktop layout checks; cold restart and off-network preference recovery; guide list, real detail and transcript/cue behavior; ordinary offline player/Quick Play; Personal Function preflight with Shared Voice Setup, recording audition/save/reopen/render/playback; Affirmations search/favorites/import; My Morning create, edit, reorder, save, restart, restore/export and record with locale-native cues where applicable. Verify routine, favorite, custom audio and learned IDs before/after and cross-version compatibility with synthetic backups. Include one device-specific notification/audio/storage smoke on the exact package within supported release lanes, not just a host widget test.
- Require a safe in-place upgrade from the currently public installer, preserve app data, and document English recovery/rollback without uninstalling. A language cannot enter the quality gate by quietly falling back to English for its required bundles or user-authored recordings. Other active releases and exact English versions stay available.
- Provisional linguistic feedback after launch should improve canonical source and regenerate exact receipts. A real runtime regression, stale/missing receipt, or unsafe/irreversible data handling blocks the relevant public canary, but does not block independent approved engineering.

## What this private source checkpoint proves

On exact App 660b07bdba11a86eaafdfb57fa81f1448438b443, the staged helper runs separate exact draft presentation for guides, cue prose and supplemental fields. It can read prose text but cannot change command literal, status, timing, link destinations, media location or recording identities. Production reviewed metadata paths and public source are unchanged when the source-only tooling patch is applied, and the existing parsers still reject/ignore draft inputs even when privately bundled. The normal App remains English-only without creating a disposable stage and explicitly selecting private mode. No public canary, translated website, physical device run, or whole-app test is implied by that proof.

The private Morning Cue choice path projects 62 current choices across 59 OCF subjects and preserves all 65 separate historical English rows. It verifies the exact English Morning asset and private source receipts, without modifying stable IDs or making the historical English choices a substitute for empty modern translation.

### Package-level acceptance for an Android candidate

The standard Android delivery checker rejects provisional locale payloads.
For a future Language Test Preview use packaging/check-android-locale-canary.py.
It checks the final APK, not the staging directory: Preview package ID, distinct
label, expected signer, monotonic version, one exact receipt and its allowed locale assets,
and unchanged pinned English catalogs. The embedded receipt must live at
assets/locale-canary/receipt.json in Flutter assets and use the static shape in
expected_receipt. The expected App and validated website source commits, public
version code and expected distribution certificate must come from independently
verified release evidence, not from the candidate APK itself. The existing native
delivery and changelog checks still apply. This tool does not implement runtime
activation, create a candidate, authorize release, or verify installation or
upgrade retention.

### Android native package identity bridge

The release-only locale-canary channel is absent from ordinary builds. To wire
a qualifying direct Preview, build with both Gradle properties:
ocf-preview-locale-canary (es, pt-BR, or es,pt-BR) and
ocf-preview-locale-receipt-sha256 (the packaged receipt's digest).
The current bridge returns the verified locale and receipt digest only for
the expected installed Preview package and public distribution certificate,
with an exact, bounded receipt asset match. Play, Labs, and debug builds
cannot activate it. Flutter startup does not yet consume this channel.
Keep the normal English startup and data migration untouched when connecting
this bridge to the canary route; a separate signed runtime and upgrade check
remains necessary.

### Flutter startup in the disposable Android stage

Use stage-private-locale-preview.py with --android-canary-receipt instead of
--private-provisional. The receipt must match the package gate's exact schema
and pins. For the paired marker the stage declares twelve total locale assets and its receipt;
the standard checkout still declares none. The English catalogs are unchanged.
The future protected build step must apply the verified Android bridge source
and setting from its exact App revision when assembling this pinned asset
stage; the text stage alone does not produce a package.

The staged Android release also needs OCF_ANDROID_LOCALE_CANARY=true as a
Dart define and the paired Gradle properties. The define is not sufficient:
Flutter requires the Android bridge success, matches the exact packaged marker
bytes again, and verifies the local provisional content before adding the corresponding
labeled Settings options. Missing or invalid evidence starts the ordinary
English UI. The Device setting defaults to existing English in these limited
Preview builds; users can explicitly select the indicated locale and return to
English without overwriting other preferences. Unstaged builds and the prior
private test mode remain separate and do not contact this bridge.

To test the staged Flutter half without constructing a signed APK, copy
tool/android_locale_canary_test.dart.in to test/android_locale_canary_test.dart
inside the stage and run that test with the pinned Flutter SDK. It replaces
only the platform channel with test responses and checks the real local asset
loaders without networking. Use the paired receipt to exercise both packs in one stage; it does not
replace signed APK verification or an in-place device upgrade/retention test.

### Guarded assembly rehearsal before signing

Run tool/rehearse-android-locale-canary.sh from a clean, exact reviewed App
checkout with the pinned Core and Audio commits locally available. Pass the
exact website compatibility revision, the es,pt-BR marker, next authorized
Preview version, and current verified public Preview code. No network fetch is
performed by the script. It stages an exact paired receipt, verifies twelve
provisional assets and five unchanged English catalogs, and overlays only
the Android identity bridge and the independently tested recorder-title fix.
The old checkout, normal Preview assets, current app, and credentials are
not modified.

Use --compile with the pinned Flutter, Gradle and cached Android SDK/JDK to
compile the x64 release code and inspect the compiled receipt, language
assets and native Gradle marker. This mode supplies an empty signing path
and rejects an Android task graph containing app packaging, signing or
installation tasks. There is no package output; the owned scratch is
removed on exit. A successful paired compile does not by itself prove website compatibility,
installation or readiness for a public rollout. A separately authorized and audited protected workflow must
produce any signed installable, retaining the established signer, with a
version above the latest public Preview. Before any handoff, independently
verify the exact final APK and perform a same-signer upgrade on a disposable
device profile seeded with recordings, preferences and saved sessions.

The x64 rehearsal targets a software emulator-compatible architecture,
not the requested physical ARM64 package. Do not reuse generated test
versions, receipts, or source archives as release artifacts.

For a private end-to-end unsigned ARM64 packaging rehearsal, use
--unsigned-arm64 instead of --compile with the exact paired marker. It
fetches only the pinned public Eyes Open renderer inputs, rejects any
signing and installation tasks, then checks APK identity, version, ABI,
alignment, notices, unsigned status and the exact paired receipt payload.
The unsigned APK is deleted at exit and is not a release candidate. A real
protected signing run still needs authorized target scope, an exact version
changelog, certificate verification and the installed upgrade/offline test.

### After the private paired Android rehearsal

Do not upload the private Alpha.239 Language Test APK to a GitHub Release or
a store. It was a separately authorized paired rehearsal. Its code (2239)
has now been delivered to a tester, so account for it even though GitHub
release history does not contain that APK. Before producing a public paired
candidate, verify the active tag, standard public ARM64 Preview APK/code,
and latest delivered rehearsal code; allocate a new code strictly greater
than both. Never publish a different ordinary APK under the private test's
exact filename or silently replace an attached asset. The existing automatic
main-push allocator is not evidence of a signed or locale-enabled package.

The direct, separate Preview lane is the target: explicit provisional
Spanish and Brazilian Portuguese choices from exact Core/Audio assets and
the same supported Android Preview identity/certificate. Leave the Play,
F-Droid, Labs, ordinary Preview, and desktop delivery jobs unchanged. Freeze
the first-parent App revision and exact candidate-version changelog before
assembly, with the previous English changelogs intact. Use the existing
independently verified local Preview signer only for that exact authorized
artifact. A separate approved release step must verify the signed final
package, packaged changelog, no unintended entitlements/distribution changes,
and exact Home/About labels before exposing a link. Do not dispatch the
ordinary release workflow expecting it to add these assets or sign Android.

Rehearse on disposable Android with actual public Preview and the latest
private test as independent starting points. The private rehearsal proves
synthetic WAV/theme retention through the public ARM64 in-place upgrade,
both locale choices surviving cold offline launch, and actual Spanish and
Brazilian Portuguese Personal Function scripts. It does not prove
microphone/audible output, full session assembly, phone/tablet visual QA,
or the source's remaining practice and export acceptance. Finish those
checks on the newly versioned exact candidate, not on the rehearsal.
Private Alpha.239 deliberately held Follow device to English. In the later verified paired rehearsal, Follow device instead accepts admitted Spanish regions and exact Brazilian Portuguese, preserving explicit saved overrides and falling back to English for unsupported locales. Switching languages changes personal scripts/cues, not the English official recordings. Recovery uses
Settings to return to English without uninstalling.

Use `tool/rehearse-android-locale-canary.sh APP_SHA CORE_CLONE AUDIO_CLONE
WEBSITE_SHA es,pt-BR VERSION PUBLIC_PREVIEW_CODE --release-input
FROZEN_CHANGELOG CHANGELOG_SHA256 NEW_ABSOLUTE_OUTPUT` for the isolated
unsigned handoff. The digest must come from the independently frozen
release-note record, not a value computed from an arbitrary input file.
The output directory must not exist. The command verifies the exact
changelog inside the APK and writes the unsigned package, paired receipt,
changelog, and checksums. It never calls the local signer, creates tags,
installs an APK, or contacts a publication service.
