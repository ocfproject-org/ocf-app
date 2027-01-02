# Timeline and playback usability: community request tracker

**Status:** all six requests shipped in [Preview 0.1.0-alpha.284](https://github.com/ocfproject-org/ocf-app/releases/tag/v0.1.0-alpha.284) and remain in [Preview 0.1.0-alpha.355](https://github.com/ocfproject-org/ocf-app/releases/tag/v0.1.0-alpha.355). See the [released changelog](../../CHANGELOG.md), [community tracker #434](https://github.com/ocfproject-org/ocf-app/pull/434), and [aggregate implementation #448](https://github.com/ocfproject-org/ocf-app/pull/448). The design and acceptance criteria below are retained as historical engineering context. This records shipped Preview scope, not the first Google Play delivery or physical verification on every OS.

| Requested improvement | Acceptance |
| --- | --- |
| Optional end-of-timeline fade | Set an explicit final fade and duration in timeline settings, off by default for existing behavior. Actual natural end fades the requested interval on the native audio clock without extending the timeline. Live and FLAC render match; retain cap/stop/pause, learned-completion, stereo and explicit waking/sleep semantics. |
| Slow stereo sweeping pink noise | Add optional clearly named slow left/right stereo movement to pink noise, independent of Focus sweeps and other bed/narration lanes. Available wherever background noise is offered (Quick Play/mix/timeline), saved/restored and reflected in export. Preserve existing noise choices/indexes, linked gain, channel calibration and stereo; no change to signal beds or unsupported Focus metadata. |
| Better nature backgrounds | Three credited field-recording choices shipped: stereo rain, stereo ocean and mono sea, alongside the original synthetic rain/ocean choices. Review provenance, attribution, looping, stereo/mono identity, level, size and offline behavior before any further additions. Do not bundle unlicensed recordings or fetch protected music. |
| Favourites entry on main Play/Listen screen | One obvious Favourites destination from the main Play screen, showing both official recordings and saved custom timelines. The user can add/remove a favourite from the relevant details/save route and open it quickly. Keep stable official recording identity and custom timeline identity separate, preserve old favorites and saved drafts; local-only, restart and backup/import behavior verified. |
| Default loop and source-duration guidance | Make Loop the bed if it ends early the default for newly authored bed-backed blocks, not a forced change to existing/imported explicit false settings. Show verified playable source/excerpt length and when a hold exceeds the source; distinguish source-free block, finite source, slice/offset and loop. Keep intentional non-looping choices, voice timing and native behavior unchanged. |
| Separate reusable block content from timeline placements | Define/edit stable reusable block content (bed, selected recordings, voices, relative positions, internal mix settings). Each timeline occurrence controls its own duration and interaction with adjacent blocks, including joins/fades, transition cue and optional supported Focus sweep. One F10 block can be placed twice with different hold lengths; editing the block's content updates intentional shared uses only, while changing one occurrence's duration/edge settings never changes another. Explicit duplicate/copy and safe independent edits; preserve legacy timelines and imports. |

## Original implementation sequence and ongoing guardrails

1. Audit current native timeline clock and final fade. The current compiled Dart
   plan computes a stop/fade for an early session limit; a natural completion
   must not be relabelled as capped merely to obtain a fade. Add a versioned
   optional end fade, preserve natural-completion learning and compare actual
   native live/FLAC output. Do not swallow an ending/return cue silently.
2. Apply the loop default only at creation; expose the actual available source
   duration and guidance. Do not rewrite persisted explicit choices.
3. Design reusable definitions and per-occurrence/edge settings. Retain exact
   existing window/offset, voices, fades, exit signals, stereo sweeps, ambience,
   limits and endings; new schema/capability must be explicit. Legacy version
   reads preserve exact playback rather than silently upgrading, flattening,
   deduplicating or changing block duration. Use transactional save/restore,
   bounded validation, stable identities, and deliberate migration. The
   independent custom-function/Focus journey roadmap consumes existing or
   future verified timeline semantics; avoid conflicting edits or premature
   coupling.
4. Implement optional procedural pink-noise stereo movement with a documented
   slow period and equal-power or otherwise bounded smooth stereo pan; no
   abrupt changes/phase-cancelling fake stereo or gain jumps. Use the existing
   native audio/clock path, pause/resume and offline export, keeping the bed
   and voices independent. Validate actual PCM through native synthetic tests.
   New serialized options must fail closed in older readers, not be mistaken
   for rain/ocean or an existing noise color. Any further natural-sound source assets
   require separate licensed review.
5. Build a unified Favourites collection from existing official recording
   favorite data and stable saved-timeline IDs; no separate contradictory
   favorite store for official recordings. Deliberate add/remove, reorder or
   clear only within that collection. Resolve an imported/renamed/deleted
   saved timeline safely; never change an unrelated current draft or
   auto-download/autoplay. Reuse existing official route and timeline review
   route. Backups preserve status/local privacy, including imported website
   favorites; stale references surface a clear recovery/removal choice.
6. Localize every newly surfaced label, help/error and info-box for all
   supported locales, including French when that branch is integrated. Keep
   English behavior/wording outside the requested changes unchanged. Update
   README, actual screenshots, Help and release notes only against verified
   usable routes. Test on real packaged Android and desktop targets where
   possible, retain normal protected merges, CI and release/rollback gates.

This historical tracker does not authorize an unverified release, changes to a
user library, new asset redistribution, or a store submission. Use only synthetic test media and existing permitted
project assets; keep all audio generation independent of official recordings.

## Nature-sound provenance and separate bundled choices

The user supplied the first two candidates. Their source pages were checked on
2026-12-25 and explicitly list CC0. All three are natural sound recordings,
not music. Original lossless files require a Freesound login; licensing
metadata was verified. The user later supplied all three original WAVs, and the separate derived assets now retain exact source/derivative hashes, channel identities, peak and seam measurements, transformations and creator credits in [Field recordings](../../assets/ambience/FIELD_RECORDINGS.md). Existing synthetic rain and ocean assets stay byte-identical. The shipped choices are credited in Settings → Open-source licenses. Source-level widget and native playback/export tests do not replace package and physical-device acceptance.

| Candidate and creator | Source format and review |
| --- | --- |
| [Rain Loop 1 — richwise](https://freesound.org/people/richwise/sounds/584945/) | 72.760 s stereo, 48 kHz, 24-bit WAV, CC0; loopable rain field recording. |
| [sea loop.wav — PospecStudio](https://freesound.org/people/PospecStudio/sounds/621786/) | 49.835 s mono, 44.1 kHz, 16-bit WAV, CC0; ocean around rocks. Do not imply a genuine stereo field. |
| [Ambiance_Ocean_Praia_dos_Moinhos_Loop_Stereo_02 — Nox_Sound](https://freesound.org/people/Nox_Sound/sounds/829627/) | 58 s stereo, 96 kHz, 24-bit WAV, CC0; admitted stereo ocean field-recording choice; see linked provenance. |

Regardless of CC0's attribution terms, credit each selected original in the
app's sound credits/About and the repository's asset/provenance notices:
exact creator and sound title, public source URL and CC0 license link, original
file SHA-256, retrieval/check date, final derived asset SHA-256, and an honest
summary of resampling, level matching, loop repair or other modifications. Keep
the asset source evidence with the release and identify mono as mono. For future choices, choose
only after verifying the actual originals and comparing seam, dynamic range,
channel independence, reasonable level, offline size and playback/export
behavior; preserve existing audio until accepted. No access workaround for
login-gated originals, and no private uploads or personal recordings.

### Preserve previously saved ambience and transition intent

The existing `rain` and `ocean` identifiers resolve original project-owned
Apache-2.0 procedural loops, not these field recordings. Their exact current
assets are `rain.flac` (12 s, SHA-256
`df1e6d350dd101459c99c73d18f8e1d2b3d36ca3e993f75d30ed725490c0dd4e`) and
`ocean-surf.flac` (20 s, SHA-256
`f3123166636cadee8b5b7b6f7fc9570e415f7db2dba18bce256cc1b75dc264a4`).
Legacy recipes name `rain`/`ocean` without source revision: replacing those
bytes or meanings would change saved/imported sessions without consent. Keep
both legacy IDs/assets and give each admitted field recording a distinct
stable, versioned ID and explicit required capability. Offer the higher-quality
new choice for new sessions; preserve old restores and replay/export exactly.
Make accessible credits reachable from the ambience picker and About. Derive
both credits and repository notice from the same verified provenance record.
An older reader reports an unsupported/missing source, not a silent fallback.

For repeated blocks, key join overrides by ordered adjacent occurrence IDs,
not shared content definition ID, list position or merely Focus level. Test
45 s F10 → 8 s F12 → 12 s referencing the same F10 definition, with an upward
sweep at the first F10→F12 join. Reorder F12 behind the short F10: the old
join is no longer active; do not silently retarget its sweep. Deliberate
reassignment must still enforce the existing minimum lead/tail windows.
Editing a shared definition updates its intended references only; clone one
occurrence before independent content edits. A shorter placement with a
voice ending after its hold must fail review; a compact exported bed lacking
repeatable source samples must fail rather than truncate/stretch/repeat it.
Legacy identical-looking blocks remain independent immutable snapshots unless
the user deliberately chooses to share definitions. Test exact old recipe
restore and live/FLAC parity as well as the new format round-trip.
