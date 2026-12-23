#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Exact extracted DEB, synthetic private Pulse sink and accessible controls.
# Never install, sign, publish, or touch the host's real audio/configuration.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]]
[[ $# == 2 || $# == 3 ]]
[[ $2 =~ ^[a-f0-9]{64}$ ]]
mode=${3:-ui}
[[ $mode == ui || $mode == startup || $mode == startup-diagnostic ]]
package=$(realpath -e -- "$1")
printf '%s  %s\n' "$2" "$package" | sha256sum --check
[[ $(dpkg-deb -f "$package" Package) == ocf-preview ]]
[[ $(dpkg-deb -f "$package" Architecture) == amd64 ]]
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d "${RUNNER_TEMP:?}/ocf-visualizer-package.XXXXXX")
pulse_pid=
cleanup() {
    if [[ -n "$pulse_pid" ]]; then
        kill "$pulse_pid" 2>/dev/null || true
        wait "$pulse_pid" 2>/dev/null || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
dpkg-deb -x "$package" "$work/extracted"
app="$work/extracted/usr/bin/ocf-preview"
engine="$work/extracted/usr/lib/ocf-preview/lib/libocf_engine.so"
test -x "$app"
test -x "$work/extracted/usr/lib/ocf-preview/ocf_preview"
# Use the shipped safe-graphics launcher, including its Mesa EGL vendor choice.
if [[ $mode == ui && ${OCF_VISUALIZER_NO_MEASURED:-0} != 1 ]]; then
    bash "$here/../check-linux-measured-engine.sh" "$engine"
fi
mkdir -p "$work"/{home,config,data,cache,runtime,state}
chmod 700 "$work/runtime"
export HOME="$work/home" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_RUNTIME_DIR="$work/runtime" XDG_STATE_HOME="$work/state"
export PULSE_SERVER="unix:$work/pulse.sock" PULSE_SINK=ocf_fixture
pulseaudio --daemonize=no --exit-idle-time=-1 --use-pid-file=no --log-target=stderr -n \
    -L "module-native-protocol-unix socket=$work/pulse.sock" \
    -L "module-null-sink sink_name=ocf_fixture" >"$work/pulse.log" 2>&1 &
pulse_pid=$!
for attempt in {1..30}; do
    if [[ -S "$work/pulse.sock" ]] && pactl list short sinks | grep -q ocf_fixture; then
        break
    fi
    kill -0 "$pulse_pid" || { cat "$work/pulse.log" >&2; exit 1; }
    sleep .2
done
pactl list short sinks | grep ocf_fixture || { cat "$work/pulse.log" >&2; exit 1; }
export LANG=en_US.UTF-8 LC_MESSAGES=en_US.UTF-8 GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1 NO_AT_BRIDGE=0 GTK_A11Y=always GTK_MODULES=atk-bridge
unset LC_ALL LANGUAGE
# Exercise both deliberate download failure and normal first-use acquisition.
# Only the hosted positive route can use the normal network environment;
# the application's own checksum-verified, pinned public archives are used.
if [[ ${OCF_VISUALIZER_PACK_ONLINE:-0} != 1 ]]; then
    export https_proxy=http://127.0.0.1:9 http_proxy=http://127.0.0.1:9 no_proxy=''
    export HTTPS_PROXY="$https_proxy" HTTP_PROXY="$http_proxy" NO_PROXY=''
fi
timeout 180 dbus-run-session -- xvfb-run -a -s '-screen 0 1440x1700x24' bash -e -c '
    # Witness native analysis in a separate process. Its miniaudio/GLib
    # state cannot affect the fresh AT-SPI observer or app child.
    if [[ $5 == ui ]]; then
        /usr/bin/python3 "$1" native "$2" "$3" "$4"
    fi
    /usr/bin/python3 -c "import pyatspi; pyatspi.Registry.getDesktop(0)"
    /usr/bin/python3 "$1" "$5" "$2" "$3" "$4"
' -- "$here/linux-visualizer-packaged-smoke.py" "$work" "$app" "$engine" "$mode" ||
    { cat "$work/app.log" "$work/pulse.log" >&2 2>/dev/null || true; exit 1; }
if [[ ${OCF_VISUALIZER_DEBUG:-0} == 1 ]]; then cat "$work/app.log"; fi
printf 'Exact Linux Visualizer package SHA256=%s\n' "$2"
