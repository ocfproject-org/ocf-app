# Portable session recipes
OCF recipe JSON and session ZIP use [session schema v1](schema/session-v1.schema.json).
The [noise-only JSON example](schema/session-v1.example.json) needs no other files.
Application versions and official OCF content editions are independent of this schema.

A ZIP contains `session.json` and only the selected `media/<sha256>.<format>` files.
ZIP v1 uses stored (uncompressed) regular files, up to 16 entries and 2 GiB total;
JSON is limited to 128 KiB. This avoids compression expansion and supports bounded
memory on both targets. OCF rejects absolute/traversal names, duplicates, links,
overlaps, unexpected archive files and unsupported required capabilities.
Never include private recordings or notes unless you intend to share them.

The three source slots are ambience, a recorded bed or a complete recording,
and scheduled spoken clip. Four levels and mute flags address those three plus
generic noise. Spoken repeats use a gap after the measured decoded clip ends.
Ambience crossfades apply only to the looping ambience lane, shorten subsequent
loop cycles by the fade length, and are off by default. The sleep timer is
relative to playing frames, pauses with the session, and cuts all layers with
an optional final fade ending at the chosen deadline. Restored recipes never
auto-start.

A timeline with an explicitly chosen background-bed transition carries
`ocf.timeline.bed-transition.v1` and a version 8 nested timeline recipe. An
older reader rejects that recipe rather than silently playing it with Auto.
Choosing Auto keeps the older recipe representation. This setting is
independent of the looping ambience crossfade or the end-of-session fade.

An explicitly chosen natural end fade uses
`ocf.timeline.end-fade.v1` and nested timeline schema v11. Turning it Off keeps
the old nested format. It fades the complete stereo mix at natural completion,
without extending blocks or simulating a timer. Earlier time limits keep their
existing timer fade. Explicit waking signals, Focus sweeps and transition
sounds must finish before the chosen fade; add room or shorten it if they
overlap. The option persists through timeline save, media replacement and
compact export. When combined with sweeping pink or field recordings, the nested timeline uses v12 or v13 respectively; the end-fade field is still explicit and the outer recipe requires both capabilities. Readers reject mismatched background/schema or omitted required capabilities.

A slow stereo-sweeping pink background carries
`ocf.background.stereo-sweeping-pink.v1`. Its stored name is `sweepingPink`,
in nested mix schema version 3 or timeline schema version 12. The older
white/pink/brown and rain/ocean encodings remain unchanged, and older readers
reject the new capability instead of substituting a different sound. It is
procedural and needs no included media. Only the pink-noise lane performs the
smooth 20-second left/right cycle; other source lanes retain their own stereo
balance and the existing linked headroom. Timeline playback and FLAC export
use the same frame position and noise stream, including across timed empty
blocks. This is an optional background sound, not a Focus sweep or a signal
profile.

A deliberately converted linked timeline uses nested schema v14 and the
required `ocf.timeline.reusable-placements.v1` capability. Its editable
definitions, occurrence IDs, occurrence timing, ordered joins and separate
settings survive export/import without flattening to repeated blocks. Older
apps reject this required capability. Per-edge transitions use native v8;
other timelines retain their existing versioned interfaces. The v14 envelope retains a v1–13 settings object and every applicable required capability, including end fade, sweeping pink and field recordings. See the
[linked timeline guide](timeline-reusable-placement-model.md).

Recipe JSON omits bytes. The import preview names missing sources; add the same
original audio to make its hash available again. Verified media is staged and
committed in one directory rename. Existing local audio is never replaced by an
import. Identical package bytes are deduplicated; existing local media wins when
the same key occurs in a pack. Packaging does not copy system permissions,
credentials, original external paths, or redirect URLs.

Field-recording ambience (Mix schema 4 / Timeline schema 13) uses stable
`rainFieldV1`, `oceanFieldV1` and `seaFieldV1` selections and requires
`ocf.background.field-recordings.v1` in addition to the existing bundled
ambience capability. Missing, extraneous or mismatched capabilities are
rejected; no field recording silently replaces the original synthetic
rain or ocean. Credits and source fingerprints are in
[assets/ambience/FIELD_RECORDINGS.md](../assets/ambience/FIELD_RECORDINGS.md).
