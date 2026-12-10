# Contribute translations

English (`en-US`) is the source. The first review queues are Spanish
(`es`, neutral wording) and Brazilian Portuguese (`pt-BR`). The
[locale plan](locale-plan.json) reserves other tags, including right-to-left
ones. A reservation or draft is not support and does not appear in the app
language picker or in store claims.

1. Open a translation-only PR. You can draft by hand or in bulk. For
   function indexes, start from the target draft in
   `assets/catalog/function-locales-draft/`; retain all function IDs and
   source provenance. If the English source changed, reconcile the diff
   and update provenance, not just the hash. For shared UI, use the English
   ARB template; keep message IDs, placeholders, plurals, and translator
   notes. Leave an explicit note about uncertain wording.
2. For guides that accompany an **existing recording**, translate the
   instructions *about* a cue, but keep the exact words that recording
   teaches. Do not rewrite its transcript or change its edition ID.
   For a **provisional localized script**, translate the entire spoken and
   display cue in the core locale YAML using the locale's documented
   prefix and the same command ID. Do not add new health or safety claims.
3. Keep pretranslated copy marked provisional. A translation-only PR can
   merge once required checks pass and English is unchanged. Do not add a
   native-speaker review hold on provisional copy. Record actual native
   review against the exact revision before marking copy reviewed.
4. Promote reviewed content in a separate PR: generate the reviewed
   pack envelope, place it in `assets/catalog/function-locales-reviewed/`,
   add its explicit asset to the app manifest and retain its provenance.
   Run analyzer and tests; verify the exact offline package and visible
   fallback. UI and content coverage are independent; enabling the
   locale or making store claims requires a separate demonstrated
   threshold, not merely adding a pack. Translated recordings are separate.

Run `flutter test test/function_guide_locales_test.dart test/bundled_function_guide_locales_test.dart`
with the project-pinned Flutter SDK to validate draft identity, exact-source
checks, fallback and cue preservation. Verify the live UI separately at
narrow widths and 200% text. Do not add draft assets to Flutter's bundle.

For cue prose, generate a draft worksheet with
`python3 localization/export_cue_worksheet.py es` (or `pt-BR`).
It lists only published commands, keyed by canonical command ID.
Fill the translation values, leave the source lines, cue and status
unchanged, and preserve the procedure order. A worksheet is a review
artifact, not something the app loads.
Run `python3 localization/check_cue_worksheet.py path/to/draft.json` before
opening a cue-prose PR. It reports coverage and rejects changed source,
ordering and spoken phrases. It does not judge translation accuracy.

Reviewed cue prose uses the same exact worksheet plus the independent
review attribution/date and `status: reviewed`. It goes in
`assets/catalog/cue-locales-reviewed/` only after approval. The loader
requires complete command coverage for that revision and rejects any
change to source text, step IDs/order or embedded activation phrases.
Guide titles/descriptions and cue prose remain independently validated.

### Chains and supplemental guide copy

Use guide-supplement-es.json or guide-supplement-pt-BR.json in the same
draft directory for chain titles/steps/variations, related guide reasons,
and duration/tip text. Prerequisite targets are immutable function IDs. Each address refers to the exact
guide revision; chain positions aren't published IDs. Fill only the
translation value. Do not rename or translate a mode or spoken cue
(for instance, Food Less and Plus Food Less). Leave actual transcript
text, recording edition notes, and commit-history subjects alone.

Use python3 -B localization/guide_supplement_worksheet.py with export
and a locale tag to generate a fresh worksheet. Use the check action
and a worksheet path to report coverage and reject changed identity,
English source, order, and spoken phrases. These drafts aren't shipped.

### First reviewer calibration sample

Run python3 -B localization/export_review_sample.py es (or pt-BR) to
print a private, revision-pinned side-by-side sample. It uses the existing
drafts and keeps the Weight management selection on Food Less even though
Food More is the standalone primary mode. The referenced audio is the
existing English edition, not a separate recording for this chain.
Use the sample to calibrate translation review, then apply corrections to
the actual worksheets. A sample comment, a passing validation, or a
core machine fixture is not approval, supported locale coverage, or
translated narration. Do not import locales/es from the core repository
as released copy.

A completed supplemental worksheet is still a draft. After independent
native-speaker review, record locale, status "reviewed", reviewed_by,
reviewed_on (YYYY-MM-DD), and worksheet_sha256 of the exact approved
file in a separate attestation. Run
python3 -B localization/compile_guide_supplement.py --worksheet FILE --review ATTESTATION
to print a source-bound pack. It rejects partial, stale, or regrouped
worksheets. It neither authenticates the reviewer nor installs anything;
keep the attestation alongside the separate promotion review. Do not
create an attestation automatically or treat the generated sample as
review. Runtime integration must independently validate the exact
English guide and the complete set of display-only addresses.

