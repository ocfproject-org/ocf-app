# Reuse linked blocks in a timeline

Choose **Create → Timeline → Linked block editor**. The first opening asks
whether to convert this timeline; cancel leaves the current draft intact.
Blocks that look identical stay independent until you explicitly link an
occurrence. You can also start with a new empty sequence.

1. **Block definitions** hold content: a bed and its source range, voice clips
   and their relative positions, gains, looping, and the bed's Focus metadata.
   Create a definition, or deliberately copy an existing saved block into a
   definition. Editing shared content asks for confirmation when multiple
   occurrences use it.
2. **Add linked occurrence** places the same definition in the play order.
   Each occurrence has independent fixed or fit-to-voice duration, tail and
   exit signal. For example, reuse one Focus 10 definition for a 45-second
   opening and a 12-second return; they do not need duplicate content.
3. Use **Edit join** between adjacent occurrences to choose its Focus sweep,
   transition chime/gong (or no sound) and bed transition fade (inherit,
   Auto, or a specific 0.25–10 seconds). The fade is a ceiling: the planner
   honors each source range and one quarter of either block's time. Existing
   sweep/exit/waking restrictions still apply. Changing play order can remove
   joins with no-longer-adjacent placements; review the confirmation, then
   assign a new edge explicitly. The effect does not silently migrate.
4. To change content for just one occurrence, **Make independent copy** first.
   Delete unneeded definitions only when they have no linked occurrences.
   **Keep linked arrangement** returns to the timeline; use its Save action
   to persist the draft. Cancel the linked editor to discard its changes.

The global transition settings remain defaults for joins that inherit them.
The optional natural end fade operates on the whole final stereo mix; it is
not a per-join fade. New bed-backed blocks default to repeat if their hold
outlasts the bed; saved explicit loop settings are unchanged.

## Persistence and compatibility

`org.ocf.timeline-placements` v1 holds the editable graph inside timeline
schema v14; portable sessions require `ocf.timeline.reusable-placements.v1`.
Working and named session storage, backups, renames and portable recipes keep
stable definition/placement identities and ordered joins. Older readers fail
closed rather than silently flattening the arrangement. Compact export retains
full source media for linked definitions: different occurrences may need
different source windows, so it never silently splits or flattens them. Unconverted timeline
snapshots retain their existing schemas and behavior. Source ranges, voice
overrun, waking and sweep validation remain in force per occurrence.

Playback and FLAC use native v8 for independent adjacent settings, with the
same actual sample mixer, schedule, and source-duration limits. Uniform v8
settings reproduce the existing v7 route; v6/v7 and earlier entry points
remain available for unchanged timelines.

## Verification and remaining release scope

The focused Flutter tests drive the actual editor entry point, explicit
conversion/cancel, shared edit, independent occurrence timing, different
join settings, stable save/reopen, clone and reorder confirmation in English,
Spanish and Brazilian Portuguese, including compact join controls. Domain,
portable-pack and backup tests cover the v14 format and rejection of invalid
or stale references. A paced-null native test covers actual Dart v8 dispatch,
pause/resume, natural completion and FLAC export. Synthetic native tests
compare 1,728,000 stereo frames across the live and offline producers and
independently decoded v8 24-bit FLAC, verify legacy v7 parity for uniform joins,
and reject invalid override arrays.

These are source and simulated tests, not physical-device or installed-package
acceptance. The combined French release candidate must additionally verify
French controls/help, current packaged Android/desktop routes, actual README
screenshots in both themes, and hardware playback where available.


### Continuous custom background
The timeline-level source chooser accepts role-appropriate Library audio, shipped
noise/ambience presets, or an explicit audio file imported into the managed
Library. Optional background and transition cues remain independent. A custom
background loops beneath the complete resolved timeline, including timed silent
blocks, using the same resolved source for playback and FLAC export. Existing
preset and no-background formats remain unchanged. A direct timeline carrying a
custom managed source uses schema 15; a linked arrangement retains its outer
schema 14 and embeds schema 15 settings. Standalone user-directed stereo motion
without a custom background uses schema 16; a standalone recipe with both
capabilities uses schema 17. Neither previous schema is reinterpreted. Linked
arrangements retain outer schema 14, schema 15 settings and schema 2
per-placement user-motion joins. Portable recipes require each applicable
capability independently: `ocf.timeline.custom-background.v1` and
`ocf.timeline.user-stereo-sweep.v1`. The exact custom source remains in the
portable media set. Compact exports retain the entire background source. Saved references and
the working timeline prevent deletion until the reference is removed or replaced
through the reviewed replacement workflow.
