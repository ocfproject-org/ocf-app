# Focus journey and preparation starter foundation

**Released feature with historical engineering evidence.** Alpha.294 GitHub Preview provides editable Focus journeys through Create, and Alpha.289 Google Play Closed Alpha includes the shared journey feature. The Create entry point, editable shelf, explicit file import/export, recorder navigation and exact locale-admitted shared narration below are available in those released builds. See the README's installed Alpha.294 screenshots. Installed Android screenshots establish the actual editor; native route tests exercise the full synthetic playback/export path. Physical-device audio and Apple installation remain separate checks. This document retains the original implementation contract and test details.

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
  emits ordinary timed `SessionSegment`s with measured narration. New guided
  selections fit automatically by default (null editable duration), showing
  the actual narration length or exact shared authored timing, including its
  pauses. Explicit fixed timing, including existing saved values, is kept
  on source replacement; use Fit duration to voice to reset. A deliberately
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
  Library narration choices include ordinary narration and deliberately created
  excerpts. Scripted accepted takes remain reachable through the exact shared
  preparation route, not unrelated generic narration menus. Local Focus holds
  use signal beds; optional preparation sound beds can also use ambience.
  Earlier explicit selections remain visible, with a warning and replace/remove
  controls; no existing source is retagged or removed.
  Actual catalog identities are matched by unique content digest, media role and
  duration; review also validates actual bytes and native duration. Renaming
  an official downloaded bed does not change its identity. Use the explicit
  matching-catalog option to retain verified Focus metadata. A user-authored
  stereo motion can use any chosen bed (or an explicitly silent hold), subject
  to 30 seconds before and 4 seconds after the join and existing overlap/timing
  rules. It overlays the directionally authored stereo texture; it is not a
  measurement or retuning of the bed. Existing verified catalog sweeps and
  the older Focus 11 explicit acknowledgement are unchanged. Focus 20 remains
  explicitly source-free. No automatic Focus 20 insertion or Focus20 DSP.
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
  Version 1 retains the original exact envelope and defaults. New
  slow stereo-sweeping pink or field recordings, optional end fade, and
  explicitly selected guided preparation beds use version 2 only when present,
  with exact ordered required capabilities (where present)
  `ocf.timeline.interval-cue.v1`, `ocf.focus-journey.count-prompt.v1`,
  `ocf.timeline.end-fade.v1`,
  `ocf.focus-journey.preparation-beds.v1`,
  `ocf.background.stereo-sweeping-pink.v1` or
  `ocf.background.field-recordings.v1` or
  `ocf.timeline.custom-background.v1` as applicable. A custom continuous
  background is an exact managed `backgroundAudioKey`, mutually exclusive
  with a built-in background. It carries into the ordinary v15 playback
  recipe, uses the same continuous mixer layer, and never substitutes another
  source. Unknown, duplicate or
  omitted capability declarations fail closed, including a new selection
  under the old v1 envelope. Compiled session recipes use the existing
  native v7/v8 and timeline v11/v12/v13 capability gates.
- An optional count-up narration on each ascending awake hold is disabled
  by default. Its editable reading text starts with “Please count slowly from
  10 to 12.” (localized and using the selected levels). The user records or
  selects actual ordinary local narration; text alone does not generate audio,
  guarantee that a recording contains those words, or confer catalog identity.
  It adds measured speech and explicit quiet counting time; the same bed
  continues. If a stereo sweep is enabled, the cue and wait end before the
  existing 30-second outgoing / 4-second incoming sweep. Otherwise the count
  ends before the existing ordinary join's possible early fade. The existing
  hold duration is retained and added time is visible. A single anchored
  voice in the existing playback block avoids extra bed joins or transition
  chimes. Changes to the selected pair retain the previous editable cue but
  block review until it is removed and set up for the new pair. Interval
  reminders on the same hold conflict explicitly. The optional count field
  is guarded by the editable recipe's capability; old recipes are unchanged,
  and compiled playback uses ordinary timeline voice metadata. The editable
  recipe stores exact local source references, not audio; export/share and
  playback pack paths retain their existing separate formats.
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
  the successfully reviewed compilation; the setup page itself never mutates a
  working timeline, downloads or starts playback. Its integration adapter
  stores editable drafts only on Save, and opens the ordinary Timeline editor
  only after explicit Continue. Imported exact sequences are retained until
  explicitly replaced. Shared narration is enabled only for independently
  resolved timing and exact accepted local takes; unsupported variants retain
  the option to select or record local narration.
  For localization, `JourneyCopy = String Function(String key, String
  fallback)` receives every static displayed label and dynamic label
  prefixes (`part.<id>`, `option.<name>`, `background.<name>`,
  `cue.<name>`, `preset.<id>`); `validationCopy` receives the actual
  validation message for localization. The parent adapter should supply
  complete EN/ES/PT-BR/FR keys and localized error handling. The integrated
  adapter is `lib/l10n/focus_journey_copy.dart`; language admission is
  unchanged.

