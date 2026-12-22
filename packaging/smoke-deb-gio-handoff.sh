#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]] || exit 1
work=$(realpath -e -- "${1:?scratch dir}")
old=$(realpath -e -- "${2:?installed A}")
new=$(realpath -e -- "${3:?fixture B}")
if dpkg-query -W -f='${db:Status-Status}' ocf-preview 2>/dev/null | grep -qx installed; then
  echo 'Expected a clean ephemeral runner.' >&2; exit 1
fi
uid=$(id -u)
export XDG_RUNTIME_DIR="/run/user/$uid"
sudo install -d -m 700 -o "$uid" "$XDG_RUNTIME_DIR"
cert=/usr/local/share/ca-certificates/ocf-ci-fixture.crt
cleanup() {
  [[ -z ${proxy:-} ]] || kill "$proxy" 2>/dev/null || true
  sudo rm -f -- "$cert"
  sudo update-ca-certificates --fresh >/dev/null
}
trap cleanup EXIT
# Scope trust and the feed to this disposable runner; no verification switches.
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=OCF-CI-Local-Root \
  -keyout "$work/root.key" -out "$work/root.crt" >/dev/null 2>&1
openssl req -newkey rsa:2048 -nodes -subj /CN=OCF-CI-Local-Fixture \
  -keyout "$work/leaf.key" -out "$work/leaf.csr" >/dev/null 2>&1
printf '%s\n' 'subjectAltName=DNS:api.github.com,DNS:github.com,DNS:release-assets.githubusercontent.com' \
  'extendedKeyUsage=serverAuth' > "$work/leaf.ext"
openssl x509 -req -in "$work/leaf.csr" -CA "$work/root.crt" -CAkey "$work/root.key" \
  -CAcreateserial -out "$work/leaf.crt" -days 1 -extfile "$work/leaf.ext"
sudo install -m 644 "$work/root.crt" "$cert"
sudo update-ca-certificates
python3 packaging/test/linux_update_fixture_proxy.py "$work" "$new" >"$work/proxy.log" 2>&1 &
proxy=$!
for attempt in {1..20}; do
  [[ -s "$work/port" ]] && break
  sleep .2
done
# Check the local server's verified CONNECT/TLS path before testing the app.
curl --fail --silent --show-error --noproxy "" --proxy "http://127.0.0.1:$(cat "$work/port")" \
  --cacert "$work/root.crt" \
  "https://api.github.com/repos/ocfproject-org/ocf-app/releases?per_page=5&page=1" > "$work/feed.json"
