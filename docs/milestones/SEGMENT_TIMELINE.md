# Segment timeline and Personal Function starter

This is a follow-up to the alpha.10 player. It is not an alpha.10 feature.
The goal is to make an ordered sequence as easy to build as a single
voice/background overlay.

## The builder

Use a vertical flow with a start time and duration on every card. Give each
card accessible move-up and move-down controls, in addition to any drag
interaction. Edits do not alter an in-progress session. A card can use:

- A local sound bed for a specified duration, with explicit repeat behavior.
  Focus labels describe the user's selected source, not a generated profile.
- Optional imported or locally recorded speech, with an offset and volume
  within the card. A cue or affirmation cannot spill across a card boundary.
- A published reusable Smart Play clip selected on demand from the verified
  shared inventory. These are complete mixes. Include the actual available
  choices for preparation, short relaxation, tuning, Energy Ball reminder,
  affirmation, and short return. Don't assume identical joins or continuous
  underlying ambience when used outside their original Smart Play plan.

Provide a Personal Function starter that can use pre-made preparation
segments, then a Focus 11 card for the person's recorded voice and a separate
optional Focus 20 sleep card. The user chooses the bed for each. Allow local
editable example wording beside the record/preview/re-record buttons. Use
approved OCF copy when supplied; do not use proprietary training words or
invent official cues. Personal recordings and text stay on device. Start with
the reusable structure and editable text, not a canned final meditation.
Sleep endings should offer an explicit leave-asleep path and must not quietly
append a waking return. Keep current single-mix and portable pack behavior.

## Verification target

Build a scaled synthetic version of 10 minutes of Focus 10 followed by a
different Focus 11 bed and a single voice cue only in the second card. On
one audio-clock timeline verify card boundaries inside a device callback
block, no first-card voice, no lost or overlapping frames at the boundary,
smooth gain changes, pause holding the overall position, and no queued
speech at stop or sleep cutoff. Extend the same verification to the full
10-minute first card and to reordered, removed, invalid and missing sources.
Start the second card's decoder ahead of its boundary; no blocking operations
or file IO on the playback callback. Check an explicit sleeping ending,
temporary working-file cleanup, identity verification for downloaded clips
and portable recipe round-trip. On device, check that card labels and
reorder/edit actions work with handheld and desktop layouts and screen
readers. Add receipts for verified platforms separately.

## December 1 follow-up: saved building blocks and size-aware packs

The timeline is active work again. Keep the existing single-mix workflow:
a user can save a named mix or excerpt as a building block, then insert it
one or more times. Insertion snapshots the recipe, not the audio bytes;
editing a library preset does not silently rewrite an existing sequence.
Support explicit segment duration or Fit to voice (lead-in + the selected
speech span + tail). Let multiple spoken clips use independent offsets,
and offer exact bed/speech ranges via the Library's excerpt tool. A short
bed is looped only if the user enabled looping; selecting Fit to voice does
not stretch or reinterpret the audio. Keep repeats explicit in the timeline.

First proof: assemble a 10-minute Focus 10 block with a cue after its
start, then a Focus 11 block with a chosen lead-in and spoken clip, then
repeat a block. Verify order, pauses, offsets, mix boundaries and clean stop
in the active player; transfer with a session pack and play it offline.

For smaller packs, use the timeline/mix rules to determine which source
ranges are actually read. Reuse one derivative when ranges overlap or the
same shorter excerpt appears more than once; for disjoint ranges, include
each needed span or the smaller verified equivalent. Respect the full
cycle of repeating/crossfading files if the session reaches it. Do not trim
unbounded playback or flatten independent layers. Provide byte estimates
and a full-source choice; default to proposing compact mode only if the
verified export is smaller. If PCM clips outweigh the original compressed
source, keep the original rather than claiming a size saving. Do not
rewrite or delete library originals, and do not expose private media off
device. Old packs must still open.

### Optional transitions and a record-your-own starter

Keep official browsing on the primary Listen path and entry to the builder
under Create, so basic listeners never need to open a mixer. Include an
overall session limit distinct from the sum of individual block lengths.
Offer a neutral join and optional upward/downward stereo sweeps from the
project's existing transition design. The sweep is independent of the beds
and none by default; verify both stereo directions, notably where adjacent
blocks reuse the same bedding.

