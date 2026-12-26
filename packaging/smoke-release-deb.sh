#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Open the extracted package in an isolated display and profile, not the installed app.
set -euo pipefail
package=$(realpath -e -- "${1:?An existing Debian package is required}")
work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ocf-release-smoke.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
dpkg-deb -x "$package" "$work/extracted"
app="$work/extracted/usr/lib/ocf-preview/ocf_preview"
test -x "$app"
# Reminder-capable package must carry the exact native sender and original
# bundled gentle tones. Do not contact a desktop session during this check.
repo=$(cd "$(dirname "$0")/.." && pwd)
helper="$work/extracted/usr/lib/ocf-preview/ocf_reminder_helper"
test -f "$helper" && test ! -L "$helper" && test -x "$helper"
for tone in ocf_soft_chime ocf_soft_bell; do
  cmp "$repo/android/app/src/main/res/raw/$tone.wav" \
    "$work/extracted/usr/lib/ocf-preview/ocf-reminder-tones/$tone.wav"
done
status=0
"$helper" invalid-action device en wall 0 || status=$?
test "$status" -eq 2
mkdir -p "$work/profile/"{config,data,cache}
xvfb-run -a bash -c '
  set -euo pipefail
  export HOME="$1/profile" XDG_CONFIG_HOME="$1/profile/config" XDG_DATA_HOME="$1/profile/data" XDG_CACHE_HOME="$1/profile/cache"
  export GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1
  "$2" --enable-software-rendering >"$1/launch.log" 2>&1 &
  child=$!
  trap "kill \"$child\" 2>/dev/null || true; wait \"$child\" 2>/dev/null || true" EXIT
  for attempt in {1..25}; do
    if ! kill -0 "$child" 2>/dev/null; then break; fi
    if xwininfo -root -tree | grep -i "OCF Preview"; then exit 0; fi
    sleep 1
  done
  echo "Extracted OCF Preview did not show a window in its isolated profile." >&2
  exit 1
' -- "$work" "$app"