python3 -c 'import json, sys; assert json.load(open(sys.argv[1]))[0]["tag_name"] == "v0.1.0-alpha.900002"' "$work/feed.json"
: > "$work/requests"
# CI runner sets up A as an operator. The app and harmless handler run non-root.
sudo apt-get install -y -- "$old"
[[ $(dpkg-query -W -f='${Version}' ocf-preview) == 0.1.0~alpha.900001-1 ]]
export HOME="$work/home" XDG_CONFIG_HOME="$work/home/config" XDG_DATA_HOME="$work/home/data" XDG_CACHE_HOME="$work/home/cache"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME/applications" "$XDG_CACHE_HOME"
printf '#!/usr/bin/env bash\nwork=%q\n' "$work" > "$work/record-deb"
cat >> "$work/record-deb" <<'RECORD'
set -euo pipefail
[[ $(id -u) != 0 && $# == 1 && -f $1 ]]
{ printf '%s\n' "$1"; sha256sum "$1" | cut -d' ' -f1; } > "$work/handler.partial"
mv "$work/handler.partial" "$work/handler.log"
RECORD
chmod 700 "$work/record-deb"
cat > "$XDG_DATA_HOME/applications/ocf-ci-deb-witness.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=OCF CI Debian handoff witness (does not install)
Exec="$work/record-deb" %f
MimeType=application/vnd.debian.binary-package;application/x-deb;
NoDisplay=true
DESKTOP
for mime in application/vnd.debian.binary-package application/x-deb; do
  gio mime "$mime" ocf-ci-deb-witness.desktop
  gio mime "$mime" | grep 'Default application.*ocf-ci-deb-witness.desktop'
done
export https_proxy="http://127.0.0.1:$(cat "$work/port")" HTTPS_PROXY="http://127.0.0.1:$(cat "$work/port")"
unset LC_ALL LANGUAGE
export NO_PROXY='' no_proxy='' LANG=en_US.UTF-8 LC_MESSAGES=en_US.UTF-8
export GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1 NO_AT_BRIDGE=0 GTK_A11Y=always GTK_MODULES=atk-bridge
staged="$XDG_RUNTIME_DIR/ocf-github-deb-update/ocf-preview_0.1.0-alpha.900002_linux_amd64.deb"
rehearse() {
  local handler=$1
  : > "$work/requests"
  timeout 240 dbus-run-session -- xvfb-run -a -s '-screen 0 1440x1100x24' bash -c '
    set -euo pipefail
    /usr/bin/python3 -c "import pyatspi; pyatspi.Registry.getDesktop(0)"
    if [[ $3 == witness ]]; then
      gio info -a standard::content-type,standard::fast-content-type "$5"
      gio open "$5"
      for i in {1..40}; do
        [[ -s "$1/handler.log" ]] && break
        sleep .25
      done
      [[ -s "$1/handler.log" ]]
      grep -Fx "$5" "$1/handler.log"
      mv "$1/handler.log" "$1/gio-preflight.log"
    fi
    /usr/bin/ocf-preview --safe-graphics > "$1/app-$3.log" 2>&1 &
    child=$!
    trap "kill \"$child\" 2>/dev/null || true; wait \"$child\" 2>/dev/null || true" EXIT
    /usr/bin/python3 "$2" "$1" "$3" "$4" "$(stat -c %s "$5")"
  ' -- "$work" "$(realpath packaging/test/linux_update_fixture_ui.py)" "$handler" "$staged" "$new" || {
    find "${staged%/*}" -maxdepth 1 -printf '%f %s bytes\n' >&2 || true
    if [[ -f "$staged" ]]; then
      sha256sum -- "$staged" "$new" >&2
      dpkg-deb --show "$staged" >&2 || true
    fi
    cat "$work/app-$handler.log" "$work/proxy.log" >&2; return 1;
  }
  cmp -- "$new" "$staged"
  [[ $(dpkg-query -W -f='${Version}' ocf-preview) == 0.1.0~alpha.900001-1 ]]
}
rehearse witness
mapfile -t witness < "$work/handler.log"
[[ ${witness[0]} == "$staged" && ${witness[1]} == "$(sha256sum "$new" | cut -d' ' -f1)" ]]
echo 'Verified: installed OCF About check and consent; private TLS feed passed existing verification; real GIO passed exact DEB to its registered witness.'

# Restart the real installed app with the same synthetic profile and runtime.
# The immutable B bytes and session reservation must survive that boundary.
mv "$work/handler.log" "$work/initial-handler.log"
rehearse restart
cmp -- "$work/initial-handler.log" "$work/handler.log"

# Witness exited and the first private app session ended. Remove only fixture
# staging we just verified, then register the distro's unmodified GUI handler.
rm -- "$staged" "${staged%/*}/verified.json" "${staged%/*}/reserved"
grep -Eq '^Exec=(/usr/bin/)?gdebi-gtk %f$' /usr/share/applications/gdebi.desktop
for mime in application/vnd.debian.binary-package application/x-deb; do
  gio mime "$mime" gdebi.desktop
  gio mime "$mime" | grep 'Default application.*gdebi.desktop'
done
rehearse gdebi
echo 'Verified: the same installed OCF flow opened exact B in real Ubuntu GDebi without elevation.'
echo 'No GDebi Install click, interactive authorization, upgrade, or Pop!_OS/COSMIC GUI proof.'
