# Now playing: artwork, session details, and native transport

Follow-up to alpha.11. Player artwork, true seeking and custom cover export
are not in alpha.11. Do not reopen the independently deferred timeline or
streaming projects to implement this work.

1. For official Original and Smart Play, show the published artwork for the
   selected edition and voice without blocking playback. All 178 live MP3
   manifest entries across the three editions have exactly one PNG companion
   when keyed on both `provenance.master_sha256` and
   `provenance.source_manifest_sha256` within their verified manifest. PNG
   rows do not have a session field. Use the verified release manifest and
   companion SHA-256, size and official file URL. Never guess from the title;
   missing art should be a graceful fallback.
2. For custom playback show a generated cover and real setup details:
   title, selected actual source(s), speech/noise information, and timer when
   set. Offer a local custom image picker; verify image type and bound size
   and dimensions, normalize a copy without private metadata, and do not
   upload it. Include the cover with portable session export and import
   (validated manifest metadata plus a constrained artwork ZIP entry); old
   packs still work. A future combined-audio export should embed the same
   artwork in the supported output formats; this does not authorize or
   require adding render/export of mixed audio as part of this player change.
3. Keep the volume visually separate. A real playback position and
   duration should come from the native playback clock. Do not paint a
   pretend seek bar: only enable seeking for a verified seekable source.
   Test actual transport and screen-off integration separately, including
   paused seek, late seek, decoder readiness, end, and stop. Do not add
   arbitrary seeking to unsupported multitrack or generated sessions.
4. Eventually offer a short, skippable first-run tutorial, with replay in
   Settings. Cover loading and playing a track, Keep offline, sound/volume,
   and building a simple custom session. This is a backlog item, not an
   alpha.11 gate.

Verify latest Preparation Learning and Comfort art plus an older edition,
no network dependency for playback with cached audio, a synthetic custom
cover and settings round-trip, and visible fallbacks on both Android and
Linux. No store submissions or website changes.

## Official artwork identity checkpoint

The app can now resolve artwork from a checksum-verified publication
manifest, with no filename or title guess. It rejects ambiguous companions,
unsafe names, mismatched image bytes, and oversized image dimensions before
decode. A fixture test covers all 178 recordings in the three published
editions; focused manifest and transfer tests passed together. This checkpoint
does not yet display or cache artwork, and the distributed APK and .deb have
not changed.

## Official player integration checkpoint

Original and Smart Play hand the selected recording identity to Now Playing.
The cover loads after audio starts, and stopping or changing sessions cancels
the previous artwork request. If a cover is absent, offline, or undecodable,
the player retains the music icon and transport. Checked live PNG size and
digest for Preparation Learning and Comfort in 0.3.0 and Comfort in 0.2.0;
all three are 1400 × 1400. Widget and transfer checks passed. No packaged
artwork build has been delivered yet; custom presentation and native seek
remain separate.

## Custom player checkpoint

The custom mix player now lists the actual resolved audio titles by layer,
including loops, muted layers, selected noise and the configured sleep timer.
It generates a 512 × 512 OCF cover locally from the session title and layers;
no image or filenames are uploaded. Artwork generation is not a playback
precondition. Analyzer and three focused presentation tests passed. Image
override and session-pack portability remain unimplemented; no new APK or
Linux package has been published to the LAN.

## Session artwork format checkpoint

User-selected PNG and JPEG are decoded locally with input and dimension
limits, reduced to at most 512 px on the long side, and re-encoded without
original metadata. The optional ZIP cover is carried at artwork/cover.png,
with size and SHA-256 in session.json. Import accepts only the declared cover
and verifies the exact bytes and bounded modern PNG pixel data. Legacy ZIPs
still open and standalone recipe JSON stays media-free. The full 21-test
suite passed with native and public fixtures, including cover round-trip and
corruption rejection. The picker, session-screen integration and packaged
device checks remain separate.

## Cover picker and portable session UI checkpoint

Sessions and portability now lets the listener choose a PNG/JPEG through
the Android document picker or desktop picker, switch back to their generated
cover, and apply the session name and cover to Now Playing. The original
image stays untouched. A session ZIP includes the chosen/generated cover
even if no audio is selected; recipe JSON remains settings-only. Import
previews the verified cover and restores it into the current session.
Analyzer and 22 tests passed. The active draft cover is in memory; use a
session ZIP to retain/transfer it. Packaging and real device picker checks
have not yet been done.

## Native elapsed-time checkpoint

For a single non-looping file, elapsed time now counts decoded frames
actually handed to the native renderer, excluding silence from underruns.
The counter does not advance during pause and is cleared on completion or
stop. The screen shows elapsed time separately from the sleep countdown and
volume. Mixes, repeat playback and generated noise have no single-file
position; the player does not imply otherwise. A synthetic WAV on a Linux
virtual sink verified advance, pause, resume, natural end and reset. This
is not seeking or a duration display, and it is not in the alpha.12 download.

## December 1 polish and storage scope

The next build enlarges covers responsively, centers a large icon-only
Play/Pause with accessible labels, and moves the volume slider into its own
expandable control. Native elapsed time remains distinct from volume and the
sleep timer; do not call a recording seekable until decoder seeking works.
JSON and ZIP save dialogs should suggest the sanitized session title.

Data belongs in one organized application root per platform, with staged
temporary playback, caches, library media, recordings and session data easy
to identify. Show size and safe clear actions for disposable cache, and a
separate explicit removal action for downloaded official audio that was
kept offline. Protect active/background playback and never clear personal
media, preferences or saved sessions via a cache action. Remember a
user-selected OCF export folder or OS-supported equivalent, with a clear
reset/default and a save-as override. Custom managed-data location needs a
separate explicit migration and verification path, including fallback after
permission loss on Android; do not silently move or remove current data.

## Alpha.14 native seek candidate

The player offers a position slider and duration only for a single non-looping
file after the native decoder probes its length on a background worker. Moving
the slider does not decode on the UI thread. On release, the native worker
opens and prebuffers a replacement decoder at the requested position, then
swaps it while the audio device is stopped. A failed decoder preparation
does not discard the old stream. Stop and new playback invalidate old requests;
paused seeking does not resume sound and does not reset the sleep timer.
Generated noise, loops and multitrack mixes do not gain an artificial seek bar.
This does not add seek to Android's lock-screen controls.