## Verification boundary

Focused tests use synthetic metadata only, load the actual bundled catalog,
and exercise the exact timeline and pack codec (including a complete recipe
round-trip), plus actual Flutter setup interaction. They demonstrate:
readiness blocks, component/choice persistence, exact accepted prompt
identity validation, no mixed recording substitution, measured clip order and
timing, user-owned explicit unsupported levels, existing sweep/C1/cap
boundaries, explicit sleep policy and actual reviewed generation of native
timeline blocks. No media or public tracks were generated/downloaded.
The integrated route suite separately exercises actual Create navigation,
synthetic verified local narration and bed media, save/reopen, import/export
review and native playback through a Linux device-free paced-null test engine.
The staged marked French locale test opens the actual guided recorder using the
verified French prompt identity and wording; canceling does not create a take.
The count-prompt route additionally tests all five locale controls, exact
source references through editable save/reopen/export/import, missing or stale
selection rejection, and native playback-plan geometry. The optional
`focus_journey_count_native_test.dart` uses an explicitly isolated Linux test
engine and two short nonmusical synthetic marker renders: 43 seconds total,
voice at 5–6s, continued bed during counting at 6–8s, stereo sweep 8–42s.
It checks source decoder/hash verification, bed loop phase, and no sweep
effect outside the window after fixed export gain normalization. It does
not access any personal recording or require a physical audio device.
No physical microphone/audio-output, installed app, or published release is
asserted.

