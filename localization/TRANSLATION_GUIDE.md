# Help translate the OCF app

You do not need to know Git, Flutter, or programming to help. If a word sounds
unnatural in your own language, a one-line correction is valuable. You can also
work through larger translation batches by hand or with an AI assistant.

## 1. Report a wording correction (no code required)

In an admitted Spanish, Brazilian Portuguese, French or Simplified Chinese build, select **Report a
translation problem** from the Function Guide index, a translated guide or
reading script, or **Settings → Listening help**. Review the prepared report,
then copy it or open your preferred feedback channel. Nothing is sent
automatically. You can also [open a translation issue on GitHub](https://github.com/ocfproject-org/ocf-app/issues/new?template=translation-correction.md).

Copy the following template. Fill what you know; the project can find the
message key if you do not know it.

```text
Language / regional variety (e.g. es, pt-BR, fr or zh-Hans):
App version and platform (optional):
Where I saw it (screen, button, guide, function, or public reference):
Current wording:
Suggested wording:
Why this is better (meaning, regional usage, grammar, or pronunciation):
Apply to other occurrences? Only where the same meaning is intended:
Other notes / uncertainty:
```

For example: *In the Spanish main navigation, the label refers to the library
of recordings, not to a bookstore. I suggest wording that conveys that context.*
If you have several word corrections, submit a list with the same context for
each. A screenshot is optional; crop out personal content, names, recordings,
notifications, and settings that are not needed to identify the issue. Do not
attach your diagnostic logs, private scripts, or personal media.

## 2. Choose the right source

| What you want to correct | Where to start |
| --- | --- |
| App menus, buttons, dialogs, errors, accessibility labels, and shared UI | `lib/l10n/app_en.arb` (reference), `app_es.arb`, `app_pt.arb`, `app_pt_BR.arb` and `app_fr.arb` in [lib/l10n](../lib/l10n/). Brazilian Portuguese is the target variety; do not imply approval of every Portuguese variant. App-owned copy outside ARB still exists in this directory; inspect its contextual helper and tests. Prefer the ARB workflow for new shared UI. |
| Offline release history and changelog | [assets/help](../assets/help/) contains `release-notes-es.json`, `release-notes-pt-BR.json` and `release-notes-fr.json`. Use the exact frozen English changelog shipped in the release, not an older checkout's `CHANGELOG.md`, when translating published entries. Preserve version headings, paragraph and bullet order, and the exact source fingerprint. |
| Android privacy policy and device-help prose | [assets/legal](../assets/legal/) contains `android-privacy.md` and the `-es`, `-pt-BR` and `-fr` policy files; keep the authorized English policy and its corresponding website policy aligned. The ARBs and their contextual help helpers own other app interface descriptions. A wording correction is not authorization to change privacy practices. |
| Android playback and reminder notification labels | [localization/android-playback-draft](android-playback-draft/), [localization/android-reminders-draft](android-reminders-draft/). Compare the corresponding English `ocf_playback.xml` and `ocf_reminders.xml` under [android/app/src/main/res/values](../android/app/src/main/res/values/). Preserve resource names, parameters, quantity rules, Android escapes, channel IDs, and notification behavior. The regional resource staging is a build step, not a manual copy into the Gradle source set. |
| Function titles, descriptions, guide instructions, command/cue wording, and complete Personal Function and shared Preparation scripts | The [Core locale resources](https://github.com/ocfproject-org/open-consciousness-functions/tree/main/locales), keyed by the existing function ID, command ID, and narration resource key. Follow the [Core locale preview instructions](https://github.com/ocfproject-org/open-consciousness-functions/blob/main/docs/LOCALE_PREVIEW_WORKFLOW.md). Native cue wording is authored there, never mechanically joined to an English prefix. French uses **Active** (/ak.tiv/); see the [French source and validation checkpoint](../docs/milestones/FRENCH_LOCALE_SOURCE.md). |
| Native display-only cue instructions, guide supplements and Browse-cue drafts | [assets/catalog/function-locales-draft](../assets/catalog/function-locales-draft/) and [localization/browse-cue-drafts](browse-cue-drafts/). Use the [worksheet and review workflow](CONTRIBUTING.md); keep all IDs, source lines, addresses and order. Where the copy derives from Core, fix the authoritative Core wording first. |
| Existing recording's transcript, recording-language metadata, or website text | The [Audio and website repository](https://github.com/ocfproject-org/open-consciousness-functions-audio). Original recorded speech or its actual language is not changed by translating an instruction, label, or provisional script. |
| Official affirmation wording or historical Human Plus reading translations | The [Audio repository's affirmation drafts](https://github.com/ocfproject-org/open-consciousness-functions-audio/tree/main/docs/localization/affirmations-drafts) and historical translation sources. The original affirmation inventory is `site/assets/js/affirmations-data.js`. Stored affirmation, cue, and historical IDs and the exact historical original wording remain intact. |

If unsure which repository owns a phrase, use the report template in this repo;
a maintainer can route the correction. Please do not edit all three copies of
shared material independently.

### Inputs, projections and generated files

* Edit the ARB source, not `lib/l10n/app_localizations*.dart`. Regenerate the
  Dart output with Flutter and include both source and generated changes in the
  reviewed pull request.
* The public native catalog, documentation index, and guide projection in
  [assets/catalog](../assets/catalog/README.md) come from pinned public source;
  do not hand-edit generated JSON, catalog IDs or recording metadata.
* The runtime Personal Function, translated Preparation, Morning cues and
  affirmation assets are staged from their respective pinned sources. See
  [ordinary package capabilities](../docs/ORDINARY_RELEASE_CAPABILITIES.md),
  [the locale pins](../packaging/regular-locale-pins.json) and
  [the staging script](../packaging/stage-regular-locale-payload.sh). For French, the [projection inputs and receipt](french-regular-payload/) and their [source checkpoint](../docs/milestones/FRENCH_LOCALE_SOURCE.md) show which upstream inputs are pinned and how they are reproduced. A new hash
  follows a reproducible source correction; changing a hash alone is not a fix.

## 3. Use an AI assistant to help draft a correction

Give the assistant only public source text and the context that distinguishes
its meaning. It can suggest a batch or draft a patch, but you can also simply
copy the proposed wording into the issue form. Never upload personal OCF data or
ask the assistant to rewrite official narration or the existing English source.

```text
Help me improve the Open Consciousness Functions (OCF) app translation.
Target language/region: [e.g. Spanish, neutral es; Brazilian Portuguese, pt-BR; French, fr]
Current app version or exact public source revision: [if known]
Screen / public reference / message key / function or command ID: [if known]
Current wording: [paste the translated text that needs correction]
Canonical English meaning: [paste the public source text if available]
My suggested word or phrase: [write it here]
Reason or context: [where it appears and what it should mean]

Propose natural target-language wording, retaining the exact meaning, mode,
negation, repetitions, and any placeholder, plural, markup, ID, or ordering
requirements. Do not change the canonical English text or behavior, the words
actually spoken in an existing recording, or stored user text. For a provisional
localized activation cue or script, follow the Core locale's declared native
cue convention and preserve its command/semantic ID. Do not invent a recording.
Consider other occurrences only if their context and meaning are identical;
list any different senses or uncertain cases instead of replacing them blindly.

Return (1) current wording, (2) suggested wording, (3) why/context, and
(4) public source path/key/ID if verified. If editing source, propose a small
translation-only change against the correct repository and list any checks
needed. Keep it provisional; do not imply native-speaker review or release
approval. If uncertain, say so.
```

## 4. Developer workflow

1. Fork the owning repository or create an isolated branch. Confirm the target
   locale in [locale-plan.json](locale-plan.json). Document the source commit
   and the language variety. New languages must document the native cue prefix
   and pronunciation in Core before translation of complete cue phrases.
2. For the app interface, find the matching message key in `app_en.arb` and edit
   its target translation. Preserve `@@locale`, keys, `@metadata`, ICU parameter
   names/types, placeholders such as `{count}`, plural/select branches and
   escapes. Translate the visible prose, not the identifiers. Leave English
   unchanged when the issue is a language-specific correction.
3. For guide and cue prose, use the specific worksheet exporters and validators
   in [CONTRIBUTING.md](CONTRIBUTING.md). A larger locale contribution must
   cover the complete approved English inventory, including guide descriptions,
   full sessions/preparation/shared cues, UI, notifications, help, affirmations
   and practice features. Keep status and pinned-source provenance honest.
4. From the app repository root, use the Flutter version pinned in the
   [README](../README.md#set-up-and-test). Run:

   ```sh
   flutter pub get --enforce-lockfile
   flutter gen-l10n
   flutter analyze --no-pub
   flutter test --no-pub test/generated_localizations_freshness_test.dart \
     test/app_localization_test.dart test/native_help_localization_test.dart \
     test/recording_localizations_test.dart test/regular_locale_admission_test.dart
   flutter test --no-pub --concurrency=2
   ```

   For native notification drafts, also run:

   ```sh
   python3 -m unittest discover -s packaging/test -p 'test_android_*_locales.py'
   ```

   For release history, add missing translated entries keyed by the exact
   version, not by an assumed future version. Obtain the actual frozen English
   bundled changelog for the released or explicitly planned build. Generate
   the source fingerprint with the existing
   [localized note validator](../packaging/check-localized-release-notes.py)
   and check each affected locale, for example:

   ```sh
   python3 packaging/check-localized-release-notes.py \
     --changelog path/to/exact-bundled-changelog.md \
     --locale es --pack assets/help/release-notes-es.json
   ```

   To check one exact release, use `--require-version 0.1.0-alpha.N` with its
   real assigned version. If the source text or release order changes,
   re-render and rebind the translation to the actual new source; never
   update the receipt to conceal a mismatch. A real source mismatch uses
   the labeled English fallback rather than a different version's notes.
   The [feature documentation and screenshot policy](../docs/FEATURE_COVERAGE.md)
   also applies to new language UI features and their actual screenshots.

   Read the [app test matrix](../docs/APP_TEST_MATRIX.md) for installed, physical
   platform and offline acceptance requirements. Test the actual changed screen,
   device/app language mismatch, English fallback, 200% text, narrow windows,
   and keyboard/accessibility labels when applicable. Do not claim a platform
   passed because a different platform did.
5. Staged payload and release checks are maintainer work: use the exact clean
   source, intended channel/version, native capabilities and the verified
   separately staged package; the [route test helper](../tool/verify-regular-locale-routes.sh)
   and package gates must pass. Do not copy draft assets into an ordinary
   package or enable a language by editing an allowlist or bypassing a gate. A
   validated draft alone does not create a selectable locale.
6. Open a translation-only pull request using the [translation PR template](../.github/PULL_REQUEST_TEMPLATE/translation.md).
   Include the original and suggested wording, exact source revision, affected
   paths/keys or IDs, coverage, any uncertain strings, validation results and UI
   screenshots if useful. No private data or credentials. Avoid unrelated
   formatting, code changes, or translation of an already-recorded transcript.

## Provisional is not reviewed

The English `en-US` source is canonical. The Spanish (`es`) and Brazilian
Portuguese (`pt-BR`) provisional text package is available in eligible admitted
ordinary app builds, documented since Alpha.277 and included in the
Alpha.283 Preview release. Google Play availability depends on its verified
testing rollout. French (`fr`) has a complete provisional source payload and
private marked package acceptance; it is available only in eligible builds
that carry and admit that exact payload. Check the actual release/build and
language picker; unmarked or invalid packages fall
back to their original English-only behavior. Official recordings remain in
their existing language, and localized scripts are for local personal practice
and self-recording. Translated transcripts are not evidence of translated audio.

Provisional translation may advance after the existing technical and release
checks without waiting for optional wording feedback. Only an independent
speaker's actual review against the exact source and locale revision can be
represented as native-speaker-reviewed. No AI output, validation pass or
release status substitutes for that review. An independent editorial review
and exact provenance are required for a reviewed promotion; release and native
admission gates remain separate.
