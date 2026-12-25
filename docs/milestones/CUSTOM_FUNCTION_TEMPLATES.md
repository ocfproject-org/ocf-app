# Roadmap: custom OCF functions and guided-preparation Focus journey templates

**Status:** planned, independent follow-on track. No feature, schema change,
release or public catalog admission is implemented by this document. Keep the
current localization and installer gates moving independently.

## User journey

Add **Create → Make a custom OCF function** next to the existing Personal
Function and timeline builders. A listener should not have to construct a
session block by block. Choose a built-in, versioned OCF function template,
then supply the following in a guided form:

- A name, optional description or intended purpose, and script language.
- The function's unique **opener**, **body** and **closer** instructions.
- The complete written and spoken cue phrases the function uses, with named
  roles (for example activate, release or other user-defined practice cues),
  where they are used, and optional pronunciation notes. Do not invent or
  concatenate cue words automatically. Preview the exact wording in context.
- Local Focus beds and the optional ending (wake or leave asleep), with the
  existing template's defaults shown before the user changes anything.

Tap **Review function** to see the complete ordered sections, authored cue
references, editable timings and voice-take readiness. Shared preparation and
transition blocks are pre-populated from the project's versioned OCF template;
accept existing takes only when the exact prompt, locale and wording identity
match. Use the existing personal recorder to record or replace only missing
or changed parts, audition, save, and review the assembled timeline. Offer
playback and optional further timeline editing without replacing an existing
working draft. Save the custom function even if it is not recorded yet.

Imported functions appear in a separate **My functions / Shared with me**
collection with a clear **Custom / Community, not official OCF** label, not
among official recordings. Imported templates can be cloned, edited, practiced
locally and re-exported. A user's own cue collection and local learned status
can refer to its custom identity; an imported recipe must never set official
learned state, favorite status, or change the official catalog. No account,
network, central approval or official release is needed to use a custom function.

## Adjustable guided preparation for both starters

Both the custom-function starter and the unguided Focus journey starter begin
with the complete, natural guided OCF preparation sequence appropriate to the
selected template. Preparation is separate from the practice/Focus hold phase.
Use the existing Smart Play style for supported choices, with a clearly named
**Preparation** step: settling/body comfort, Transmutation Box, short/long
relaxation, Resonant Tuning (supported durations), REBAL/Energy Ball and the
appropriate Focus 10 entry as applicable. Show precisely which preparation
parts are present, their order and duration, and whether each is guided by a
selected local take, a verified supported project clip or an explicitly
selected silent interval. Start with full ordinary preparation, allow listeners
to shorten, lengthen, omit or replace eligible components deliberately, and
explain missing sources. A required template-specific block must not disappear
as an unintended side effect of changing another option. A user who wants the
whole journey unguided can explicitly omit guided preparation or choose silent
prep (not silently change the default).

Reuse the supported option identities, labels and persistence pattern from
Smart Play, not its sealed official recording splice/import privileges. Custom
sessions use independently verified preparation clips/shared takes or silent
blocks and the existing timeline clock. Never cut an opaque official mixed
recording into guessed sections, infer timing from another audio release, or
claim that a sequence is an original official session. Allow per-journey saved
choices, a one-session override and an explicit use/save-as-default choice;
template/import edits never change global Smart Play defaults or another saved
session without consent. Include exact prep choices, chosen media/take hashes,
lengths and timing anchors in portable recipes when relevant. Shared prep takes
can be reused by both template families if exact wording/locale/source matches.

## Unguided Focus journey starter

Add a separate **Create → Build a Focus journey** guided setup. Choose a
single-level hold, a progressively ascending ladder, a custom progression, or
a progression with a step-down return. Proposed starter examples: Focus 10;
10 → 12; 10 → 12 → 15; and 10 → 12 → 15 → 18, with higher targets and different
sequences offered when the corresponding supported Focus profiles are actually
available. A **Target Focus level** picker suggests an editable supported
progression, not a hard-coded rule that every numeric level between endpoints
must be played. The initial sequence begins with normal guided preparation,
then the Focus 10 entry, then the selected progression with **unguided** holds.
No body narration is added unless the listener chooses a guided component.
Check the transition/return order in the preview, including independently
selected ending. Users can add, skip, reorder or repeat eligible levels, choose
bed/profile variants, and adjust each hold length and overall duration. Make
editable In/Out time and total duration visible. Support existing bed-transition
crossfade, explicit sweep only when supported by both levels, optional onset
chime/gong, ambience (including rain/ocean), and an explicit waking or sleep
ending with the existing semantics. A prep-only silent block is valid.

