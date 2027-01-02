#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Reuse one retained DEB. Never install it, change host audio, or publish.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]]
[[ $# == 2 && $2 =~ ^[a-f0-9]{64}$ ]]
package=$(realpath -e -- "$1")
printf '%s  %s\n' "$2" "$package" | sha256sum --check
[[ $(dpkg-deb -f "$package" Package) == ocf-preview ]]
[[ $(dpkg-deb -f "$package" Architecture) == amd64 ]]
work=$(mktemp -d "${RUNNER_TEMP:?}/ocf-timeline-package.XXXXXX")
pulse_pid=
cleanup() {
  if [[ -n "$pulse_pid" ]]; then
    kill "$pulse_pid" 2>/dev/null || true
    wait "$pulse_pid" 2>/dev/null || true
  fi
  rm -rf -- "$work"
}
trap cleanup EXIT
# Validate both installed test entry points before starting any device or app.
export PYTHONPYCACHEPREFIX="$work/pycache"
/usr/bin/python3 -m py_compile "$(realpath "$(dirname "$0")/linux-timeline-packaged-smoke.py")" \
  "$(realpath "$(dirname "$0")/../../native/tests/recording_gain_test.py")"
bash -n "$0"
# Callback-level proof complements the retained package's monitor capture:
# check complete master ramp, fade, terminal state and silence without
# depending on Pulse startup/queue timing.
native_tests=$(realpath "$(dirname "$0")/../../native/tests")
clang++ -std=c++17 -O2 -pthread "$native_tests/timeline_receipt_test.cpp" \
  -ldl -lm -o "$work/timeline-receipt-test"
timeout 20 "$work/timeline-receipt-test" "$work"
dpkg-deb -x "$package" "$work/extracted"
mkdir -p "$work"/{home,config,data,cache,runtime}
chmod 700 "$work/runtime"
export HOME="$work/home" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_RUNTIME_DIR="$work/runtime"
# The production miniaudio engine deliberately disables its null backend.
# Give the exact package a real Pulse protocol endpoint on a private socket.
# The synthetic sink has no physical output; no user session/config is used.
export PULSE_SERVER="unix:$work/pulse.sock" PULSE_SINK=ocf_fixture
# The CI synthetic monitor is a same-user private socket. PulseAudio's
# shared-buffer import accounting aborted in memblock_replace_import during
# multiple app/monitor clients (observed run 53189473629 related PR CI).
# Use documented socket-copy transport for the fixture only, not a product
# setting; native callback and actual monitor assertions remain unchanged.
mkdir -p "$XDG_CONFIG_HOME/pulse"
printf '%s\n' 'enable-shm = no' 'enable-memfd = no' 'autospawn = no' > "$XDG_CONFIG_HOME/pulse/client.conf"
printf '%s\n' 'enable-shm = no' 'enable-memfd = no' > "$XDG_CONFIG_HOME/pulse/daemon.conf"
export PULSE_CLIENTCONFIG="$XDG_CONFIG_HOME/pulse/client.conf"
pulseaudio --daemonize=no --exit-idle-time=-1 --use-pid-file=no --log-target=stderr --disable-shm=yes -n \
  -L "module-native-protocol-unix socket=$work/pulse.sock" \
  -L "module-null-sink sink_name=ocf_fixture rate=48000 format=s16le" >"$work/pulse.log" 2>&1 &
pulse_pid=$!
for attempt in {1..30}; do
  if [[ -S "$work/pulse.sock" ]] && pactl list short sinks | grep -q ocf_fixture; then
    break
  fi
  kill -0 "$pulse_pid" || { cat "$work/pulse.log" >&2; exit 1; }
  sleep .2
done
pactl list short sinks | grep ocf_fixture | grep -E "48000Hz|48000 Hz" || { cat "$work/pulse.log" >&2; exit 1; }
# Run all independent gates even if one fails, and report the original
# status at the end. The timeline comparator cannot hide the separate
# user's Quick Play A/B acceptance. No failed gate is downgraded.
result=0
if timeout 90 /usr/bin/python3 "$(realpath "$(dirname "$0")/../../native/tests/recording_gain_test.py")" \
  "$work/extracted/usr/lib/ocf-preview/lib/libocf_engine.so"; then
  echo 'Native recording gain acceptance: PASS'
else
  echo 'Native recording gain acceptance: FAIL' >&2
  result=1
fi
export LANG=en_US.UTF-8 LC_MESSAGES=en_US.UTF-8 GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1 NO_AT_BRIDGE=0 GTK_A11Y=always GTK_MODULES=atk-bridge
for mode in timeline ambience quick; do
  if timeout 180 dbus-run-session -- xvfb-run -a -s '-screen 0 1440x1700x24' bash -e -c '
    /usr/bin/python3 -c "import pyatspi; pyatspi.Registry.getDesktop(0)"
    /usr/bin/python3 "$1" "$2" "$3" "$4"
  ' -- "$(realpath "$(dirname "$0")/linux-timeline-packaged-smoke.py")" "$work" "$work/extracted/usr/bin/ocf-preview" "$mode"; then
    echo "Installed $mode acceptance: PASS"
  else
    echo "Installed $mode acceptance: FAIL" >&2
    cat "$work/app.log" "$work/pulse.log" >&2 || true
    result=1
  fi
done
exit "$result"
