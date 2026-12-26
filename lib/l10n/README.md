# App interface localization

Start with the [translation contributor guide](../../localization/TRANSLATION_GUIDE.md)
for the no-code correction form, AI prompt and file map.

English is the default interface locale for unmarked or invalid packages.
The Spanish (`app_es.arb`), Brazilian Portuguese (`app_pt.arb`, with the
`app_pt_BR.arb` regional bundle), French (`app_fr.arb`), and Simplified Chinese (`app_zh_Hans.arb`) translations are available as provisional text in
verified, explicitly admitted regular locale packages; generated delegates
alone do not enable them. Settings → App language uses the verified package's
supported choices or the default English-only policy. French and Simplified Chinese require the extended exact locale payload and native identity; available language choices depend on the actual build, not source strings alone.

New user-facing interface text goes into `app_en.arb` with an explanatory
resource attribute where useful, plus translations when reviewed. Use
`ocfStrings(context)` for a lookup and ICU placeholders/plurals instead of
concatenating strings. Never localize stable IDs, preference keys, authored
cues, function data, transcripts, or audio metadata through an interface ARB.

## Generate

Use the pinned Flutter SDK and its dependency cache:

```sh
flutter pub get --offline
flutter gen-l10n
flutter analyze --no-pub
```

Commit generated Dart files with their ARBs. Use the standalone
`material_ui` localization delegates alongside `AppLocalizations.delegate`;
the generated Flutter 3.50 list still refers to deprecated Material and
Cupertino variants. Reference: [Flutter internationalization](https://docs.flutter.dev/ui/internationalization).

## Approve a locale

1. Inventory the shipped interface and close coverage gaps, including
   accessibility labels, error paths, dialogs, and OS-specific entry points.
2. Verify terminology, placeholder and plural behavior, phone widths and
   large text in the actual UI. Invite feedback from speakers for improvements;
   optional wording feedback is not a release hold. Verify that recordings and
   cues retain their actual language and wording.
3. Regenerate after corrections and test locale resolution, device changes,
   explicit preference persistence, and fallback. Update platform supported
   language declarations before claiming native platform language support.
4. Keep `OcfLanguage.approvedChoices` for the unmarked baseline. Ordinary
   provisional locale admission instead requires the explicit native
   package evidence and verified content receipts in `lib/regular_locale_admission.dart`.
   A new locale requires complete source, packaged and runtime acceptance;
   do not change the baseline allowlist to bypass admission.

Spanish, Brazilian Portuguese, French and Simplified Chinese have complete copy for the currently
declared app interface messages; this does not prove all screens are localized.
Some app-owned text is still outside the resource bundles, and guide, session
and affirmation content use separate source projections. See the [Spanish integration snapshot](../../docs/milestones/SPANISH_SOURCE_INTEGRATION.md)
and [French source checkpoint](../../docs/milestones/FRENCH_LOCALE_SOURCE.md) for exact language admission and source validation.

The packaged Android English baseline has no generated or manual
`android:localeConfig`; the shared APK verifier rejects one. If we later
expose Android's system app-language picker, limit any generated locale
configuration to reviewed locales with a matching allowlist and verify
the compiled base APK and Android Settings before release. Do not infer
approval from strings bundled by Android dependencies.

A generic approved locale may satisfy a regional OS preference, but a
regional or script-specific approval never acts as a generic fallback.
For example, approved `pt-BR` alone cannot satisfy `pt-PT` or unqualified
`pt`. For an admitted `zh-Hans` package, explicit Hans or scriptless CN/SG
device preferences resolve to Simplified Chinese; bare `zh`, `zh-Hant`,
`zh-TW`, `zh-HK` and `zh-MO` do not. An explicit script overrides region
inference; a later supported language on the OS preference list remains
eligible. Test both preferred-locale order and English fallback. Keep audio
edition identity, Learned status, and spoken cues independent of the
interface and guide language.

[Android app language preferences](https://developer.android.com/guide/topics/resources/app-languages)
and [Flutter default locale matching](https://api.flutter.dev/flutter/widgets/basicLocaleListResolution.html)
describe the native and framework behavior these gates constrain.

The canonical Brazilian Portuguese cue convention is **Ative** (a-TI-ve),
with a complete phrase for each mode or action. Cues and narration come from
Core’s per-locale sources, not from the app interface bundle. Completing
interface translations does not approve cue speech or enable recording drafts. French uses complete cue phrases with **Active** (/ak.tiv/), as documented in its exact source checkpoint. Simplified Chinese uses **启动** (qǐ dòng), attached to the complete native phrase. Numbered technical Focus labels and original English recording identity remain unchanged.

## Personal Function recording

Use the same Personal Function entry point for all app languages. Resolve the
script by the app locale and stable function ID; never add a language- or
function-specific recorder button to Create. If a requested script is not
available, identify that clearly instead of silently presenting translated
recording as available or rewriting the existing English cue or script.

### Affirmation preview inputs

The preview manifest in tool/practice_affirmation_preview_pin.json pins English
and each translated input separately, because English may remain identical when
a translation is corrected. Prepare canonical.js from the pinned Audio website
affirmation source, es.json and pt-BR.json from its locale drafts, and the two
older files as stale-es.json and stale-pt-BR.json from the negative-control
revision. Run the offline packaging gate:

    bash tool/verify_practice_affirmation_preview.sh INPUT_DIR EMPTY_OUTPUT_DIR

Run the locale fixture tests with OCF_AFFIRMATION_DRAFT_FIXTURES pointing at a
disposable directory containing the exact source JSON and the two packed assets.
This gate does not enable the production locale selector or bundle any draft.
