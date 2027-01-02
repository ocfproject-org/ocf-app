#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Classify exact proof markers, never manufacture positive runtime evidence.
# A context-unavailable (77) result remains nonzero even after SDK compile.
set -euo pipefail
[[ $# == 3 && $1 =~ ^(0|[1-9][0-9]{0,2})$ && -f $2 && ! -L $2 && ! -L $3 ]] || exit 2
(( $1 <= 255 )) || exit 2
status=$1 log=$2 summary=$3
control='NATIVE_FLOW_CONTROL_PASS separate material; no GPU or ProjectM'
compiled='NATIVE_FLOW_APPLE_SDK_COMPILE_PASS macOS/iOS/simulator; not app admission'
unavailable='NATIVE_FLOW_METAL_UNAVAILABLE runtime_verified=false reason=no-device'
sources='NATIVE_FLOW_METAL_SOURCE_MODE_PASS bounded synthetic input; not source detection'
pixels='NATIVE_FLOW_METAL_PIXELS_PASS offscreen native material only; not ProjectM'

# This classifier cannot turn a nonzero compiler, command or pixel-test
# failure into a pass. Never echo the contents of the proof log or env.
if [[ "$status" != 0 && "$status" != 77 ]]; then
  if [[ $(grep -Fxc "$control" "$log" || true) == 1 &&
        $(grep -Fxc "$compiled" "$log" || true) == 1 ]]; then
    printf '%s\n' 'Apple SDK compilation passed; native runtime proof failed; runtime_verified=false. No admission.' >> "$summary"
  else
    printf '%s\n' 'Apple SDK proof failed or incomplete; runtime_verified=false. No admission.' >> "$summary"
  fi
  exit "$status"
fi
if [[ $(grep -Fxc "$control" "$log" || true) != 1 ||
      $(grep -Fxc "$compiled" "$log" || true) != 1 ]]; then
  printf '%s\n' 'Incomplete or ambiguous compiler proof; runtime_verified=false. No admission.' >> "$summary"
  exit 1
fi
if [[ "$status" == 77 ]]; then
  if [[ $(grep -Fxc "$unavailable" "$log" || true) != 1 ]] ||
      grep -Fxq "$sources" "$log" || grep -Fxq "$pixels" "$log"; then
    printf '%s\n' 'Inconsistent native proof; runtime_verified=false. No admission.' >> "$summary"
    exit 1
  fi
  printf '%s\n' 'Apple SDK compilation passed; Metal device unavailable; runtime_verified=false. Runtime check intentionally non-green; no renderer or app admission.' >> "$summary"
  echo '::warning::Metal device unavailable; SDK compile only, no native runtime proof.'
  exit 77
fi
if [[ $(grep -Fxc "$sources" "$log" || true) != 1 ||
      $(grep -Fxc "$pixels" "$log" || true) != 1 ]] ||
      grep -Fxq "$unavailable" "$log"; then
  printf '%s\n' 'Missing or conflicting native pixel receipt; runtime_verified=false. No admission.' >> "$summary"
  exit 1
fi
grep -Fx "$sources" "$log"
grep -Fx "$pixels" "$log"
printf '%s\n' 'Apple SDK compilation and actual offscreen Native Flow pixel/motion proof passed on this runner only; not ProjectM, iOS runtime, physical app/device acceptance, source detection or product admission.' >> "$summary"