Run with the pinned project Flutter:
```sh
flutter test --no-pub --concurrency 1 test/template_preparation_test.dart \
  test/focus_journey_test.dart test/focus_journey_setup_test.dart \
  test/focus_journey_store_test.dart test/focus_journey_shared_preparation_test.dart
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
| `sleep20` | Explicit Focus 20 sleep hold; no Focus bed. |
| `sweep` | Explicit stereo sweep to next hold |
| `sweepEligibility` | Optional directional stereo motion, independent of the bed. Requires sufficient transition time. |
| `target` | Target Focus level |
| `title` | Build a Focus journey |
| `total` | Playable duration |
| `transitionCue` | Transition onset cue |
| `unavailableBed` | Selected bed is unavailable |
| `useProgression` | Use suggested progression |
| `wakeC1` | Wake with C1 |
| `wakingSeconds` | Waking signal duration in seconds |

Dynamic key families:

- `part.<id>`: `body-comfort` (Settle in), `preparation` (Transmutation Box), `relaxation` (Relaxation), `resonant-tuning` (Resonant Tuning), `energy-ball` (Energy Ball), `focus-ten` (Focus 10 entry).
- `option.full` (Full), `option.short` (Short), `option.reminder` (Reminder), `option.off` (Omit).
- `background.white/pink/brown/rain/ocean` and `cue.chime/gong` reuse existing timeline ambience/transition labels.
- `preset.<pinned-id>` uses the same exact preset identity and original title as the existing catalog. Local user titles are not translated.


## Integrated user workflow

1. Open **Create → Build a Focus journey** and choose **New journey**. The
   default is the complete guided preparation; adjust each component, select
   shared exact accepted recordings when available, or record/select your own
   narration. Choose audio directly from the system file picker as well as
   from the Library. Selected files are copied into the managed Library to
   keep their exact identities available for saving and export. For each
   guided journey component, optionally choose a pinned Focus bed (verified
   level), or a user-owned bed (no verified level), and its independent gain.
   The bed loops under the narration; an explicit silent or omitted component
   does not acquire a bed. No old draft or saved session is changed implicitly.
   An unsupported shared variant is not converted to an English
   recording or a guessed excerpt of Smart Play.
2. Choose a target progression, then review each duration, exact locally saved
   bed, variant and transition. Choose a continuous background, including the
   separately credited field recordings or slow stereo-sweeping pink, or
   select existing Library audio or choose a file directly with the shared
   Library / Presets / Choose file chooser. The continuous audio also plays
   through timed source-free preparation intervals; it cannot be combined
   with a built-in continuous background. An optional natural end fade in seconds (blank retains the existing
   ending). These settings carry into the compiled ordinary timeline.
   A requested unsupported Focus level needs
   an explicitly chosen local bed. It is never automatically replaced.
3. **Save editable draft** stores the recipe locally without playback. Reopen it
   from the shelf. A saved draft may still have missing audio or preparation.
4. Use **Review journey** and **Continue with reviewed timeline** only when
   requested local audio actually verifies. Continue opens the ordinary
   timeline editor; start playback there. Save or export the compiled ordinary
   timeline separately from the editable journey.
5. Export the editable recipe from the shelf after explicit confirmation; it
   transfers settings and content keys, not audio bytes. Import first reviews
   preparation and holds, requires explicit Save, and never starts playback.
   Re-select missing local audio when necessary. Existing timeline media pack
   transfer remains separate; include selected managed media in a ZIP for a
   self-contained playback session. Editable journey references prevent source
   deletion or silent global substitution; explicitly edit the recipe first. Editable recipes are stored independently; this
   draft does not yet add special recipe backup/restore categories.

Integration files: `lib/focus_journey_library.dart` (shelf, verified media and
recorder routes), `lib/focus_journey_store.dart` (local immutable drafts),
`lib/focus_journey_files.dart` (bounded explicit recipe exchange),
`lib/focus_journey_shared_preparation.dart` (independent exact preparation
timing and accepted takes), and `lib/main.dart` (Create navigation).
The Energy Ball is the OCF heart-centered exercise, distinct from REBAL. No independently timed neutral Energy Ball sequence is admitted by the current Personal projection. Record local narration using the provided original OCF reading words (English reviewed, translated readings provisional), or explicitly select an ordinary narration clip. New local preparation and count recordings are saved as ordinary narration, never as affirmations. Pacing suggestions are separated from the speakable text. New full guided journey starters preselect the exact numbered Focus 10 bed where the catalog has it, or the sole exact locally available Focus 10 variant if the numbered bed is not local; saved recipes retain their existing choices, and explicit silence, omission, or removal remains available. The user must obtain the exact bed locally before review. Nested block edits and recorder/file-picker return preserve the prior scroll position and the edited card rather than refocusing the name field. Existing legacy count instructions are converted to actual localized number words only when the user explicitly records again; saved audio and custom text are otherwise retained. The current optional count prompt is for ascending awake holds; the waking C1 ending remains a sound cue, not a narrated countdown. No new official audio or shared take is implied.

Local preparation wording is projected from Core commit `4939aaf520277b20ad0b9b5f36a42eac8dfdc59c`, with original resource IDs, per-locale status, version and source paths in `assets/help/journey-narration.json`. Full settling is unnumbered, brief settling uses the original reviewed cue wording, and Focus Ten entry has a separate one-through-ten count; Energy Ball uses the canonical heart-centered formation/expansion/turning passages and the existing optional completion. Resonant Tuning and Transmutation Box use existing authored preparation sections; local recordings are not promoted to official audio.

The paced-null integration route tests run with a disposable data/config root
and synthetic WAV fixtures:

```sh
out=$(mktemp -d /tmp/ocf-fj-native.XXXXXXXX)
mkdir "$out/data" "$out/config"
cmake -S native -B "$out/native" -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_CXX_FLAGS=-DOCF_TEST_PACED_NULL_AUDIO
cmake --build "$out/native" --target ocf_engine --parallel 2
OCF_FJ_NATIVE_FIXTURE="$out" OCF_FJ_PACED_NULL=1 \
 XDG_DATA_HOME="$out/data" XDG_CONFIG_HOME="$out/config" \
 LD_LIBRARY_PATH="$out/native" flutter test --no-pub --concurrency=1 \
 test/focus_journey_routes_test.dart
```

For the additional receipt-verified French shared recorder route, supply
`OCF_REGULAR_LOCALE_FIXTURES` with the separately staged ordinary signed-source
payload directory following [Regular locale payload](REGULAR_LOCALE_PAYLOAD.md).
The test checks its exact pinned projection digest. Without a staged payload
that extra test is explicitly skipped, not treated as a locale acceptance.


The aggregate route tests save, reopen, export and explicitly reimport a new
v2 recipe for each of sweeping pink, stereo rain, stereo ocean and mono sea
in EN, ES, PT-BR and FR respectively. They verify native 48 kHz stereo
24-bit FLAC frame count and actual field asset hashes. With
`OCF_FJ_DECODE_FLAC=1` they also independently decode the output and verify
the whole-mix smoothstep fade against an explicit reference fade, with an
exact unchanged prefix and zero final stereo samples. The earlier default
repeated-bed natural shape (up to four seconds, bed only) remains unchanged
when final fade is omitted; an explicit whole-mix fade replaces it, not a
second nested envelope.

The [current source recorder capture](../screenshots/journey-count-narration-source.png) is the actual widget after a synthetic PCM capture was finalized through `test/journey_recorder_role_test.dart`, including its separate pacing guidance, prefilled name and no affirmation switch. The same test saves the fixture as ordinary local narration through the real native decoder and managed Library; it does not test physical microphone capture.
