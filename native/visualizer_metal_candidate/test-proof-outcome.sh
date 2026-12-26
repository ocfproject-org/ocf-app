#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Synthetic log fixtures test the classifier only; not actual Metal receipts.
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
control='NATIVE_FLOW_CONTROL_PASS separate material; no GPU or ProjectM'
compiled='NATIVE_FLOW_APPLE_SDK_COMPILE_PASS macOS/iOS/simulator; not app admission'
unavailable='NATIVE_FLOW_METAL_UNAVAILABLE runtime_verified=false reason=no-device'
sources='NATIVE_FLOW_METAL_SOURCE_MODE_PASS bounded synthetic input; not source detection'
pixels='NATIVE_FLOW_METAL_PIXELS_PASS offscreen native material only; not ProjectM'
classify() {
  local observed=$1 expected=$2 rc
  shift 2
  printf '%s\n' "$@" > "$work/log"
  : > "$work/summary"
  set +e
  bash proof-outcome.sh "$observed" "$work/log" "$work/summary" >/dev/null
  rc=$?
  set -e
  [[ "$rc" == "$expected" ]]
  if [[ "$expected" == 0 ]]; then
    grep -Fq 'actual offscreen Native Flow pixel/motion proof passed on this runner only' "$work/summary"
  else
    grep -Fq 'runtime_verified=false' "$work/summary"
    if grep -Fq 'Native Flow pixel/motion proof passed' "$work/summary"; then exit 1; fi
  fi
}
classify 0 0 "$control" "$compiled" "$sources" "$pixels"
classify 77 77 "$control" "$compiled" "$unavailable"
classify 77 1 "$control" "$compiled" "$unavailable" "$pixels"
classify 0 1 "$control" "$compiled" "$sources" "$pixels" "$unavailable"
classify 0 1 "$control" "$compiled" "$pixels"
classify 0 1 "$control" "$sources" "$pixels"
classify 0 1 "$control" "$compiled" "$compiled" "$sources" "$pixels"
classify 0 1 "$control" "$compiled" "$sources" "$pixels" "$pixels"
classify 1 1 "$control" "$compiled"
classify 4 4 "$control" "$compiled" "$sources" "$pixels"
classify 77 1 "$control" "$compiled"
echo 'NATIVE_FLOW_OUTCOME_FIXTURES_PASS (synthetic markers only)'
