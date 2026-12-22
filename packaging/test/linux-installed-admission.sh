#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Consume one already-built release DEB on a clean, disposable hosted runner.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]]
[[ $# == 4 ]]
package=$(realpath -e -- "$1")
expected_sha=$2 version=$3 mode=$4
[[ $expected_sha =~ ^[a-f0-9]{64}$ && $version =~ ^0\.1\.0-alpha\.[1-9][0-9]{0,8}$ ]]
[[ $mode == admission-marked || $mode == admission-unmarked ]]
[[ $(sha256sum "$package" | cut -d' ' -f1) == "$expected_sha" ]]
[[ $(dpkg-deb --field "$package" Package) == ocf-preview ]]
[[ $(dpkg-deb --field "$package" Version) == "${version/-/\~}-1" ]]
[[ $(dpkg-deb --field "$package" Architecture) == amd64 ]]
if dpkg-query -W -f='${db:Status-Status}' ocf-preview 2>/dev/null | grep -qx installed; then exit 1; fi
work=$(mktemp -d "${RUNNER_TEMP:?}/ocf-linux-admission.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{home,config,data,cache}
dpkg-deb --fsys-tarfile "$package" | tar -xOf - ./usr/lib/ocf-preview/ocf_preview >"$work/executable"
sudo -n apt-get install -y -- "$package"
cmp -- "$work/executable" /usr/lib/ocf-preview/ocf_preview
[[ $(dpkg-query -W -f='${Version}' ocf-preview) == "${version/-/\~}-1" ]]
export HOME="$work/home" XDG_CONFIG_HOME="$work/config" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache"
unset LC_ALL LANGUAGE
export LANG=en_US.UTF-8 LC_MESSAGES=en_US.UTF-8
export GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1 NO_AT_BRIDGE=0 GTK_A11Y=always GTK_MODULES=atk-bridge
# Observe accidental application HTTP without forwarding or contacting GitHub.
python3 - "$work" >"$work/proxy.log" 2>&1 <<'PY' &
import http.server
from pathlib import Path
import sys

work = Path(sys.argv[1])
class Deny(http.server.BaseHTTPRequestHandler):
    def reject(self):
        with (work / 'requests').open('a') as log:
            print(self.command, self.path, file=log)
        self.send_error(403)

    do_CONNECT = do_GET = reject

server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Deny)
(work / 'proxy-port').write_text(str(server.server_port))
server.serve_forever()
PY
proxy=$!
trap 'kill "$proxy" 2>/dev/null || true; rm -rf -- "$work"' EXIT
for i in {1..25}; do [[ -s "$work/proxy-port" ]] && break; sleep .2; done
port=$(cat "$work/proxy-port")
export https_proxy="http://127.0.0.1:$port" http_proxy="http://127.0.0.1:$port" no_proxy=''
timeout 100 dbus-run-session -- xvfb-run -a -s '-screen 0 1440x1100x24' bash -e -c '
  /usr/bin/python3 -c "import pyatspi; pyatspi.Registry.getDesktop(0)"
  /usr/bin/ocf-preview --safe-graphics >"$1/app.log" 2>&1 & pid=$!
  trap "kill $pid 2>/dev/null || true" EXIT
  /usr/bin/python3 "$2" "$1" "$3" "$4"
' -- "$work" "$(realpath "$(dirname "$0")/linux_update_fixture_ui.py")" "$mode" "$version" ||
  { cat "$work/app.log" "$work/proxy.log" >&2; exit 1; }
printf 'Installed Linux admission SHA256=%s version=%s mode=%s\n' "$expected_sha" "$version" "$mode"
