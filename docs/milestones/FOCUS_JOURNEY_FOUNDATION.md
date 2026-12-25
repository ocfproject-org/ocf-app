# Focus journey and preparation starter foundation

**Draft implementation checkpoint, not a published feature.** This source
implements independent data models and an actual standalone setup/review
widget for the [custom function and Focus journey roadmap](CUSTOM_FUNCTION_TEMPLATES.md).
The Create entry point, persistent custom recipe library, hardware acceptance,
recorder guidance, and language admission remain separate integration work.

## Source and integration contract

- `lib/template_preparation.dart`: reusable immutable `PreparationPlan` with
  ordered comfort, box (`preparation`), relaxation, resonant tuning, energy ball
  and Focus 10 entry components. `PreparationPlan.full()` means all six guided
  and full, unresolved until exact local narration is selected. It does not
  silently play silence, skip, download, generate music/speech, or splice a
  published mixed recording. The options deliberately reuse the Smart Play UI
  identities where applicable, not its source privileges or global defaults.
  `withStep`, `toJson/fromJson`, and `compile` are independent of app state.
  The custom-function integration may provide `requiredGuided` to prevent
  disabling required template-specific parts.
- `PreparationPlan.compile(library, shared: ..., requiredGuided: ..., label: ...)`
  emits ordinary timed `SessionSegment`s with measured narration. A deliberately
  silent interval is a fixed source-free block. A selected local narration is
  distinct from a verified shared recording. `SharedPreparationBindings`
  requires independently pinned **ordered** expected `TakePrompt` identities
  (source revision, wording revision, locale, resource) and the local accepted
  take index's exact matching hashes; the input recipe cannot confer that
  authority. Resolve canonical source wording/timing and accepted takes via the
  existing personal recorder before calling it. This foundation does not
  generate, infer or assert the precise contents of a local recording.
- `lib/focus_journey.dart`: `FocusJourneyBedCatalog(loadTimelineFocusBeds())`
  (await the loader) derives choices from the actual pinned numbered catalog
  and its variants. Available at this source revision: **10, 11, 12, 15, 21**.
  Focus 18 is explicitly unresolved until an exact supported asset or
  deliberately selected user-owned bed exists. No numerical substitution.
  Current verified sweep metadata is separate and still uses the existing
  `selectableFocusLevels` and timeline's overlap/awake checks. The older
  Focus 11 experimental variant needs explicit acknowledgement and cannot
  sweep; user-owned beds never confer sweep metadata. A custom higher level is
  a user label, not a claim about the audio. Focus 20 is explicitly selected,
  source-free and non-sweep (the optional global ambience is still independent);
  no automatic Focus 20 insertion or Focus20 DSP.
- `FocusJourneyDraft.starter(title: ..., target: ..., catalog: ...)` suggests
  editable 10, 10→12, 10→12→15, 10→12→15→18, etc. These are starter
  examples, not asserted official protocols. A numbered asset may be
  preselected only for the exact same level; installation still must be
  verified locally. The default hold length is an editable five minutes.
  `FocusJourneyDraft.decode/encode` uses a strict, bounded separate JSON
  envelope `org.ocfproject.focus-journey` schema version 1. Its required fields
  contain the title, preparation recipe, holds/bed hashes, explicit timing,
  cap, fading, background, transition onset cue and ending choices. It
  neither includes media bytes, private paths/notes nor triggers playback.
- `draft.compile(catalog: ..., library: ..., shared: ...)` validates all
  inputs, then emits a `FocusJourneyCompilation` containing the existing
  `SessionTimeline`, exact durations, ordered in/out intervals, stop frame
  and resolved sweeps. No new renderer or invented signals. The compiler
  trusts the caller's verified managed-library metadata; production
  integration must obtain actual pinned file integrity using the existing
  `findInstalledOfficialFocusBed` (or equivalent confirmed managed local
  source access) before compiling and playing. Preserve the current
  timeline engine's validation and behavior; no official/catalog learning
  metadata is attached. `playbackRecipe({includedMedia})` returns an
  ordinary existing `PackRecipe` with frozen referenced metadata, no notes
  or paths, and explicitly selected included hashes (default none). Use
  current verified pack transfer/ZIP and review paths. The separate editable
  recipe retains choices; no hidden extension in the existing session
  format masquerades as an editable starter.
