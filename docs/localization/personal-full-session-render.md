# Full personal-session render fixture

The ordinary test suite compiles `test/personal_spanish_render_test.dart` but
does not run the optional native render/replay without explicit opt-in. The
historical Spanish-only `OCF_TEST_FULL_SPANISH_PERSONAL_PACK` fixture and exact
legacy receipt remain supported; this is not the current regular locale
admission gate.

For the current Spanish, Brazilian Portuguese, French and Simplified Chinese complete Personal Function
tests, prepare the genuine paired ordinary Linux payload at the exact clean
checkout using the existing staging helper. This test uses a disposable source
fixture, not an activation or release. It passes the receipt through the
production regular resolver with committed pins and test-injected native
identity; it does **not** establish installed package identity or native receipt
delivery.

```sh
d=$(mktemp -d /tmp/ocf-personal-render.XXXXXXXX)
trap 'rm -rf -- "$d"' EXIT
bash packaging/stage-regular-locale-payload.sh "$(git rev-parse HEAD)" \
  github-linux-deb 0.1.0-alpha.900021 900021 "$d/payload"
```

Run only with the exact checkout's locally built native test library
(`libocf_engine.so` on `LD_LIBRARY_PATH`) and an already prepared isolated Pulse
fixture server. The test requires `PULSE_SERVER` to be a disposable socket
under `/tmp/ocf-*` (or the GitHub-hosted runner's fixture temporary directory),
`PULSE_SINK` to be `ocf_test` or `ocf_fixture`, exactly one null sink and no
other playback. Do not run against the user's Pulse server or actual library.

```sh
OCF_REGULAR_LOCALE_FIXTURES="$d/payload" \
OCF_TEST_REGULAR_PERSONAL_RENDER=1 \
  flutter test test/personal_spanish_render_test.dart
```

Each current-locale case resolves the full admitted locale, creates an
isolated managed library with copies of the existing synthetic
`assets/starter/stereo-reference.wav`, and accepts replacement takes.
English and sibling-locale opener takes remain distinct and never substitute
for the selected locale. The reopened timeline must use exactly the selected
locale's voice keys and both Focus bed keys, preserve source byte digests,
export a complete FLAC of the planned frame count, and reach completion on
native replay through the isolated sink. The test never records a real
microphone or reads personal profiles, and produces no published audio.
A skipped source fixture, or even an executed native synthetic fixture, is
not an installed-device or signed release acceptance result.


## Ordinary five-language full assembly route

`test/ordinary_personal_native_assembly_route_test.dart` additionally verifies
the ordinary app entry point for English, Spanish, Brazilian Portuguese, French and
Simplified Chinese, rather than assembling from a historical private registry or
translated strings alone. It stages the exact ordinary locale receipt and
verifies all English and localized asset hashes against the source-owned
pins. Each locale has the same 40 canonical accepted prompt identities and
15 authored blocks, 482 seconds with one-second synthetic placeholder takes.
It exercises the actual Settings selector, Personal Function guided source
prompt/recorder identity, Focus-bed choices, Review in timeline, named saved
session, reopen, playback/pause/resume/stop, independent complete stereo FLAC
decode and exported playback. Distinct synthetic L/R markers at each authored
speech window and silent-gap probes distinguish the active locale's exact
take identities; original English and all media byte hashes are unchanged.

Use the exact clean source and already staged ordinary payload above:

```sh
bash tool/verify-ordinary-personal-native-assembly.sh "$d/payload"
```

The helper builds the exact source with the explicitly paced-null test-only
audio backend (including its required test symbol), sets an owned temporary
profile, and refuses the real audio output or ordinary personal library.
It saves, independently decodes and replays each complete synthetic FLAC once;
there is no microphone capture, personal audio, translated recording,
external audio access, or claim of physical-device installation. Native
playback is exercised and the export is seeked to its end on the test engine;
it is not claimed that a 482-second recording was listened to in full.

## Historical draft reconciliation (source basis #431)

| Draft | Exact reviewed head | Status and distinct evidence |
|---|---|---|
| #204 | `4053eb550781219cdd409fc53c33b17dbea018c9` | Private ES/PT registry, projection and admission scaffolding; the ordinary production resolver and exact pinned locale staging now carry these content/identity checks, plus complete French. Do not restore the obsolete private app entry point. |
| #234 | `5b75e4e0253a63e155b0e27575f9c2646309d870` | Three-file follow-up repins the private locale harness to historical Alpha.238. Current ordinary route receipt/source and existing full prompt/locale tests are the replacement; historical source remains inspectable. |
| #236 | `84e5918d7da1d4678c14d8e4b7aaf0cff2dc4164` | Adds actual synthetic virtual capture, audition, accept/save, read and replay. Native callback and controlled accepted-take assembly tests cover encoding, persistence and replay separately but not this full capture-device journey. Preserve this distinct acceptance until it is exercised on the ordinary current route; never fall back to a real microphone. |
| #237 | `95c0c4c82959c883f40b21e4a19d649527da546c` | Historical hosted private-bundle launch plus #236 virtual capture. Current ordinary source and installed package rehearsals replace the old private selector/bundle, but current ordinary virtual microphone capture remains distinct. |
| #238 | `91f3147369c4d5884345c293fb275af88a97d20f` | Private ES/PT full-session harness expanded from old Spanish-only. Current regular resolver render fixture already supports ES/PT/FR; the ordinary four-language route above additionally tests EN and real user entry point plus independent decoded timing/stereo. Preserve the old Spanish entry point for its original exact receipt. |

This is lineage and acceptance reconciliation, not authority to close an
unmerged draft, change a release gate, approve a locale translation, or
publish a build.