Use the existing official Focus bed catalog and timeline representation:
`lib/official_focus_beds.dart`, `lib/timeline.dart`, `lib/focus_sweeps.dart`.
Current source permits focus-level metadata only for 10, 11, 12, 15, 20 and 21;
Focus 18 and higher requested sequences require reviewed extension of the
supported bed/profile registry and transition capability as appropriate. A
missing or experimental bed must be shown as missing or experimental; never
substitute a nearby number, invent signal parameters or imply a specific
frequency/profile result. Separate available bed playback from sweep-capable
states and retain the established Focus 20 sleep/no-DSP boundaries. Do not
silently select Focus 20 because it is numerically in a progression. Allow
user-owned custom beds explicitly identified as such without recording claims.
Read the current actual catalog and use exact stable bed/preset references;
keep official vs user-supplied provenance distinct.

Compile the selected journey into ordinary independent timed blocks using
existing native timeline assembly, not a new playback engine. Save the setup
so it can be reopened as a template and adjusted without manual rebuilding.
Reuse existing recipe JSON and selected-media ZIP as the playback interchange;
if editable progression/preparation metadata needs a new capability, add a
versioned, validated extension. Older readers must reject unsupported required
behavior instead of silently dropping or changing stages. Share a recipe-only
journey by default, with optional explicitly selected media as in the other
starter. Import and use offline without catalog approval, with missing-bed
review and no automatic external fetching/playback. A user can open two
saved journeys with different progressions and preparation choices and not
change either source or the global defaults.

## Default structure and safety of the template

Reuse the canonical OCF Personal Function source and existing assembly engine
([Personal Functions](PERSONAL_FUNCTIONS.md), [timeline](SEGMENT_TIMELINE.md)).
The standard starter pre-populates the exact shared section order and timing
anchors from an independently pinned supported template, including its body
comfort, Transmutation Box, relaxation, Focus 10 entry, opening cue/state,
Focus 11 practice, closing cue/state, rest/quiet repetitions and appropriate
return/closer. Explain optional blocks in the editor; do not silently replace
or reorder them. Preserve the project's zero or explicit Focus20 DSP policy,
quiet repetitions, exact start/end timing, and independent waking C1 behavior.
If a supported template requires its own Resonant Tuning or Energy Ball
practice, keep that specific preparation; it must not disappear when the user
selects a different bed. Do not imply that all templates have those blocks.
A later template can optionally connect to a visual meditation scene by its
stable section/event ID; visual rendering is not required for function creation
or playback.

Select a known template by identity and version/digest, not an official function
ID selected arbitrarily as a donor. Extract a neutral reusable structure from
reviewed project-owned shared blocks and parameterized slots; do not copy the
unique instructions or recordings of an existing function. User content stays
separate from shared text and cannot replace canonical locale resources. Keep
existing English wording, plan clocks and official Personal Function behavior
unchanged. Other supported app languages need the complete authoring UI and
accurate shared default text, not automatic translation of user-authored content.

## Portable editable function versus finished audio

Provide two explicit share choices:

1. **Share function recipe** (default): a versioned human-readable JSON file of
   the authored text/cues, stable slot/section IDs, chosen template identity and
   dependency hashes, optional user-chosen timing/bed references, title,
   description and language. Include the source/revision and licensing metadata
   for any redistributable shared defaults; link or materialize only exact
   supported project-owned text, not third-party recordings. This contains no
   voice audio, private journal, personal profile, diagnostics or device paths.
   The recipient sees a review and can reuse their own shared takes, record
   the custom parts, choose available local beds and play offline.
2. **Share function with selected recordings** (optional): a bounded ZIP with
   the recipe and explicitly included, content-addressed, permitted media.
   Show every selected source, size, what the recipient gets, and missing
   dependencies before Save/Share. Include accepted take/audio mappings only
   by explicit selection and with their prompt and wording digests. Never
   include private recordings, profile data, or third-party audio without a
   deliberate selection and permission to redistribute. A recipe remains
   useful without audio; ordinary rendered FLAC/MP3 and current session ZIP
   export remain separate [portable session formats](../SESSION_PACKS.md).

Use a separately versioned custom-function envelope (proposed format
`org.ocfproject.custom-function`, schema version 1), not an incompatible silent
reinterpretation of current `org.ocfproject.session` v1. Reuse common validated
media, hashing, bounded ZIP review and transaction code where applicable. The
following is a **proposed design**, not a shipping schema:

| Field | Meaning |
| --- | --- |
| `format`, `schemaVersion`, `requiredCapabilities` | Explicit supported parser and playback/authoring requirements. |
| `id`, `revision`, `parentRevision` | Namespaced custom UUID and immutable revision identity; clone creates distinct local identity. |
| `title`, `description`, `locale` | Human-readable user content; locale applies to user script and shared text selection. |
| `template` | Stable starter ID, version, canonical source revision, independent digest and supported profile; no spoofed official `TemplateOrigin`. |
| `slots` | Exact authored opener, body and closer plus stable role/reference IDs and text digests. |
| `cues` | Distinct custom cue IDs, role, full display/spoken phrase, optional pronunciation/usage; slot references must resolve. |
| `settings` | Exact adjustable guided preparation choices and durations, optional bed references, pacing, supported shared components, ending and user-chosen options. |
| `media`, `includedMedia`, `takeReferences` | Optional verified content hashes and consented relative references; no absolute paths. |
| `provenance` | Local/community identity, origin revision and optional author-selected attribution/license; never mark a recipe official or reviewed. |