Offer an optional waking C1 ending overlay, using the project-approved
waking signal and timing. Never silently add it to a sleep ending. Keep the
overlay, speaker/voice cue, and bed independent; do not relabel a generic
noise or beat as the official C1 signal.

Build example Personal Function templates from the actual canonical OCF
session structure for the matching function profile. Distinguish common
structure, spoken material or audio that already exists, the unique function
instructions, and the separate waking or sleep ending. Each recordable slot
can preview editable OCF sample wording while guiding record, listen and
replace. Shared approved blocks/recordings can be recorded once and reused;
for a second function, only its unique parts need to be spoken again. Keep
assembly and voice content local, and do not substitute a proprietary
transcript or guessed wording for the OCF source.

A separate [Focus journey starter roadmap](CUSTOM_FUNCTION_TEMPLATES.md#unguided-focus-journey-starter)
will build editable progressions from adjustable guided preparation and timed
unguided holds, without requiring manual assembly of every block. It uses the
existing timeline and supported bed/transition registry, not assumed profiles.

## Local timeline checkpoint

Create → Build a session timeline edits independent, named block recipes. Pick
one local bed, choose whether to loop it, and position up to eight voice
clips. A fixed length or the last voice's measured end plus tail determines
the block length. Add, repeat, move or edit copies without rewriting the
saved preset. Save the assembly and presets together on the device; this
preview does not include timeline ZIPs, compact source export or templates.

A dedicated native producer pre-opens the next block and mixes into one
bounded stereo output ring, so the callback neither opens files nor schedules
voice from a UI timer. Neutral joins use short sample-clock fades without
overlap or added time. A sleep limit is separate from the sum of blocks;
pausing preserves both positions. Single tracks retain their existing seek
bar; custom timelines show elapsed time without a seek bar. Directional
transitions and the optional waking return signal are not present here.

Synthetic native tests cover 600 seconds on the audio clock, exact frame
counts across non-aligned boundaries, distinct stereo beds, repeated blocks,
two overlapping voices, loop timing, and invalid sources/clips. A virtual
device test covers pause, resume, rejection without replacing active playback,
timer cutoff and stop. These are not physical listening results.

## Portable whole-source timeline checkpoint

From Create → Build a session timeline, open **Export timeline or choose
cover**. A ZIP initially selects all referenced sources exactly once, even
if the same block or clip is used more than once. Recipe JSON contains
references only. Open either through **Import or export a session** and
review the block count, included sources, missing versions and cover before
importing. Playback starts only when requested. An imported timeline can be
played without replacing an existing working draft; **Keep as current
timeline** explicitly saves it as the working draft. Existing single-mix
archives remain supported.

The distinct required capability is `ocf.timeline.v1`; older readers must
not substitute legacy mix playback. Timeline and referenced logical media
are validated separately from the stored ZIP entries (at most 128 distinct
sources, 130 total entries, 128 KiB manifest, and 2 GiB archive). Included
audio is verified by SHA-256 and native decoding before installation.
Portable archives contain the named assembly and its cover, not the entire
reusable preset library. This checkpoint does not slice source bytes or
change loop or edit semantics. Smaller ZIPs that carry only used intervals
remain gated on verified playback equivalence and smaller actual ZIP bytes.

## Compact timeline export

A block may choose a starting point within its sound bed. This does not move
or trim its voice cues. A looping full bed still wraps at its true end to
the beginning of the same source. Timeline backups without offsets retain
the original format; offset and compact-window packs require the explicit
`ocf.timeline.bed-ranges.v1` capability so older apps cannot play the wrong
source range.

Opt in to **Prefer a smaller session ZIP** with all referenced audio
selected. The exporter merges overlapping/adjacent intervals, deduplicates
repeats, and records separate included files for separate intervals. It does
not flatten layers. Only lossless, native 48 kHz PCM the app can preserve
exactly is currently extracted. Compressed/out-of-rate files, full reached
loop cycles and voice sources stay whole when required; compact mode may
still shorten other eligible beds in the same session. The ZIP writer
compares exact stored entry sizes and manifest overhead and emits a compact
archive only when that is smaller. It verifies each stored audio SHA-256
while writing. The original remains untouched. The size comparison is
reported after export. Keep the option off to take the whole files.

Compact copies preserve the original audio edge envelope rather than
fading artificially at each cut. Media provenance retains the original
hash/key. An edit beyond the included range requires shortening the block
or choosing the full original; selecting the matching original restores
the original offset. All ordered blocks remain editable, including after
a stop-time cap, so compact export calculates coverage across the whole
assembly rather than silently deleting material behind a reversible cap.
Existing whole-source ZIPs and recipes remain supported.

For the portable fixtures, run `bash tool/check-native.sh` and
`bash tool/make-compact-fixtures.sh NEW_DIRECTORY`. Point
`OCF_MEDIA_FIXTURES` and `OCF_COMPACT_FIXTURES` at their outputs and use a
freshly built native library when running Flutter tests. Set
`OCF_TEST_LONG_COMPACT=1` for both fixture generation and testing to include
the hour-long case (about 0.6 GB of temporary test audio).

### Playback and saved blocks

The reusable block library and Play order are separate. A new block can be
kept and added to Play order in one action, or kept only for later reuse.
For blocks already in the library, **Add [name] to play order** queues a
snapshot. **Save timeline** saves the current order and the block library;
it never queues blocks on its own. The player explains what is missing
when an empty timeline has saved blocks and enables Play as soon as a
block is queued. Editing a saved block still does not edit snapshots in
Play order.

### Seeking in an assembled timeline

The native audio engine exposes the effective timeline duration, including
an optional playback limit, to the regular player. A seek opens the
destination block and audio sources at their correct sample positions on a
worker, then switches the prepared audio at the requested time. It retains
pause, the session cutoff and fade, the phase within looping beds, in-block
voice timing, and the offset into any directional sweep or waking C1 signal.
A failed staging attempt leaves the current playback available. Seek never
edits the timeline or exports a premixed track.

### Bed handoffs at sweep-enabled transitions

A sweep-enabled join between two beds now blends the old bed into the
next one over up to 750 ms, using its available continuation or existing
loop setting. The next bed still starts at its exact selected source
offset. Narration, block times, sweep audio and placement are unchanged.
When an audio file cannot overlap without looping or extending it, both
beds gently taper at the join instead. A compact export preserves the
required original continuation when available. Existing portable files
with no such extra material remain usable and use the taper if needed.

Natural timeline completion gently fades the final sound bed for up to
four seconds, without changing session length or attenuating narration,
directional sweeps, or the waking signal. Short beds use a shorter fade.
An explicit shorter playback timer keeps its existing deadline and fade.

Adjacent sound beds can now overlap without a stereo sweep label, for up
to 1.5 seconds. Near a hard source end or a loop wrap, the new bed starts
fading in before the block boundary instead of leaving a dip at the join.
When there is no source audio before the chosen offset, the overlap
starts with the beginning of that chosen audio rather than replaying it
at the boundary. The bed can overlap early; speech and block times stay
fixed. A deliberate gap where a bed runs out before its block is not
filled. Compact packs retain the audio needed around supported joins.

Timeline playback uses a higher mix level, still honoring the user's
volume and source gains. Peak protection applies at the same gain in
both channels and reserves room for the authored overlays.

### Localized timeline regression coverage

The canonical app ARB catalog supplies the Timeline form, save and validation
feedback, bulk levels, reusable blocks, imported and named session controls,
and visible navigation path in English, Spanish and Brazilian Portuguese.
`test/cumulative_timeline_options_test.dart` checks the actual working draft
and level and timing interactions; `test/timeline_localizations_test.dart`
checks imported/named isolation and original C1 marker controls.
`test/cumulative_timeline_title_test.dart` distinguishes an untouched display
default from authored or persisted titles and verifies named recipe identity.
The segment and crossfade widget tests exercise saved values and controls.

Locale selection does not modify existing authored names, stored working
drafts, audio identity, timing or engine behavior. Native audio and installed
device acceptance remain separate checks.
