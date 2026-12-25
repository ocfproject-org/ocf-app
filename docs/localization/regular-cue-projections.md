# Ordinary locale cue and reader provenance

The ordinary ES/PT-BR staging path uses the exact public source revisions in
`packaging/regular-locale-pins.json`. It now runs the original ordered Browse
projection from the pinned App producer against a disposable, detached Core
worktree at the pinned Core revision. Both generated 59-function/74-command
Browse assets must byte-match the reviewed App inputs before the final pinned
payload gate accepts them. No private preview code, audio, or locale activation
is used. The historical producer filename is only an identifier at its pinned
source revision.

The same staging path already invokes the pinned standalone Preparation
producer, which verifies the exact 52 narrated event identities/order against
English, three authorized shared-state opening and three closing substitutions,
no locale fallback, and both exact canonical site transcript SHA-256 digests.
It also verifies the committed Preparation projection bytes. Paragraph counts
are not event counts: translated resources may contain their own blank lines.

The ordinary source test independently verifies the committed Browse
identities/order, pins/metadata, Preparation transcript digests and ordered
six cue uses:

```sh
python3 -m unittest discover -s packaging/tests -p test_android_regular_cue_projections.py
```

The full upstream reproduction requires the genuine staging prerequisites
(Python/Core dependencies, Node.js and public pinned source retrieval). Run on
an exact clean checkout using an output path outside the repository:

```sh
d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT
bash packaging/stage-regular-locale-payload.sh "$(git rev-parse HEAD)" \
  github-linux-deb 0.1.0-alpha.900021 900021 "$d/payload"
OCF_REGULAR_LOCALE_FIXTURES="$d/payload" \
  flutter test test/regular_locale_admission_test.dart test/morning_locale_presentation_test.dart
```

Ordinary widget tests verify the actual Function reader displays its complete
synthetic script in authored event order. The opt-in stage test verifies every
one of the 59 script event sequences with the actual admitted paired bytes, and
opens the full localized Function reader for the actual staged ES/PT-BR
projection. Its native evidence callback is a source-fixture identity, not a
native installer receipt. No playback, rendering, microphone, or personal
profile is involved here. A skipped staged fixture or green ordinary test does
not establish upstream reproduction, actual installed route/device proof,
signing, or release readiness.