Use a custom UUID namespace and deterministic revision fingerprints, separate
from official `OCF-XXX-NNN` and catalog learning semantics. Editing the same
shared function should create a new revision while leaving existing saved
sessions and recordings playable. Import an already present exact revision as
an identical no-op; offer review/clone for a different revision or name
collision. Reject malformed, unknown or unsupported required capabilities
rather than silently changing content or timing. If an older template version
or exact media is missing, show the dependency and allow deliberate local
resolution or re-authoring. Do not substitute a newer template silently.

Import must be read-only until explicit confirmation, and never start playback,
modify the official catalog, download untrusted URLs or execute imported code.
Apply bounded sizes/counts, content digests, finite validated timing, cue-slot
reference integrity, path/ZIP traversal and symlink/duplicate checks, reserved
identity rules, transactional staging, cancellation, and failure cleanup. Keep
existing data and older JSON/session ZIP compatibility intact. For device
backup, let the user explicitly include/exclude custom functions and their
selected media; sharing a recipe is not a complete device backup.

## Parallel implementation milestones

| Phase | Concrete deliverable |
| --- | --- |
| FP1: guided-preparation Focus journeys | Parallel foundation: supported bed/profile and transition capability validation, template progression selection, Smart Play style preparation choices, compile to timed blocks. No new DSP. |
| FP2: journey builder and portable recipes | Full preparation first; editable progression, holds, variants and endings. Persistent template, local playback, recipe transfer, cross-device/offline import and old-pack regression tests. |
| CF1: versioned starter and domain model | Inventory supported canonical template profiles and slots; pin the default structure. Add distinct custom IDs/revisions, capability-aware versioned schema, synthetic fixtures and strict validators. No change to official assets or any renderer. |
| CF2: guided authoring and recording | Create entry, form, cue editor, localized shared defaults, review ordered blocks, local save/edit/clone and exact take reuse. Exercise the existing recorder/assembly and optional wake/sleep settings. |
| CF3: recipe transfer | JSON export/import, speaker-friendly preview, duplicate/revision handling, missing-dependency resolution, offline re-recording and playback, genuine cross-device round-trip. |
| CF4: consented media packs and backups | Selected-media ZIP, explicit inclusion/size/licensing review, take references and backup/restore; protect existing originals and prevent silent replacement. |
| CF5: acceptance and release | Real package testing for Android, Linux, Windows, macOS/iOS as available; full existing UI/native/audio/locale/backup and old-pack compatibility gates; current docs, Help, actual screenshots and release notes. Ship only verified platforms. |

## End-to-end acceptance

- Select a proposed 10 → 12 → 15 → 18 journey with full normal preparation;
  where a verified Focus 18 bed/profile exists the correct target appears and
  plays, otherwise the unavailable level is explicitly blocked with a clear
  resolution. Verify a different valid progression and target; change individual
  holds and transitions without building raw blocks. Preparation can be changed
  with the familiar Smart Play-style control choices; the body stays unguided.
  Persist and import exact per-journey choices offline, including approved
  silent or skipped prep, without changing global preferences. Verify actual
  native timing, bed identity/variant, transitions and ending.
- A first-time user can name a new function, enter only unique opener/body/closer
  and cue phrases, and get the complete pre-populated standard ordered blocks.
  An incomplete draft saves locally; a complete draft records/plays without
  editing a raw timeline. Cue preview matches the user's exact wording.
- With existing matching shared takes, only newly authored/changed prompts need
  recording. Preserve previous sessions and voice takes, existing English
  behavior and the separate official Personal Function path. Toggle wake/sleep
  without missing the closer, unwanted C1, or incorrect block timing.
- Share a recipe-only JSON from device A; device B offline imports, clearly
  labels it custom, resolves its local template/takes/beds, records missing
  parts and previews/plays the same structure. Exported custom text/cue identity
  and timing preferences round-trip exactly; use no account or catalog approval.
- Optional selected-media ZIP imports and plays on a second device with the exact
  included recordings and appropriate permissions. Duplicate/missing media,
  tampered hashes, oversized/invalid input, unsupported versions, conflicting
  identities, interrupted import, cancel and backup/restore leave old data safe.
- Verify actual native stereo/timing, pause/resume, transitions, playback/export
  parity and current supported language/accessibility journeys; tests with
  synthetic input are not real microphone or physical-device proof. Contextual
  official and custom provenance remain distinct on every surfaced path.

The official catalog remains the separate reviewed project publication process.
Community exchange is deliberately local/file-based first; a hosted marketplace,
moderation layer, auto-generated narration or automatic catalog contribution is
outside these milestones and would require its own decision.
