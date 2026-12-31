# Visual sources: regular release and development history

The regular marked Android Preview, matching Play signing inputs and pinned-renderer
Linux Preview packages now include all five Visual source choices: Audio (default),
Independent signal, Focus profile reference, Measured stereo and Smooth flow.
They are not Labs-only. Windows and Apple do not gain a renderer from this policy.
The [ordinary release capability policy](../ORDINARY_RELEASE_CAPABILITIES.md)
describes exact package admission. Builds without the explicitly enabled renderer
and analysis capabilities retain their original functionality.

Audio remains the default; the first-use disclosure, original MilkDrop preset
motion and preset rotation are unchanged. None of these sources alters audible
playback. Smooth flow uses its own animation rather than a MilkDrop preset.

- **Independent signal** disables the passive audio tap and sends a small
  synthetic frame only to the existing ProjectM analysis channel. This is
  not the Focus profile, it does not mute or change playback, and no generated
  PCM is added to the audio engine. Presets still have their own motion.
- **Smooth flow** pauses ProjectM and draws a low-contrast procedural flow
  using the visual playback clock, including untimed Quick Play. Backgrounding,
  hiding, pausing, reduced motion and closing stop its frame timer. It reuses
  inline/full-screen controls. Neither option claims a physiological benefit.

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
Farfield presets to MSS or user-imported audio. The current manual Focus
reference is not that phase-bound mode and does not add an audible overlay.

## Historical separate Labs test build and acceptance

The historical branch-only Android rehearsal produced an unsigned ARM64 APK input under the separate
`org.ocfproject.ocf.labs` identity, with an explicitly empty private
signing directory. It does not publish or upload a package. A local debug
build, if made, is only for clean disposable test devices and is not an
upgrade for a prior Labs install. A user test upgrade must use the
established Labs signer and a fresh increasing Labs build code; the
synthetic rehearsal version is not a release candidate. Do not ask
existing users to uninstall a different-signer Labs build.

1. On a supported regular or historical Labs build, start an ordinary synthetic or offline test track. Open **Now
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
acceptance gates. The historical separate Labs no-publish rehearsal remains in its branch
history.
The regular Android rehearsal below builds unsigned Preview and Play inputs
without touching Google Play or GitHub Releases. The ordinary pull-request
regression workflow also runs the existing native measured spectrum, feed,
worker lifecycle and paced-null engine tests without a Labs APK, as well as
focused marked Android widget tests and Linux capability checks. These
checks exercise synthetic stereo and mocked visual channels, not physical
audio or GPU output.

### What would be needed for a phase-linked mode

The exact canonical hold indices for Focus 10/11/12/15/21 are zero-based
`2/0/2/4/4`; each published bed declares a 12-second overlap. The released
manifest does not specify the source render offset of the first output
sample, the phase and seed of every synthesized component at the cut, or
the exact loop seam construction. The upstream YAML describes a session
timeline, not the phase of the emitted FLAC loop. An audible bed may also
be mixed with other audio, or replayed with an offset in a custom
timeline, so the player time alone cannot recover the source phase.

The next safe playback binding is a single managed Quick Play source whose
actual bytes match the approved FLAC digest. Library names, Focus levels,
MSS families and cached metadata alone do not prove that binding. Before
enabling a profile-derived source, verify the opened file once, obtain the
loop mapping from a public reproducible renderer or verified render receipt,
and verify that the engine clock corresponds to that loop. Fall back to the
clearly labeled independent signal when any part of that binding is absent.

## Manual Focus profile reference

The experimental source menu also offers **Focus profile reference (slow,
not phase-synced)**. Select the exact Farfield preset filename. Cancel keeps
the previous mode. The reference starts its own clock, pauses with
rendering, and does not use the currently playing asset's phase. The app
does not infer a preset from a recording, Focus number or MSS label.

