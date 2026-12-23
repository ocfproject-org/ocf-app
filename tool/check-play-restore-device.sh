#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Read-only package identity / memory metrics, plus explicitly staged synthetic files.
set -euo pipefail

usage() {
  printf '%s\n' "Usage: OCF_PLAY_RESTORE_DISPOSABLE_EMULATOR=1 $0 <emulator-N> <versionCode> <fixture-directory> [stage|sample]"
  exit 64
}

[[ $# -ge 3 && $# -le 4 ]] || usage
[[ "${OCF_PLAY_RESTORE_DISPOSABLE_EMULATOR:-}" == 1 ]] || usage
serial=$1
version=$2
fixture=$3
action=${4:-sample}
pkg=org.ocfproject.ocf
[[ $serial =~ ^emulator-[0-9]+$ && $version =~ ^[0-9]+$ ]] || usage
[[ $fixture =~ ^/tmp/ocf-play-restore\.[A-Za-z0-9]+$ && -d $fixture && ! -L $fixture ]] || usage
[[ $(realpath "$fixture") == "$fixture" ]] || usage
[[ $action == stage || $action == sample ]] || usage
ad=(adb -s "$serial")
[[ $("${ad[@]}" shell getprop ro.kernel.qemu | tr -d '\r') == 1 ]] || {
  echo 'Refusing a physical device or unverified emulator.' >&2
  exit 1
}
manifest="$fixture/manifest.json"
[[ -f $manifest && ! -L $manifest ]] || usage
python3 - "$fixture" <<'PY'
import hashlib
import json
import pathlib
import sys
root = pathlib.Path(sys.argv[1])
m = json.loads((root / "manifest.json").read_text())
if m.get("syntheticOnly") is not True or m.get("incomingTakes") != 43 or m.get("incomingMediaFiles") != 100:
    raise SystemExit("Not the generated acceptance fixture")
for name, key in (("synthetic-preview.ocfbackup", "incomingSha256"),
                  ("synthetic-existing.ocfbackup", "existingSha256")):
    path = root / name
    if not path.is_file() or path.is_symlink():
        raise SystemExit("Missing fixture")
    with path.open("rb") as file:
        digest = hashlib.file_digest(file, "sha256").hexdigest()
    if digest != m.get(key):
        raise SystemExit("Fixture digest mismatch")
PY

package=$("${ad[@]}" shell dumpsys package "$pkg" | tr -d '\r')
actual=$(printf '%s\n' "$package" | awk '/^[[:space:]]*versionCode=/ && !seen { sub(/^[[:space:]]*versionCode=/, ""); sub(/[^0-9].*$/, ""); print; seen=1 }')
[[ $actual == "$version" ]] || {
  echo "Expected Play package code $version; found ${actual:-none}." >&2
  exit 1
}
printf '%s\n' "$package" | awk '/versionName=/ && !seen { print; seen=1 }'
printf 'OS / app package: %s / %s %s\n' \
  "$("${ad[@]}" shell getprop ro.build.version.sdk | tr -d '\r')" "$pkg" "$actual"
"${ad[@]}" shell pm path "$pkg"

name=${fixture##*/}
destination="/sdcard/Download/$name"
if [[ $action == stage ]]; then
  # Refuse collision, never overwrite user data, and never clear app storage.
  "${ad[@]}" shell "test ! -e '$destination' && mkdir '$destination'"
  for file in synthetic-preview.ocfbackup synthetic-existing.ocfbackup; do
    "${ad[@]}" push "$fixture/$file" "$destination/$file"
    expected=$(sha256sum "$fixture/$file" | cut -d' ' -f1)
    actual=$("${ad[@]}" shell "toybox sha256sum '$destination/$file'" | tr -d '\r' | cut -d' ' -f1)
    [[ $actual == "$expected" ]] || { echo 'Device readback digest mismatch.' >&2; exit 1; }
  done
  printf 'Open the two fixtures through OCF Backup in %s.\n' "$destination"
else
  date -u +%FT%TZ
  "${ad[@]}" shell pidof "$pkg" || true
  "${ad[@]}" shell dumpsys meminfo "$pkg" | grep -E 'TOTAL PSS|TOTAL RSS|TOTAL:' || true
  # Only report package/activity state; never dump personal screen contents.
  "${ad[@]}" shell dumpsys activity activities | grep -E 'mResumedActivity|topResumedActivity' | head -3 || true
fi
