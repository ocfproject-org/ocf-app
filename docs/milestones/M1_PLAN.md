# First installable milestone: 0.1.0-alpha.1
Android ARM64 signed OCF Preview APK and Linux amd64 Debian package for Pop!_OS 24.04. No store or public publication. Start with packaged Flutter on both targets, then evaluate flutter_soloud 5.4.2 against bounded streaming, native audio-clock scheduling and stop, independent stereo mixing and lifecycle. Pin actual versions used; do not advertise unverified official DSP.
Follow with local recording/import, managed media, saved recipes and accessible controls; verified real OCF download/cache, open JSON and selected-media ZIP interchange, then packaged end-to-end, upgrade and real-time soak acceptance. Keep authoring and published audio repositories unchanged. Bundle only nonprivate licensed fixtures.

## Audio engine decision
Evaluated flutter_soloud 5.4.2 (published source archive
`cb9f6d6b20623abffb59fcc93eeb29f87264ef207547c02d399c4ef97a133b05`).
Its SoLoud mixer takes the audio mutex in `mix_internal` and its WAV/FLAC/MP3
disk stream implementation performs file reads/decoding via `getAudio` during
mixing. These are concrete conflicts with the callback requirements.
Use miniaudio 0.11.26 directly for device I/O and decoders, with an OCF
render-thread clock and mixer and bounded worker-side decoded queues. No VST.
Existing time-ledger and provenance rules are unchanged. Source pins reviewed:
OCF `971dcbba822ff1070de304b70ce35e037aa3efb4` (recorded/hybrid narration,
semantic DSP); Audio `3327ff45b4a7541028bda03468922f63147bbb04`
(release-format contract, Smart Play splice design). Whole mixed releases
remain opaque sources; no inferred stems or profile substitutions.
