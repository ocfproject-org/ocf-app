#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
cd "$(dirname "$0")/../.."
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export XDG_STATE_HOME="$temp/state"
unset DISPLAY WAYLAND_DISPLAY
read -ra flags <<<"$(pkg-config --cflags --libs glib-2.0)"
"${CXX:-c++}" -std=c++14 -Wall -Wextra -Werror -pthread -Ilinux/runner \
  linux/tests/stall_monitor_test.cc linux/runner/stall_monitor.cc \
  "${flags[@]}" -o "$temp/test"
dir="$XDG_STATE_HOME/ocf-preview/diagnostics"
mkdir -p "$dir"
log="$dir/linux-stall-v1.log"
umask 077
"$temp/test" "$log" "$dir/consent-v1"
rm -f -- "$log"
printf "%s" "$(date +%s%3N)" > "$dir/consent-v1"
head -c 16500 /dev/zero > "$log"
"$temp/test" "$log"
test "$(stat -c %a "$log")" = 600
test "$(stat -c %s "$log")" -le 16384
test "$(grep -cE '^\+[0-9]+s linux-start$' "$log")" = 1
test "$(grep -cE '^\+[0-9]+s first-flutter-frame$' "$log")" = 1
test "$(grep -cE '^\+[0-9]+s first-pointer-press$' "$log")" = 1
test "$(grep -cE '^\+[0-9]+s gtk-stalled$' "$log")" = 1
test "$(grep -cE '^\+[0-9]+s gtk-recovered$' "$log")" = 1
test "$(grep -cE '^\+[0-9]+s dart-pulse-missing$' "$log")" = 1
grep -qE '^\+[0-9]+s linux-exit$' "$log"
! grep -avE '^\+[0-9]+s (linux-start|dart-responsive|first-flutter-frame|first-pointer-press|dart-pulse-missing|first-input-check-dart-pulse-missing|dart-pulse-recovered|gtk-stalled|gtk-recovered|linux-exit)$' "$log"
echo 'Linux native stall monitor: bounded file, GTK stall, Dart stall, and recoveries passed.'
