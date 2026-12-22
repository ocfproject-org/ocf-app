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
trap 'rm -rf -- "$work"' EXIT
dpkg-deb -x "$package" "$work/extracted"
mkdir -p "$work"/{home,config,data,cache,runtime}
chmod 700 "$work/runtime"
export HOME="$work/home" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_RUNTIME_DIR="$work/runtime"
printf '%s\n' 'pcm.!default { type null }' >"$work/asound.conf"
export ALSA_CONFIG_PATH="$work/asound.conf" PULSE_SERVER="unix:$work/no-pulse"
export LANG=en_US.UTF-8 LC_MESSAGES=en_US.UTF-8 GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1 NO_AT_BRIDGE=0 GTK_A11Y=always GTK_MODULES=atk-bridge
timeout 180 dbus-run-session -- xvfb-run -a -s '-screen 0 1440x1700x24' bash -e -c '
  /usr/bin/python3 -c "import pyatspi; pyatspi.Registry.getDesktop(0)"
  /usr/bin/python3 "$1" "$2" "$3"
' -- "$(realpath "$(dirname "$0")/linux-timeline-packaged-smoke.py")" "$work" "$work/extracted/usr/bin/ocf-preview" ||
  { cat "$work/app.log" >&2; exit 1; }
