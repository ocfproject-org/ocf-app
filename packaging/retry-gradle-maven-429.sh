#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Retry only the observed Maven Central transport throttle, not integrity failures.
set -euo pipefail
[[ $# -gt 0 ]] || exit 2
log=$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ocf-gradle-429.XXXXXXXX")
trap 'rm -f -- "$log"' EXIT
for attempt in 1 2 3 4; do
  set +e
  "$@" 2>&1 | tee "$log"
  result=("${PIPESTATUS[@]}")
  set -e
  (( result[1] == 0 )) || exit "${result[1]}"
  (( result[0] != 0 )) || exit 0
  if (( attempt == 4 )) ||
    ! grep -Ei "Could not (GET|HEAD) ['\"]https://repo\.maven\.apache\.org/maven2/[^'\"]+['\"].*Received status code 429" "$log" >/dev/null ||
    grep -Ei 'Error on ZipFile|unknown archive|zip END header|corrupt|checksum|verification failed|hash mismatch|compilation failed' "$log" >/dev/null; then
    exit "${result[0]}"
  fi
  echo "Maven Central HTTP 429: retrying the same pinned Gradle task (attempt $((attempt+1))/4)."
  # Give a shared hosted-runner IP time to recover. Keep the exact command,
  # official endpoint and integrity checks; stagger the two Android matrix jobs
  # without changing their artifact inputs. Total maximum sleep under 9 min.
  case "$attempt" in
    1) delay=60 ;;
    2) delay=150 ;;
    3) delay=240 ;;
  esac
  case "${FORMAT:-}" in
    aab|preview-x64) delay=$((delay+15)) ;;
  esac
  sleep "$delay"
done
