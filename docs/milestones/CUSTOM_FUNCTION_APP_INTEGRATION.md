# Custom OCF function and prepared-session integration

This feature is included in Alpha.294 GitHub Preview and the shared features in Alpha.289 Google Play Closed Alpha. The [current installed Android screenshots](../../README.md#current-installed-android-preview-294) show the Create entry point and actual custom function authoring. The original official Personal Function route and catalog learning remain unchanged. Historical source and synthetic native route evidence below does not establish physical-device recording or Apple installation.

## User workflow

1. **Create → Create a custom OCF function → New custom function**. Give it a
   name, optional description, opener, body, closer and exact display/spoken
   cue words. Assign cues to the sections that use them; they are user text,
   not an automatically generated or official command. Review the full
   standard block order and save the function recipe.
2. Reopen the saved revision from the custom shelf. **Prepare custom function
   recordings** displays exact missing/accepted recordings, opens the
   existing recorder and rechecks accepted recording bytes. Reuse exact
   locale-matched shared takes. Select local Focus 10 and 11 beds, use the
   existing exact official Focus-bed picker or explicitly import a local
   sound, and choose the ending. A leave-asleep ending needs explicit closer confirmation.
3. The standard Personal Function preparation remains the default. To
   explicitly replace it for this assembled session, use **Customize
   preparation for this assembled session**. This opens the same guided
   preparation editor used by Focus journeys without the progression/hold
   controls. It defaults to full guided comfort, box, relaxation, tuning,
   Energy Ball and Focus 10 entry; adjust full/short/reminder options where
   available, select exact admitted shared narration, record/select local
   narration, or explicitly use silence/omit optional components. Focus 10
   entry remains guided for this template. No guessed excerpt of Smart Play
   or unverified REBAL timing, no automatic language fallback. Review and use
   the verified choice. This replaces the original preparation between opener
   and opening Focus 11, not a second induction. Reset to standard preparation
   from setup if desired.
4. **Review in timeline** builds an ordinary independent timeline. It
   preserves opener, function body repetitions, closer, ending and the
   ordinary editor's playback/export behavior. The optional replacement
   preparation is dry narration/silence, while standard blocks use the
   canonical placement and bed gain. Save the ordinary timeline if you want
   to keep this specific customized preparation; the editable shareable
   text recipe retains the exact standard starter. No official Personal
   Function ID, TemplateOrigin or learned status is applied.
5. Export a recipe from the shelf (or from the reviewed authoring page); it
   includes only the exact text, cues, locale, immutable revision, provenance
   and starter dependency. It does not include audio, paths or session
   learning. Import first shows exact wording, locale, revision and cues;
   Cancel leaves the shelf unchanged, and Save is explicit. Another revision
   remains separate rather than silently overwriting the first. A recipe
   whose exact locale/template is not present can still be reviewed and
   exported, but cannot open the recorder or silently use an English starter.

## Integration files

- `lib/custom_function_library.dart`: actual Create shelf, exact source
  admission, review/store/record/ordinary timeline routes.
- `lib/custom_function_files.dart`: bounded JSON and system picker/Save
  adapter; Android uses only its verified app-owned intake/export staging.
- `lib/custom_function_store.dart`: bounded immutable revision enumeration and
  save; verified text recipe remains independent from ordinary media packs.
- `lib/custom_function_preparation.dart` + `lib/focus_journey_setup.dart`:
  reusable preparation-only editor, independently timed shared source
  and local recording; native measured lengths and accepted hashes verified
  again in `CustomFunctionPractice.verifyPreparation` immediately before assembly.
- `lib/personal_plan.dart` + `lib/personal_assembly.dart`: explicit replacement
  only for a validated custom UUID, without official identity or premixed
  preparation. The original standard path is byte-compatible and retains all
  exact authored timing; replacement removes only standard preparation
  placements and inserts the independently verified ordered blocks once
  immediately before the canonical opening Focus 11 section.
- `lib/l10n/custom_function_copy.dart` and complete EN/ES/PT-BR/FR/ZH-Hans locale keys;
  existing English and translated keys unchanged.

The v1 text-only function recipe remains strict and bounded. This integration
does not extend native backup/restore categories for editable function recipes;
explicit JSON export is the portable path. An imported function retains its
script language, not the current UI language. Unfinished authoring fields that
haven't yet formed a valid text recipe currently remain in the authoring form
only; save a reviewed recipe before leaving it.

## Verification

The existing [Focus journey integration](FOCUS_JOURNEY_FOUNDATION.md) documents
the exact isolated paced-null native fixture environment. Run
`test/custom_function_routes_test.dart` alongside its route suite. It contains
actual Create → author → save → recorder cancel → exact synthetic accepted
takes → adjustable guided preparation → ordinary Timeline → native play/stop,
explicit portable import/export/cancel, and French exact shared recorder tests.
The French runtime test uses the separately staged receipt-pinned locale
projection; mismatched sources never silently resolve. The synthetic tests do
not activate a physical microphone or make a physical device output claim.
Actual Alpha.294 Android Preview packaging, in-place upgrade, and editor screenshots were verified. The remaining platform-specific chooser, physical microphone/headphone and Apple installation checks must not be inferred from the synthetic route tests.
