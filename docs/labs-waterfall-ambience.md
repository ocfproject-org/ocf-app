# Experimental waterfall ambience

The Visual practice audio settings → Optional background ambience → Presets
picker offers **Waterfall (synthesized)**. It is an original, locally generated
16-second, 48 kHz stereo PCM noise texture, not a field recording or downloaded
audio. The continuous lower-mid rush and independently spread fine spray are
generated with deterministic noise and circularly initialized filters; small
periodic texture variations avoid an abrupt loop boundary. RMS is targeted to
−27 dBFS and peaks capped at −13 dBFS, matching the existing conservative
original rain/ocean preset mastering. It has no tonal carrier or guide cues.

The explicit selection uses a background isolate and imports the resulting
`waterfall-v1.wav` into the app's existing managed Library as ambience. The
content hash deduplicates repeated selections without overwriting another role
or an existing copy. The selected source, independent background gain, Focus
sound bed, narration, overall volume and practice duration use the same
existing visual-practice preference and native mixer path. No source IDs,
backup schema, engine ABI, original audio, ordinary preset choices, or online
services are changed. Generated WAVs use the ordinary Library's portable
local-media mechanism and can be reselected without regenerating them.

The original implementation and algorithm are in
`lib/labs_waterfall_ambience.dart`, covered by the standalone deterministic
quality/identity, five localization, ordinary picker exclusion, native managed
import/role conflict, and actual populated visual-practice route tests in
`test/labs_waterfall_ambience_test.dart` and
`test/visual_practice_ambient_mix_test.dart`. Physical Android playback quality
remains a separate native acceptance check.
