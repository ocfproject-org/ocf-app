#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Linux, source-only verification. Do not invoke any package/sign/upload task.
set -euo pipefail
umask 077

if [[ $# != 3 ]]; then
  echo "Usage: $0 APP_GIT CORE_GIT AUDIO_GIT (local mirrors containing the exact pins)" >&2
  exit 2
fi
here="$(cd -- "$(dirname -- "$0")" && pwd -P)"
app_repo="$(realpath -- "$1")"
core_repo="$(realpath -- "$2")"
audio_repo="$(realpath -- "$3")"
python="${OCF_PYTHON:-python3}"
flutter="${OCF_FLUTTER:-flutter}"
export TMPDIR=/tmp FLUTTER_SUPPRESS_ANALYTICS=true
scratch="$(mktemp -d /tmp/ocf-locale-verification.XXXXXXXX)"
stage=""
feed_pid=""
cleanup() {
  if [[ -n "$feed_pid" ]]; then
    kill "$feed_pid" 2>/dev/null || true
    wait "$feed_pid" 2>/dev/null || true
  fi
  rm -rf -- "$scratch"
  if [[ -n "$stage" ]]; then rm -rf -- "$stage"; fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
readarray -t pins < <("$python" - "$here" <<'PY'
import json
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
app = json.loads((root / "private-locale-registry.json").read_bytes())
audio = json.loads((root / "practice_affirmation_preview_pin.json").read_bytes())
for pin in (app["app_revision"], app["core_revision"], audio["revision"],
            audio["negativeControlRevision"]):
    if not re.fullmatch(r"[0-9a-f]{40}", pin):
        raise ValueError("expected full source commit")
    print(pin)
PY
)
[[ ${#pins[@]} == 4 ]] || exit 2
verify_pin() { [[ "$(git -C "$1" rev-parse --verify "$2^{commit}")" == "$2" ]]; }
verify_pin "$app_repo" "${pins[0]}"
verify_pin "$core_repo" "${pins[1]}"
verify_pin "$audio_repo" "${pins[2]}"
verify_pin "$audio_repo" "${pins[3]}"
mkdir -- "$scratch"/{app,core,deliver,out,audio,practice}
git -C "$app_repo" archive "${pins[0]}" | tar -x -C "$scratch/app"
GIT_LFS_SKIP_SMUDGE=1 git -C "$core_repo" archive "${pins[1]}" | tar -x -C "$scratch/core"
# The ordinary pinned App must not include any provisional catalogs, even
# though the checked-in guide draft source itself is present in the repo.
if grep -Eq '^[[:space:]]*-[[:space:]]+assets/(personal/provisional|catalog/(function|preparation)-locales-draft|practice/(affirmations|morning-cues)-)' "$scratch/app/pubspec.yaml"; then
  echo "Provisional asset declared in ordinary App manifest." >&2
  exit 1
fi
cp -- "$scratch/app/assets/practice/morning-cues.json" "$scratch/morning-cues.json"
export PYTHONPATH="$scratch/core/scripts"
run_gate() {
  local label="$1"
  shift
  if ! "$@" >"$scratch/gate.log" 2>&1; then
    printf 'FAIL: %s (raw output suppressed; rerun in a private disposable workspace).\n' "$label" >&2
    return 1
  fi
  printf 'PASS: %s\n' "$label"
}
run_gate "exact Personal script projection" "$python" "$here/project-private-personal-receipts.py" "$scratch"
run_gate "exact Morning Cue projection" "$python" "$here/project-private-morning-receipts.py" "$scratch"
run_gate "exact standalone Preparation projection" "$python" "$here/project-private-preparation-receipts.py"
git -C "$audio_repo" show "${pins[2]}:site/assets/js/affirmations-data.js" >"$scratch/audio/canonical.js"
for locale in es pt-BR; do
  asset="docs/localization/affirmations-drafts/$locale.json"
  git -C "$audio_repo" show "${pins[2]}:$asset" >"$scratch/audio/$locale.json"
  git -C "$audio_repo" show "${pins[3]}:$asset" >"$scratch/audio/stale-$locale.json"
done
stage="$(mktemp -d /tmp/ocf-private-locale.XXXXXXXX)"
cp -a -- "$scratch/app/." "$stage/"
cp -a -- "$here/../assets/catalog/preparation-locales-draft" "$stage/assets/catalog/"
mkdir -p -- "$stage/localization"
cp -a -- "$here/../localization/browse-cue-drafts" "$stage/localization/"
for file in "$here"/{stage-private-locale-preview.py,private-locale-registry.json,private_*.dart.in}; do
  cp -- "$file" "$stage/tool/"
done
run_gate "exact affirmations and real stale negatives" bash "$stage/tool/verify_practice_affirmation_preview.sh" "$scratch/audio" "$scratch/practice"
run_gate "explicit draft staging" "$python" "$stage/tool/stage-private-locale-preview.py" --private-provisional "$stage" "$scratch/deliver" "$scratch/practice" "$scratch/out"
for file in assets/personal/en-US.json assets/practice/{affirmations,morning-cues}.json assets/catalog/{documentation-index,function-guides}.json; do
  cmp -- "$scratch/app/$file" "$stage/$file"
done
echo "PASS: canonical English content byte-for-byte; ordinary manifest excludes provisional asset declarations"
mkdir -- "$stage/private-locale-proof"
cp -- "$scratch/deliver/receipt.json" "$stage/private-locale-proof/receipt.json"
for file in "$here"/private_locale_*_test.dart.in; do
  cp -- "$file" "$stage/test/$(basename -- "${file%.in}")"
done
export XDG_DATA_HOME="$stage/xdg-data" XDG_CONFIG_HOME="$stage/xdg-config" XDG_RUNTIME_DIR="$stage/xdg-runtime"
mkdir -- "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_RUNTIME_DIR"
printf '%s\n' 'pcm.!default { type null }' >"$scratch/asound.conf"
export PULSE_SERVER="unix:$stage/no-pulse"
export ALSA_CONFIG_PATH="$scratch/asound.conf" LD_LIBRARY_PATH="$stage/native-test-build"
if [[ ${OCF_TEST_LOCALE_CAPTURE:-0} == 1 ]]; then
  [[ "$(uname -s)" == Linux ]]
  for source in personal_function_page.dart shared_voice_setup.dart; do
    cp -- "$here/../lib/$source" "$stage/lib/$source"
  done
  mkfifo "$scratch/synthetic.raw"
  cat >"$scratch/asound.conf" <<EOF
pcm.null { type null }
pcm.synthetic_mic {
 type file
 slave.pcm "null"
 file "/dev/null"
 infile "$scratch/synthetic.raw"
 format "raw"
}
pcm.!default {
 type asym
 playback.pcm "null"
 capture.pcm { type plug slave.pcm "synthetic_mic" }
}
EOF
  export PIPEWIRE_REMOTE="ocf-synthetic-$$" JACK_DEFAULT_SERVER="ocf-synthetic-$$" JACK_NO_START_SERVER=1
  "$python" "$here/feed-virtual-locale-capture.py" "$scratch/synthetic.raw" &
  feed_pid=$!
fi
cd -- "$stage"
run_gate "locked dependencies" "$flutter" pub get --enforce-lockfile
cmp -- "$scratch/app/pubspec.lock" pubspec.lock
run_gate "native engine configure" cmake -S native -B "$stage/native-test-build" -G Ninja -DCMAKE_BUILD_TYPE=Debug
run_gate "native engine compile" cmake --build "$stage/native-test-build" --target ocf_engine --parallel 3
run_gate "ordinary default and invalid locale controls" "$flutter" test --no-pub --reporter expanded test/private_locale_settings_test.dart --plain-name 'draft assets cannot change default or admit an incomplete edition'
run_gate "real Settings routes" "$flutter" test --no-pub --reporter expanded --dart-define=OCF_PRIVATE_PROVISIONAL_LOCALES=true test/private_locale_settings_test.dart --plain-name 'App Settings routes actual offline Personal Function assets, then unchanged English'
cp "$here/private_release_browse_test.dart.in" test/private_release_browse_test.dart
run_gate "real offline localized Browse and Prep" "$flutter" test --no-pub --reporter expanded --dart-define=OCF_PRIVATE_PROVISIONAL_LOCALES=true test/private_release_browse_test.dart
cp "$here/private_follow_device_test.dart.in" test/private_follow_device_test.dart
run_gate "admitted device language and explicit override" "$flutter" test --no-pub --reporter expanded test/private_follow_device_test.dart
run_gate "regional Morning Cue snapshots" "$flutter" test --no-pub --reporter expanded --dart-define=OCF_PRIVATE_PROVISIONAL_LOCALES=true test/private_locale_morning_test.dart
if [[ ${OCF_TEST_LINUX_LOCALE_BUNDLE:-0} == 1 ]]; then
  [[ ${OCF_TEST_LOCALE_CAPTURE:-0} == 1 ]] || { echo "Bundle smoke requires isolated virtual audio" >&2; exit 2; }
  run_gate "native Linux locale preview bundle" "$flutter" build linux --debug --no-pub --dart-define=OCF_PRIVATE_PROVISIONAL_LOCALES=true
  bin="$stage/build/linux/x64/debug/bundle/ocf_preview"
  test -x "$bin"
  file "$bin"
  set +e
  timeout 12 xvfb-run -a env -u LD_LIBRARY_PATH "$bin" >"$scratch/locale-bundle.log" 2>&1
  launch_exit=$?
  set -e
  if [[ "$launch_exit" != 124 ]] ||
      grep -Ei 'Exception|Failed to load|error while loading shared libraries' "$scratch/locale-bundle.log"; then
    echo "FAIL: isolated native Linux bundle did not run cleanly (exit $launch_exit)" >&2
    exit 1
  fi
  echo "PASS: uninstalled Linux bundle ran on an isolated virtual display"
fi
echo "Verification passed. No installer or public artifact was produced."
