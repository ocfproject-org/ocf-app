# Full personal-session render fixture

The ordinary test suite compiles `test/personal_spanish_render_test.dart` but
does not run the optional native render/replay without explicit opt-in. The
historical Spanish-only `OCF_TEST_FULL_SPANISH_PERSONAL_PACK` fixture and exact
legacy receipt remain supported; this is not the current regular locale
admission gate.

For the current Spanish and Brazilian Portuguese complete Personal Function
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
