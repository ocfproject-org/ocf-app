# Custom function text-recipe foundation

This source-only milestone implements the first independent lane of the
[custom function and Focus journey roadmap](CUSTOM_FUNCTION_TEMPLATES.md).
It is not a claim that **Create** navigation, a native recording session,
device backup, portable media ZIP, or a user-facing locale route is shipped.

## Exact neutral starter and authoring contract

- `CustomFunctionStarter.fromBundledCatalog` independently pins the exact
  bundled `assets/personal/en-US.json` bytes at SHA-256
  `fbd4553eab68d4988d7d77342c2fa47ef35e220cc15d05b6df0a26f624f7ce8c`.
  It requires that all 58 ordinary plans have identical sections and events
  after replacing only their opener/body/closer resource IDs. The single
  distinct Energy Ball preparation profile is excluded; it cannot supply a
  hidden or arbitrary donor. No existing unique wording or voice is copied.
  The starter digest binds the normalized structure and full source catalog
  digest, while its revision also retains the upstream commit and locale.
- `materialize(recipe)` requires the exact matching starter. It returns an
  independent in-memory `PersonalFunctionPlan` with genuine shared resource
  IDs and custom UUID-owned slot resource IDs, preserving existing timing and
  gain anchors. It never enters the official catalog or marks official
  functions learned. Existing placement handles body repetitions and waking
  or sleep policies. This initial starter resolves only en-US; nonmatching
  script/locale dependencies fail closed, with no hidden English fallback.
- `requiredTakePrompts(recipe)` returns every exact shared and custom
  `TakePrompt` for the standard full default. Custom prompts are identified
  by their UUID-owned slot resource, locale, and exact wording SHA-256.
  Identical shared wording retains the existing shared identity. Editing one
  custom slot invalidates only that slot's previous wording identity.
  `readiness(recipe, verifiedTakes)` accepts only caller-verified take
  identities, so missing or stale recordings never appear ready by default.
  The eventual Create integration must independently read the accepted-take
  index and verify the referenced local media with the existing helper before
  supplying this set. The current review displays missing recordings; it does
  not play or synthesize any audio.
- `CustomFunctionAuthoringPage` is a standalone responsive form/review widget
  with injected UI copy, section labels, and plural-aware readiness summary.
  A user can enter title, description, all three unique scripts, and each
  complete display/spoken cue and pronunciation, explicitly linking each cue
  to its usage slots. Review shows ordered real blocks, wording, cues,
  recording readiness and custom non-official provenance. Save and optional
  JSON share happen only by pressing their reviewed actions. A share
  callback returns true only upon actual successful export (false on file
  picker cancel). A saved/re-exported recipe retains its identity and new
  edits create new revisions. The widget can open an imported recipe after
  an independent confirmation. Root integration supplies actual file-picker
  exports and local collection navigation; callback tests are not claims
  about native share delivery.

## Portable local recipes

The implemented text-only [schema](../schema/custom-function-v1.schema.json)
has an independently generated, synthetic
[example](../schema/custom-function-v1.example.json). The immutable parser and
store verify more than JSON Schema: exact SHA-256 wording/revision digests
over sorted-key UTF-8 JSON; matching template/script locales; no duplicate
or dangling/unused cue IDs; no duplicate object keys even with escaped
spellings; 128 KiB encoded envelope; bounded nesting; stricter UTF-16 length
validation and no invalid code units or control characters. Cues are metadata
references with complete authored display/spoken phrases, not instructions
to inject extra generated narration.

Read-only import review distinguishes a brand new identity, an identical
revision and a different revision. It also reports exact local starter
availability, never fetching or changing dependencies. Only explicit save
writes a bounded immutable revision under the caller's managed
`custom-functions/<custom-id>/<revision>.json` subdirectory. A different
revision requires explicit permission or cloning to a new UUID. Exact imports
are no-ops. The store serializes ordinary writes through the existing
process-local managed-root lease, checks links and immutable identities, and
stages writes before renaming into place. It never uses a path from the
imported JSON. Existing revisions are not overwritten; current and imported
selection are the future collection UI's explicit choice. No automatic play,
fetch, execution, media copying or official catalog/learning changes occur.

The sandboxed app's single-instance/process ownership, backup integration and
actual device import/share picker acceptance still need to be verified at
integration. Incomplete form drafts (before title/three scripts/cues are
valid) remain in the current widget; durable incomplete-draft storage is a
separate follow-up. Complete text recipes can already be saved before any
recordings are present.

## Integration sequence and preparation compatibility

The focused journey lane owns the separate `PreparationPlan` and
`SharedPreparationBindings` contract. The current v1 envelope has one
explicit text-only capability and the exact standard starter dependency; it
does **not** silently accept arbitrary preparation, media, or playback fields.
The future integrated revision must add a recognized required capability or
version for the shared preparation plan (`PreparationPlan.full()` first),
persist exact choices using that model, and fail closed for missing
dependencies/unsupported capabilities. Resolve shared takes independently and
remove/replace the relevant canonical preparation events deliberately without
duplicating them. Do not duplicate the preparation model in custom recipes.
Do not alter existing official plan clocks or invent an unverified new
template. Add locale-specific exact shared prompt receipts before allowing
materialization in any other language.

The page's injectable copy keys are listed below with proposed English values
for the localization owner. Root integration must author/verify the complete
EN/ES/PT-BR/FR equivalents and shared section labels before exposing Create.

| Key | English |
| --- | --- |
| pageTitle | Make a custom OCF function |
| notOfficial | Custom/community function, not official OCF. |
| name | Function name |
| description | Description (optional) |
| opener | Opener |
| body | Body |
| closer | Closer |
| cues | Cues used in this function |
| addCue | Add cue |
| removeCue | Remove cue |
| cueRole | Cue role |
| displayCue | Display cue |
| spokenCue | Spoken cue |
| pronunciation | Pronunciation (optional) |
| usedIn | Used in |
| review | Review function |
| orderedSections | Ordered function sections |
| edit | Edit function |
| save | Save function |
| share | Share text recipe |
| saved | Function saved |
| shared | Text recipe exported |
| invalidDraft | Check the name, all three scripts, and each complete cue and usage. |
| saveFailed | Could not save the function. Your draft remains open. |
| shareFailed | Could not export the recipe. Your draft remains open. |
| shareCancelled | Export canceled. |
| takeReadinessLabel | {ready} of {total} recordings ready |

Test scope: exact same pinned timing catalog; all 58 neutral ordinary plans
compared against real existing measured-speech timing fixtures, custom text
and store negative cases, cross-root interchange, and standalone widget
author/review/save/share callback journey with exact take readiness. Full
production Create wiring, actual recorder/player/export, supported preparation
settings, locale rollout, backups and cross-platform physical check remain
separate gates.

The next source-only [recording and assembly adapter](CUSTOM_FUNCTION_RECORDING_ADAPTER.md) adds exact verified recording setup and independent ordinary timeline compilation; it does not by itself expose a released Create route.
