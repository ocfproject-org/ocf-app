# Audio source parity — mix, affirmation and local playback

In the working and named mix, each file lane presents Library, Presets and/or
Choose file only when the source is eligible. Ambience accepts ambience;
recorded bed/recording accepts signal-bed or complete recording; spoken accepts
narration or affirmation. Focus presets use the existing verified official
catalog/downloader. Recorded nature presets are exact bundled FLAC recordings
with existing project credits; only an explicit selection creates a
content-addressed real Library copy, with role checked after import. The
fourth generated background lane remains independently selected, muted and
leveled; selecting a file or preset for another lane does not set it.

Affirmation tracks can reuse or import an appropriate voice, record a voice,
and choose a Library/file/official Focus or bundled ambience bed. The same
actual bed/voice keys feed preview and saving. Bed-only saved/working timeline
replacement supports both signal-bed and ambience choices from Library,
direct managed file or verified recorded preset. Global replace uses same
role to avoid placing a bed in an incompatible mix lane; all existing
scoped review, fingerprint, journal and explicit old-file deletion guards
remain unchanged. Selecting a source does not itself apply a replacement.

Persistent recipes keep the existing managed-reference schema. Direct file
or recorded preset choice in a durable setup imports a real local Library
copy; that intentional copy remains if editing is later cancelled. In Create
single-file playback, direct file uses the existing operation-scoped
QuickPlayFileLease instead: no Library row, path or backup reference is
persisted. Cancelling or choosing another source closes the pending lease;
a successful native start transfers the lease to the existing playback
ownership cleanup, keeping it valid during pause/resume until stop or end.
Generated sound options and verified Focus presets also appear in Create;
legacy single-file and generated native playback behavior is retained.

All existing user-authored names, role constraints, MixDraft versions and
portable capabilities are preserved. Two added help strings describe the
durable copy and temporary selection behavior in EN/ES/PT-BR/FR/ZH-Hans; shared
chooser strings come from the shared dependency.

Tests cover role-specific compact selection in all four locales, legacy
mix/editor and replacement review, real verified ambience SHA and native PCM,
exact portable ZIP/backup roundtrip, role conflicts, and actual Create
transient cancellation/native playback paths (paced-null Linux fixture, not
a physical iOS/Android permission test). The direct-source fixture uses an
injected system-picker boundary; production uses the existing native picker.
These are historical source fixture checks, not claims of physical-device testing. Actual Alpha.294 Android Preview packaging and in-place upgrades passed; its Quick Play role-filtered background picker and synthetic M4A file playback were exercised in the installed disposable emulator.


Exact isolated verification: full Flutter analysis clean; 26 existing focused
widget/model tests passed, all four native local layout locale tests passed,
eight new role/source/PCM/portable and actual picker tests passed, and separate
three opt-in actual Library replacement routes passed (global review/apply/delete,
saved bed, working bed). Linux paced-null native engine built directly from
the same App source with `OCF_TEST_PACED_NULL_AUDIO`; no hardware audio output,
signing or device deployment. Hosted integrated CI and actual platform file
permission/chooser acceptance remain separate gates.

In Quick Play, each independent layer level follows its corresponding source chooser: Focus bed/source gain beneath the primary chooser, background gain beneath the background chooser. Structured editable block/hold bed and voice gains likewise follow their related source. The master volume retains its existing meaning. Cancelled or failed decoding never changes the previous choice or level; a compatible compressed source displays its original filename while using validated local WAV bytes.


## Long selected audio and reuse

Compressed M4A (and compatible Ogg on Android/Linux) is decoded locally to bounded native-rate, original-channel float WAV in a private staging file. For example, an hour at 48 kHz stereo is 1,382,400,000 PCM bytes plus the WAV header. The original provider copy and scratch output can coexist during conversion; the original is never altered. Where codec duration is available, available output storage is checked before full conversion. Unknown duration and write-time failures are handled without committing partial audio.

Choose file shows validation, decode progress in processed MiB, verification and saving stages. Cancel retains the previous selection and releases private scratch once cooperative cancellation completes. The first successful decode may take time, depending on device and source. Explicit managed imports keep one verified WAV in Library; choosing the same original bytes and role again verifies the existing normalized copy rather than decoding it again. A changed file or stale/missing cache cannot silently substitute a previous source. The disposable content-identity index contains only bounded metadata, is not a second audio copy, and is not required for backup or restore. The managed file and portable references remain authoritative. Portable backups include the managed PCM bytes only once per content identity; large decoded tracks can increase backup size substantially. Direct temporary playback continues not to import until an explicit save.

All ordinary untrusted audio files retain full native inspection. Only fresh private output from a successful full codec conversion receives the strict RIFF/float PCM receipt and worker-isolate digest. The receipt binds the exact path, length, frame count, sample rate, channels and modified time; existing managed content is rehashed before reuse.


## Cached Focus selection and audition

Saved Focus beds in the shared official picker are selected by rereading their
exact managed sidecar instead of enumerating unrelated Library media and imported
session packs. The original content-addressed SHA-256 and expected size still
verify; the checksum executes outside the UI isolate and the selected row shows
verification immediately. Interrupted-delete recovery is the exceptional path
that may need the existing full Library listing. A changed file or incompatible
role is refused without downloading a replacement or changing the existing choice.

The distinct Preview saved bed control plays up to 30 seconds of actual verified
local audio at the current OCF volume, using a privately owned native engine.
Pause, resume, and stop remain separate from choosing the row; selecting, closing
or covering the picker, switching sample, backgrounding the app or starting other
playback stops that independent sample. Missing presets are not auditioned from
the network. In the actual isolated Quick Play route a synthetic stereo FLAC,
pinned catalog and paced-null native engine confirmed audition remained playing
during its native monitor, paused/resumed, left the primary engine stopped, and
returned the selected bed without importing another file or creating a timeline.
Main playback began only on Start playback. Physical audio/output-device and
installed platform acceptance remain separate.
