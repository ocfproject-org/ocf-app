#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Exact actual Quick Play route with the test-only paced-null backend and
# synthetic non-musical constant stereo marker files. Never use system output.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
[[ $# == 1 && $(uname -s) == Linux ]]
native=$(realpath -e -- "$1")
test -f "$native/libocf_engine.so"
fixture=$(mktemp -d /tmp/ocf-quick-custom.XXXXXXXX)
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/data" "$fixture/config" "$fixture/runtime"
python3 - "$fixture" <<'PY'
import struct, sys, wave
from pathlib import Path
root = Path(sys.argv[1])
for name, (left, right) in {"primary": (.30, -.20), "background": (.10, .15)}.items():
    with wave.open(str(root / (name + ".wav")), "wb") as w:
        w.setparams((2, 2, 48000, 0, "NONE", ""))
        w.writeframes(struct.pack("<hh", round(left * 32768), round(right * 32768)) * (96000 if name == "primary" else 48000))
PY
printf invalid > "$fixture/invalid.wav"
for name in primary background; do
  flac --silent --force --output-name="$fixture/$name.flac" "$fixture/$name.wav"
done
export OCF_QUICK_CUSTOM_ROUTE=1 OCF_QUICK_CUSTOM_FIXTURES="$fixture"
export XDG_DATA_HOME="$fixture/data" XDG_CONFIG_HOME="$fixture/config" XDG_RUNTIME_DIR="$fixture/runtime"
export LD_LIBRARY_PATH="$native" FLUTTER_SUPPRESS_ANALYTICS=true
# Use the pinned SDK's real UI fonts in both hosted/capture modes; otherwise
# widget test's artificial Ahem metrics can hide lazy ListView children.
flutter_bin=$(realpath -e -- "$(command -v "${OCF_FLUTTER:-flutter}")")
export OCF_QUICK_CUSTOM_FONTS="${OCF_QUICK_CUSTOM_FONTS:-$(dirname "$flutter_bin")/cache/artifacts/material_fonts}"
test -f "$OCF_QUICK_CUSTOM_FONTS/Roboto-Regular.ttf"
test -f "$OCF_QUICK_CUSTOM_FONTS/MaterialIcons-Regular.otf"
"${OCF_FLUTTER:-flutter}" test --no-pub --concurrency=1 --reporter expanded test/quick_play_custom_background_native_route_test.dart