## Translated activation cues

Translated spoken cues are intentional and are distinct from translations
of instructions. Review each target-language phrase with the language's
guide and corresponding recording or explicitly labeled practice variant.
A display-language switch must not rewrite the phrase taught by an existing
English recording, nor change its learned identity. Keep a localized cue's
own language, exact text, and source version explicit. The English fixture
for Nutricia Weight management still uses the Food Less command, not Food
More. A translated phrase must keep the same intended mode. This draft PR
does not enable a new spoken cue or claim a translated recording exists.

Core per-locale function resources are the authoring source. Use the
[existing locale function templates](https://github.com/ocfproject-org/open-consciousness-functions/blob/971dcbba822ff1070de304b70ce35e037aa3efb4/locales/README.md),
stable function and command IDs, and explicit display and spoken cue
fields. Derive app and website presentation from those reviewed records;
do not maintain a separate canonical phrase table in Flutter. Translate
the entire phrase in its own language rather than joining English tokens
to a translated title. Treat an existing recording's versioned transcript
as evidence of what that recording says, not the authority for translated
guide text. In Nutricia, OCF-CMD-BOD-010-FOOD-LESS and the Food More
primary are different modes in every locale.

## Preview text and personal recording

Use the [developer and user workflow](https://github.com/ocfproject-org/open-consciousness-functions/blob/bc795436e9b23cd0d0c58a413cf367d4989860a1/docs/LOCALE_PREVIEW_WORKFLOW.md).
The [Nutricia core preview](https://github.com/ocfproject-org/open-consciousness-functions/pull/49)
translates both mode phrases and the opener, body and closer. Preview
wording may merge after technical checks with visibly provisional status
and an issue-report route; it must not masquerade as reviewed copy.

### Report wording in a preview

Use a core GitHub issue to suggest a correction to provisional text. Include
the locale, the pinned public source revision, the function ID and mode, and
the command ID or narration key if known. Quote only the public wording that
needs work. For example, Spanish Nutricia Weight management is
`OCF-CMD-BOD-010-FOOD-LESS`, not the primary command. A Spanish guide for
an existing English Nutricia recording can correctly display its **Plus Food
Less** cue even though the Spanish script draft teaches a different phrase.

A future opt-in feedback link should open an issue draft for the user to
review and submit. Prefill only those public identifiers, never personal
recordings, logs, local paths, or practice history. Keep reports about
official audio in the audio repository and app bugs in the app repository.

A localized personal-function template is not an official audio edition.
Before making it available, test that a user explicitly selects the
language and mode, sees the complete provisional script, records takes
locally, hears those takes with the session bed, and reopens and exports
the saved session. Show an explicit English fallback when a translation
is missing and do not fill missing speech from another language. Keep
the current recording language and learned cue intact. No automatic
localized-template picker is included in this PR.

### Guide-to-recorder preview

Author the entire session, including shared narration, in the canonical Core
locale YAML. Preserve all stable function and command IDs. Author whole
locale-native cues (`Activa` in Spanish and `Ative` in Brazilian Portuguese);
do not translate what the existing English recordings actually say.

Use a non-release build with the relevant pair of `--dart-define` switches:
`OCF_SPANISH_CATALOG_PREVIEW=true` and
`OCF_SPANISH_PERSONAL_RECORDING_PREVIEW=true`, or
`OCF_PT_BR_CATALOG_PREVIEW=true` and
`OCF_PT_BR_PERSONAL_RECORDING_PREVIEW=true`. Previewing translated interface
copy is separate: `OCF_PROVISIONAL_TEXT_PREVIEW=true` with
`OCF_UI_LOCALE_PREVIEW=es` or `pt-BR`.

Open the draft guide and use its self-recording button. Check the exact
function ID and script locale, the full cue, the large-text layout, and
that official English assets are unchanged. Run
`flutter test test/localized_guide_recording_handoff_test.dart test/spanish_personal_recorder_test.dart`
with those defines. The large-text recorder tests also need
`OCF_TEST_NATIVE_LAYOUT=1` and the local native engine on the loader path.
Test actual microphone capture, saved takes after relaunch, and playback
separately with disposable data. No official translated audio is included.

User guides: [Spanish](drafts/self-recording-and-feedback.es.md) and
[Brazilian Portuguese](drafts/self-recording-and-feedback.pt-BR.md).
