# Reusable timeline definition and placement model (implementation checkpoint)

The isolated domain model in `lib/timeline_reusable_blocks.dart` establishes a
separate editable envelope, **not a shipped editor or session-package format**:

* `org.ocf.timeline-placements` v1 contains bounded definitions, placements,
  directed ordered-placement joins and independent timeline settings.
* Each definition describes content (media IDs, offsets/windows, relative
  voice positions, gains, loop and bed Focus metadata). The occurrences own
  independent fixed/fit durations and exit timing. Replacing a definition
  deliberately changes all its linked uses; cloning one occurrence assigns
  an independent definition while retaining its placement ID.
* Sweeps, prospective per-join fades and transition sounds are keyed to the
  exact ordered pair of adjacent placement IDs. Reorder returns the removed
  edges to the caller for review; it never retargets or preserves a dormant
  effect that might silently reactivate. Add an effect to a new edge explicitly.
* Legacy conversion creates a separate definition and placement for every
  snapshot, including equal-looking blocks. Existing libraries are not changed
  or automatically deduplicated. Valid uniform settings compile back into the
  exact existing `SessionTimeline` structure. All existing duration, compact
  bed, voice-overrun, sweep and waking validators apply per occurrence.

## Remaining guarded implementation work

The model deliberately does not yet write itself into working/named-session
stores, import it as a portable session pack, replace the current editor or
advertise heterogeneous edge playback. The current engine accepts a global
bed-transition duration and global cue; compiling dissimilar per-edge settings
fails closed. Add a versioned edge-aware playback/export route before enabling
them. Keep the old schema and import path exact and independent. A reviewed
opt-in conversion/transaction must preserve the entire legacy timeline and
backups. Preserve stable placement/definition IDs across restart, edit,
rename, duplicate, revision and share/import; validate all references and
missing assets. Unsupported older readers must reject a required arrangement
capability rather than flatten or reinterpret it.

Actual user acceptance still requires a definition/content editor, an
occurrence/edge editor, confirmation for linked edits and migration,
persisted independent placements, edge-aware native playback and FLAC parity,
English/Spanish/Portuguese/French Help and control localization, and screenshots
and packaged Android/desktop tests. A source-only model is not evidence that
those UX or release gates have completed.
