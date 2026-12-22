# Experimental visual sources

The opt-in build define `OCF_EXPERIMENTAL_VISUAL_SOURCES=true` exposes two
additional options in the existing Android/Linux ProjectM viewer. It is off
by default. Normally the viewer still reacts to audio and retains the existing
first-use disclosure, MilkDrop pack and rotation defaults. This does not add
a visualizer to platforms/builds without the existing viewer.

- **Independent signal** disables the passive audio tap and sends a small
  synthetic frame only to the existing ProjectM analysis channel. This is
  not the Focus profile, it does not mute or change playback, and no generated
  PCM is added to the audio engine. Presets still have their own motion.
- **Smooth flow** pauses ProjectM and draws a low-contrast procedural flow
  using the actual playback clock. Backgrounding, hiding, pausing, reduced
  motion and closing stop its frame timer. It reuses inline/full-screen
  controls. Neither option claims a physiological benefit.

## Public profile provenance

The Audio `focus-beds-0.3.0` manifest identifies the preset, SHA-256,
renderer revision, selected hold segment, overlap and as-distributed audio.
All five pinned Farfield preset bytes were checked at engine revision
`019fb804f3b274359e13e8cc9ca3b8fcaf9701f3`.

| Focus | Preset | SHA-256 |
| --- | --- | --- |
| 10 | focus-10.yaml | eb8ff64ec1a1334cd2f37a71f322cdc52566802723d4be4e9d9fdc8f6f7b4904 |
| 11 | focus-11-gamma-theta-pink.yaml | 461e46db3a21ff0035e34e1dd03184e4e5dab3224946cf0e598f09434ab70bd3 |
| 12 | focus-12.yaml | 4b46f9358300c625873f655398b74dedcca9c46fdc3b5ba3b38576407d93f313 |
| 15 | focus-15.yaml | 72e157e793b2cb3c1d88bec481663e1fdcb098e6b7cc5fe9ca9832d029dd21bc |
| 21 | focus-21.yaml | 8a72915e758c3f3931cce2e9d213d20a8d089ca62ab53ee899c381334faee723 |

A future profile-derived visual mode must bind an actual verified asset hash,
the selected hold segment and its loop offsets to a position-dependent visual
model. Account for the multiple channels, modulation components, ramps and
overlap; do not assign one frequency from a Focus number or extrapolate these
Farfield presets to MSS or user-imported audio. This prototype does not enable
that mode or add an audible overlay.

## Test build and acceptance

The Android rehearsal produces an unsigned ARM64 APK input under the separate
`org.ocfproject.ocf.labs` identity, with an explicitly empty private
signing directory. It does not publish or upload a package. A local debug
build, if made, is only for clean disposable test devices and is not an
upgrade for a prior Labs install. A user test upgrade must use the
established Labs signer and a fresh increasing Labs build code; the
synthetic rehearsal version is not a release candidate. Do not ask
existing users to uninstall a different-signer Labs build.

1. In Labs, start an ordinary synthetic or offline test track. Open **Now
   Playing → Visualizer** and acknowledge the existing first-use disclosure
   only if you want visuals. The default source is **Audio (default)**.
2. Open **Visual source** (sparkle button). Choose **Independent signal
   (silent, not Focus-linked)** and confirm playback and stereo levels do not
   change. Choose **Smooth flow (silent)** and check inline/full screen,
   pause/resume, background, rotation, Back and reduced motion.
3. Switch back to **Audio (default)**. Verify an original preset reacts again
   and existing pack rotation is unchanged. Check that closing Visualizer
   leaves audio playing as before.

The offscreen checks compare real Flutter pixels and inspect the mocked
renderer channel. They do not certify on-device frame timing or an audio
loopback measurement; a real renderer and output device are separate
acceptance gates. The no-publish CI job builds only Labs and does not touch
Google Play or GitHub Releases.
