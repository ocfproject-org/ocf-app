#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-.m1-local/flac-encoder-build}
cmake -S native -B "$out" -DCMAKE_BUILD_TYPE=Release
cmake --build "$out" --parallel 4
python3 native/tests/timeline_flac_test.py "$out/libocf_engine.so"

python3 native/tests/timeline_end_fade_flac_test.py "$out/libocf_engine.so"
