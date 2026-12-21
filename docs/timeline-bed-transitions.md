# Adjustable Timeline bed transitions (native groundwork)

This adds an optional frame-count parameter to the internal Timeline planner
used by live playback and offline rendering. Existing entry points pass no
override, so Auto stays unchanged. This is not an end-of-session fade, Quick
Play loop crossfade, Focus sweep, exit signal, or a crossfade of spoken clips.

An explicit request from 0.25 to 10 seconds at 48 kHz is a ceiling. A join
requires two adjacent beds and cannot use more than one quarter of either
block. The planner honors the selected audio windows, never extends a
non-looping source, and retains the existing early-blend fallback when the
outgoing samples cannot continue past the join. It does not move block or
spoken-cue timing, a sleep deadline, or Focus and waking cues.

## Remaining app integration

1. Put a single **Bed transition fade** control in **Create → Timeline**, by
   timeline-level settings rather than per-block Focus Sweep or Ending. Use
   **Auto** by default and explain that short blocks or limited source audio
   can shorten the effect. A timeline without adjacent beds has no transition
   to adjust. Add the applicable locale strings, help and screenshots.
2. Store an optional integer frame count under a new, explicit recipe schema
   when set. Preserve the exact previous representation for Auto. Older readers
   must reject the new format rather than silently play it as Auto or erase
   the preference. Retain template provenance, exit signals and waking
   markers across working drafts, named sessions, recipe packs and backups.
3. Add versioned native playback and FLAC export entry points, leaving old C
   structs/layouts unchanged. Validate the same duration range at both
   boundaries and pass the request through this shared planner. Missing
   native support must be reported, not silently treated as Auto.
4. Test the actual Timeline editor → choose fade → Save → reopen →
   play/seek/export route and exact old backup compatibility. Cover short
   blocks, missing beds, finite-source ends, repeat/trim windows, timer
   cancellation, Focus sweeps and platform-specific packaging.

Native tests cover longer and shorter fade PCM, unchanged Auto, finite-source
and short-block limits, and seek/reopen parity inside the longer transition.
There is no enabled UI, new ABI, installed-app, or physical-device claim.
