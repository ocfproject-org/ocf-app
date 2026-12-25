#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Run the historical analysis regressions without a Labs APK, renderer or signing.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ocf-measured-native.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
for case in spectrum feed worker_lifecycle; do
  g++ -std=c++17 -O2 -pthread -Wall -Wextra -Werror \
    "native/tests/labs_analysis_${case}_test.cpp" -o "$work/$case"
  timeout 30 "$work/$case"
done
cmake -S native -B "$work/native" -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DOCF_LABS_CONTINUOUS_ANALYSIS=ON -DCMAKE_CXX_FLAGS=-DOCF_TEST_PACED_NULL_AUDIO
cmake --build "$work/native" --target ocf_engine --parallel 2
g++ -std=c++17 -O2 -pthread -Wall -Wextra -Werror \
  -DOCF_LABS_CONTINUOUS_ANALYSIS -DOCF_TEST_PACED_NULL_AUDIO \
  native/tests/labs_analysis_engine_test.cpp -L"$work/native" -locf_engine \
  -Wl,-rpath,"$work/native" -o "$work/engine-test"
python3 - "$work/stereo.wav" <<'PY_FIXTURE'
import math, struct, sys, wave
rate = 48000
with wave.open(sys.argv[1], "wb") as wav:
    wav.setparams((2, 2, rate, 0, "NONE", "not compressed"))
    for second in range(24):
        wav.writeframes(b"".join(struct.pack("<hh",
            round(16000 * math.sin(math.tau * 201 * i / rate)),
            round(8000 * math.sin(math.tau * 205 * i / rate)))
            for i in range(second * rate, (second + 1) * rate)))
PY_FIXTURE
ulimit -c 0
timeout 45 "$work/engine-test" "$work/stereo.wav"