- `lib/focus_journey_setup.dart`: `FocusJourneySetupPage(initial: ..., catalog:
  ..., library: ..., shared: ..., copy: ..., validationCopy: ...,
  onSaveDraft: ..., onContinue: ...)` is the real standalone authoring
  surface. It edits actual preparation (guided local source or silence,
  full/short/reminder/omit and duration), suggested progression, holds,
  variants/local custom level, reorder/add/remove, gains, sweep, cap, fade,
  ambience, cue and ending. Save emits an immutable draft; Review invokes
  the actual compiler and displays ordered intervals. Continue emits only
  the successfully reviewed compilation; the page never mutates a working
  timeline, persists, downloads or starts playback. Imported preselected
  exact shared sequences are retained until explicitly replaced with a
  local narration; guided recording and shared sequence assembly/selection
  are an explicit next integration dependency, not fabricated fallback.
  For localization, `JourneyCopy = String Function(String key, String
  fallback)` receives every static displayed label and dynamic label
  prefixes (`part.<id>`, `option.<name>`, `background.<name>`,
  `cue.<name>`, `preset.<id>`); `validationCopy` receives the actual
  validation message for localization. The parent adapter should supply
  complete EN/ES/PT-BR/FR keys and localized error handling before exposing
  this route. No existing localization/language gate or Create navigation
  was changed.

## Verification boundary

Focused tests use synthetic metadata only, load the actual bundled catalog,
and exercise the exact timeline and pack codec (including a complete recipe
round-trip), plus actual Flutter setup interaction. They demonstrate:
readiness blocks, component/choice persistence, exact accepted prompt
identity validation, no mixed recording substitution, measured clip order and
timing, user-owned explicit unsupported levels, existing sweep/C1/cap
boundaries, explicit sleep policy and actual reviewed generation of native
timeline blocks. No media or public tracks were generated/downloaded.
No actual native playback, recording UI integration, real-device/persistence
or published app behavior is asserted at this stage.

Run with the pinned project Flutter:
```sh
flutter test --no-pub --concurrency 1 test/template_preparation_test.dart \
  test/focus_journey_test.dart test/focus_journey_setup_test.dart
```

## Localization adapter key inventory

Static keys and English fallbacks (dynamic placeholders are described below):

| Key | English fallback |
| --- | --- |
| `addCustomHold` | Add user-defined hold |
| `addHold` | Add hold |
| `background` | Background ambience |
| `bed` | Exact bed or variant |
| `bedGain` | Bed volume |
| `choose` | Choose |
| `continue` | Continue with reviewed timeline |
| `customLevel` | User-defined hold level (1–99) |
| `durationSeconds` | Duration in seconds |
| `ending` | Ending |
| `endingUnchanged` | No added waking signal |
| `experimentalAccept` | I choose this experimental profile. |
| `fade` | Bed transition seconds (blank uses Auto) |
| `focus` | Focus |
| `guided` | Guided narration |
| `guidedDuration` | Duration in seconds (blank follows narration) |
| `holdSeconds` | Hold duration in seconds |
| `invalidFields` | Correct the highlighted fields first. |
| `invalidTime` | Enter a valid duration in seconds. |
| `leaveAsleep` | Leave asleep |
| `level` | Focus level |
| `limit` | Overall limit in seconds (zero uses full journey) |
| `localBed` | User-owned bed |
| `localNarration` | Select or replace local narration |
| `missingNarration` | Selected narration is missing |
| `moveEarlier` | Move earlier |
| `moveLater` | Move later |
| `name` | Journey name |
| `nameRequired` | Enter a journey name. |
| `needsNarration` | Choose or record narration for this component. |
| `noCatalogBed` | No pinned bed for this level. Select a user-owned bed or change the level. |
| `none` | None |
| `notSaved` | not saved locally |
| `preparation` | Preparation |
| `preparationChoice` | Preparation choice |
| `preparationHelp` | Full guided preparation is the starting choice. Select actual narration or explicitly customize each component. |
| `preparationMode` | Preparation mode |
| `progression` | Unguided Focus progression |
| `removeHold` | Remove hold |
| `review` | Review journey |
| `reviewReady` | Reviewed timeline is ready. |
| `saveDraft` | Save editable draft |
| `secondsUnit` | s |
| `silent` | Silent interval |
| `sleep20` | Explicit Focus 20 sleep hold; no Focus bed or stereo sweep. |
| `sweep` | Explicit stereo sweep to next hold |
| `sweepEligibility` | Only verified compatible levels, with sufficient transition time. |
| `target` | Target Focus level |
| `title` | Build a Focus journey |
| `total` | Playable duration |
| `transitionCue` | Transition onset cue |
| `unavailableBed` | Selected bed is unavailable |
| `useProgression` | Use suggested progression |
| `wakeC1` | Wake with C1 |
| `wakingSeconds` | Waking signal duration in seconds |

Dynamic key families:

- `part.<id>`: `body-comfort` (Settle in), `preparation` (Transmutation Box), `relaxation` (Relaxation), `resonant-tuning` (Resonant Tuning), `energy-ball` (REBAL / Energy Ball), `focus-ten` (Focus 10 entry).
- `option.full` (Full), `option.short` (Short), `option.reminder` (Reminder), `option.off` (Omit).
- `background.white/pink/brown/rain/ocean` and `cue.chime/gong` reuse existing timeline ambience/transition labels.
- `preset.<pinned-id>` uses the same exact preset identity and original title as the existing catalog. Local user titles are not translated.
