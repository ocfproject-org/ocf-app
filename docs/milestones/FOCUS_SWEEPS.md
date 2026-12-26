# Optional Focus transition sweeps

In **Create → Build a session timeline**, edit two consecutive building
blocks and give them different awake Focus labels. On the first block turn
on **Stereo sweep into next block**. The listed Focus levels are metadata
for scheduling the optional sound, not a way to change the signal profile
or an indication of the listener's state. The app does not relabel or
change the bed recordings.

This preview uses the checked-in version 1 pair of direction effects:
upward travels left to right and downward right to left. The 34-second
stereo texture starts 30 seconds before the handoff and has a four-second
tail after it. The existing beds and speech remain at their original
speed and level, with ordinary joins; the sweep is an independent audio
layer. Effects default off. Same-level, unlabeled, Focus 20 sleep
transitions, overlapping sweeps and transitions that do not fit the
session limit are not scheduled. The editor reports a timing conflict;
the cap or block lengths are never silently changed.

User-directed **User stereo motion** is an independent optional directional texture for custom timelines, including unverified local beds. It is not a claim that the source has a verified Focus frequency. The controls and portable capability `ocf.timeline.user-stereo-sweep.v1` distinguish this from verified Focus-level sweep metadata; the same join-time and nonoverlap limits still apply. Continuous custom background may coexist without being retuned. Standalone timeline schema 16 represents user motion alone and schema 17 both custom background and user motion; supported recipes declare both capabilities when present.

The portability capability `ocf.timeline.focus-sweep.v1` identifies this
fixed bundled pair. A supported app verifies the bundled asset hashes
and plays them offline. ZIPs carry the user's selected sounds separately,
not copies of the built-in effects. Older apps must decline such recipes
rather than play a different version silently.

## Provenance

- Reference source is the Apache-2.0 OCF
  [directional overlay](https://github.com/ocfproject-org/open-consciousness-functions/blob/971dcbba822ff1070de304b70ce35e037aa3efb4/examples/smart-playback/directional_overlay.py)
  and [texture](https://github.com/ocfproject-org/open-consciousness-functions/blob/971dcbba822ff1070de304b70ce35e037aa3efb4/examples/smart-playback/directional_texture.py).
- Development-only `tool/render-focus-sweeps.py` verifies the two
  upstream source digests and explicitly selects
  `gentle-full-width-v1`. The app uses a fixed −42 dB overlay scale instead
  of the reference caller's −36 dB to fit its mixer headroom. No bed is
  normalized or time-stretched.
- Both sources are rendered at 48 kHz stereo to signed PCM16 and packaged
  as lossless FLAC. For reproduction, encode each generated `.s16le` with
  `ffmpeg -f s16le -ar 48000 -ac 2 -i INPUT -c:a flac -compression_level 8 OUTPUT`.
  The two pinned playback hashes are in `lib/focus_sweeps.dart`.
- These clips are generated synthetic textures, not proprietary audio
  and not recordings of a Focus level. The separate optional waking C1
  ending is not included in this build.