The preset source is [Farfield at its pinned Apache-2.0 revision](https://github.com/txus/farfield/tree/019fb804f3b274359e13e8cc9ca3b8fcaf9701f3) ([license](https://github.com/txus/farfield/blob/019fb804f3b274359e13e8cc9ca3b8fcaf9701f3/LICENSE)). The table is an independently generated visual reference of numeric parameters, not audio or a copy of the synthesis implementation.

The bundled reference data is derived from the five published hold segments
and records each profile's preset digest, index, duration and distinct
modulation components. It includes measured-in-the-source pair-rate ramps,
tremolo rates, SAM rates and stereo noise-bed LFO rates where declared.
A mono carrier is not a beat. Group gains and depths become visual weights,
not an audible mix. Rate phases advance at 1/160 of canonical speed, with a
bounded control envelope sent only to ProjectM analysis. This is not a
literal brightness modulation, does not add a strobe, and does not remove
the existing warning about original presets' own motion.

Generate the table using
`python3 packaging/generate-visual-focus-reference.py DIRECTORY`, where
`DIRECTORY` contains the official `focus-beds-0.3.0` manifest named
`manifest.json` and the five upstream preset YAML files. The generator
verifies the pinned upstream revision/hash and manifest-selected hold index.
Run the project's Dart formatter on the generated file.

The separate **measured** analysis-sidechain uses a rolling left/right sample
buffer and separate-channel analysis to report reliable candidate frequency
separations. Verification uses synthetic independent stereo tone pairs and
controls including mono, nearby competing carriers, fades, dropouts and
colored noise. Frequency separations are measured features, not proof of
modulation type, an intended profile, listener effect, or real acoustic
delivery. A one-frame FFT or summed stereo envelope cannot disambiguate
close carriers, route changes, imported audio, or multi-band SAM.

## Measured stereo (experimental)

The normal marked Android and Linux packaging enables the native renderer,
analysis and corresponding Dart UI together. Builds without the capability
flags do not expose this source. In a supported package, open **Now Playing →
Visualizer → Visual source → Measured stereo (experimental)** while playing
stereo audio. Allow the measurement window to fill. A single reliable candidate
is used automatically; multiple distinct reliable pairs offer explicit measured
layer selection. A selected pair shows carrier and difference information.
Silence, indistinct peaks, ambiguous matches or disappearance of the selected
layer use clearly labeled independent visual motion rather than an arbitrary
measurement. Choose another visual source when no reliable pair is available.

The detected difference controls only a gentle independent 12–20-second
ProjectM envelope; it is not reproduced as a beat, brightness flash,
audible signal, or playback phase. Existing MilkDrop presets retain their
own motion and the disclosure still applies. Pause, seek, hiding or
closing the visualizer discards any displayed result. This is an analysis
of synthetic-test-validated features in the engine's output, not proof of
which Focus profile or frequencies reached anyone's ears.

The historical separate ARM64 Labs rehearsal used the unsigned input with
`--unsigned 0.1.0-labs.9 5009 --measured`. Such an input requires the
established Labs signer for an in-place upgrade; do not use a debug build
as a replacement. Synthetic Dart widget and paced-null native verification
do not substitute for device rendering and audible checks.

## Regular Android unsigned build rehearsal

Stage the measured renderer for the matching ABI or both ABIs using
`packaging/stage-android-projectm.sh NEW_STAGE arm64-x64 --fetch --measured-regular`.
The helper verifies both exported analysis entry points in every staged
engine. With the pinned Flutter/Android/Gradle tools, invoke
`packaging/build-android-eyes-open-preview.sh CLEAN_SOURCE_DIR NEW_STAGE VERSION_NAME ALPHA_ORDINAL arm64-x64 --experimental-visual-sources`
for a regular unsigned Preview rehearsal, or
`packaging/rehearse-play-aab.sh CLEAN_SOURCE_DIR --experimental-visualizer-stage NEW_STAGE`
for a separate unsigned Play rehearsal. Use clean source directories and
the matching source date/revisions; do not reuse a Labs signing identity
for the Play app.

Both helpers verify the actual packaged native measured symbols and
matching ABI inventory. The existing consent, default Audio source and
original preset behavior remain unchanged. The strict no-publish intermediary
rehearsal remains separate. The [activated source-local release policy](../ORDINARY_RELEASE_CAPABILITIES.md)
enables these capabilities in ordinary marked candidates. Current release
evidence includes the actual Android Preview source menu, verified native
exports and Play-derived split checks. See the [README screenshots](../../README.md#screenshots)
and the [app test matrix](../APP_TEST_MATRIX.md). Alpha.278 and subsequent
verified packages exercise the visualizer on disposable Android runtime and
Linux test profiles, including untimed playback, pause/resume and measured
fallback. Physical-device rendering/audio and Play Store rollout remain
separate acceptance boundaries.

## Regular Linux unsigned build rehearsal

The Linux opt-in package uses the existing pinned-renderer build helper
with `OCF_LINUX_EXPERIMENTAL_VISUAL_SOURCES=1`. See
[Linux Visualizer](../LINUX_EYES_OPEN.md#visual-sources-and-local-rehearsal)
for the exact configuration and packaged acceptance scope. The current
ordinary marked Linux packages include these modes; older exact replays and
renderer-free diagnostics retain their original scope. This does not enable
them on Windows or Apple.
