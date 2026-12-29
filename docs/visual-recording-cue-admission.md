# Recording cue admission (original Labs evidence; ordinary OCF is the new development home)

For new recordings and templates, follow the [canonical guided visual synchronization contract](GUIDED_VISUAL_SYNC_CONTRACT.md). This page retains historical cue-review evidence.

The official original-recording path carries the selected encoding only after the file has passed the existing verified transfer or offline-file check. Smart compositions, local files, other voices/editions and unknown tracks never acquire inferred timestamps. The registered exact records bind each encoding asset ID and hash, the release manifest hash and the reviewed receipt hash. MP3 and FLAC are admitted separately; canonical MP3 identity and published duration are also checked because the catalog session uses MP3 as its canonical identity.

For Energy Ball v0.3.0, the project’s published `audio-0.3.0` manifest, exact VTT and SRT companions, and technical receipt verify 237 matching measured caption events and unchanged compressed audio packets. The phase records use only explicit caption boundaries and preserve unmarked gaps. Optional actions are demonstrations, not assumptions about user choices. See `visual-recording-energy-ball-receipt.json`. The source companions are available with the original publication; no recording was downloaded or reconstructed to derive this map.

For further recordings, obtain the authorized release metadata and actual measured caption or authored cue sidecars; verify all hashes against the pinned publication and exact selected encoding. Manually review semantic action boundaries, declare the rendering adapter, leave unsupported intervals blank, generate a source receipt and add per-encoding records. Test exact identity, mismatch, seeks, pause, gaps, optional intent and native renderer adapters before admitting. Never use title/duration alone or stretch an unrelated demo over a recording. Unknown or unmapped playback uses selectable ambient scenes and explicitly does not claim narration synchronization.

Shared relaxation uses the independent reviewed caption onset for each body-area group across the 178 exact recordings. A grouped caption may mention multiple neighboring body parts; the visual dwells in that group and does not claim word-level timing. Countdown and pauses retain the current region until a new region is narrated. Introductory and whole-body passages use a neutral wash. Typed custom blocks without finer narration cues retain an explicitly illustrative timing sweep; they are not treated as recording-specific timestamps.

Actual Android acceptance remains required before a release is published. The Flutter tests are source-level proof and do not assert Android performance or installed native playback.

### Private authored guidance and portable recipes

Labs stores explicit typed block identity in the independently versioned
`visualGuidance` segment object (`schemaVersion: 1`, optional
`preparation` enum or `focusLevel`; at least one required). The reader rejects
unknown fields, versions, invalid identities and the unpublished unversioned
prototype keys. No title inference or guessed cue is performed. Reusable
definitions preserve identity independently of their occurrence's duration.

The session recipe must declare `ocf.timeline.labs-visual-guidance.v1` exactly
when the timeline or any linked definition includes this metadata. Originally only Labs enabled that capability; the held ordinary
qualification enables it only with its explicit guided marker. Unmarked builds
retain their existing supported capability set. The historical capability name
remains stable for compatibility. Old untyped timelines and recipes remain playable
without an inferred preparation slot. The test uses a synthetic timing-only
WAV, reorders clip-fit and edited fixed-duration blocks, saves and cold-opens
the timeline, exports an included-media ZIP, verifies and imports into a fresh
independent local Library, opens the persisted destination again, and checks
actual playback-plan seek boundaries. This is a host-level local-store
portability witness, not a second physical Android device test.
