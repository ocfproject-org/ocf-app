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
# The installed rollback proof uses a private display, D-Bus session and
# runtime. Use the same isolation for the extracted package, never the host
# desktop's bus or runtime. Keep a separate exact extracted process witness.
mkdir -m700 -p "$work/profile/"{home,config,data,cache,runtime}
export HOME="$work/profile/home" XDG_CONFIG_HOME="$work/profile/config" XDG_DATA_HOME="$work/profile/data" XDG_CACHE_HOME="$work/profile/cache" XDG_RUNTIME_DIR="$work/profile/runtime"
export GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1
xvfb-run -a -s '-screen 0 1440x1000x24' dbus-run-session -- bash -c '
  set -euo pipefail
  "$2" --enable-software-rendering >"$1/launch.log" 2>&1 &
  child=$!
  trap "kill \"$child\" 2>/dev/null || true; wait \"$child\" 2>/dev/null || true" EXIT
  # Observe only one visible window with the exact title and process owner.
  # Match the bounded 60-second installed rollback launch policy.
  for attempt in {1..60}; do
    if ! kill -0 "$child" 2>/dev/null; then
      status=0; wait "$child" || status=$?
      echo "Extracted OCF Preview exited before window (status=$status)." >&2
      exit 1
    fi
    tree=$(xwininfo -root -tree)
    mapfile -t windows < <(printf "%s\n" "$tree" | sed -nE "s/^[[:space:]]*(0x[[:xdigit:]]+) \"OCF Preview\":.*/\\1/p")
    matched=0
    for window in "${windows[@]}"; do
      owner=$(xprop -id "$window" _NET_WM_PID 2>/dev/null) || continue
      [[ "$owner" == "_NET_WM_PID(CARDINAL) = $child" ]] || continue
      state=$(xwininfo -id "$window" -stats 2>/dev/null) || continue
      [[ "$state" == *"Map State: IsViewable"* ]] || continue
      matched=$((matched+1))
    done
    if [[ "$matched" -gt 1 ]]; then echo "Ambiguous owned extracted windows." >&2; exit 1; fi
    if [[ "$matched" == 1 ]] && kill -0 "$child" 2>/dev/null; then
      echo "Extracted OCF Preview: exact owned visible window observed."
      exit 0
    fi
    sleep 1
  done
  echo "Extracted OCF Preview did not show its own visible window in the isolated session." >&2
  exit 1
' -- "$work" "$app"
