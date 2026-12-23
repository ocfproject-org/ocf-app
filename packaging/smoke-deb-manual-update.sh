#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Only for the dedicated, disposable GitHub-hosted Linux rehearsal runner.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]] ||
  { echo 'Refusing to install rehearsal packages outside the hosted runner.' >&2; exit 1; }
work=$(realpath -e -- "${1:?Missing isolated work directory}")
old=$(realpath -e -- "${2:?Missing old DEB}")
new=$(realpath -e -- "${3:?Missing new DEB}")
if dpkg-query -W -f='${db:Status-Status}' ocf-preview 2>/dev/null | grep -qx installed; then
  echo 'Expected an unused ephemeral runner, not an existing installation.' >&2
  exit 1
fi
for p in "$old" "$new"; do
  [[ $(dpkg-deb -f "$p" Package) == ocf-preview && $(dpkg-deb -f "$p" Architecture) == amd64 ]]
done
old_version=$(dpkg-deb -f "$old" Version)
new_version=$(dpkg-deb -f "$new" Version)
dpkg --compare-versions "$old_version" lt "$new_version"

# This is a runner-operator terminal action, not a command issued by OCF.
# The hosted runner has preauthorized sudo; interactive auth is not tested.
sudo -n apt-get install -y -- "$old"
test "$(dpkg-query -W -f='${Version}' ocf-preview)" = "$old_version"
mkdir -p "$work/manual-profile/"{config,data,cache}
printf 'Synthetic user-owned OCF upgrade fixture\n' > "$work/manual-profile/data/fixture.txt"
before=$(sha256sum "$work/manual-profile/data/fixture.txt")
sudo -n apt-get install -y -- "$new"
test "$(dpkg-query -W -f='${Version}' ocf-preview)" = "$new_version"
test "$before" = "$(sha256sum "$work/manual-profile/data/fixture.txt")"
xvfb-run -a bash -c '
  set -euo pipefail
  export HOME="$1" XDG_CONFIG_HOME="$1/config" XDG_DATA_HOME="$1/data" XDG_CACHE_HOME="$1/cache"
  export GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1
  /usr/bin/ocf-preview --enable-software-rendering > "$1/launch.log" 2>&1 &
  child=$!
  trap "kill \"$child\" 2>/dev/null || true; wait \"$child\" 2>/dev/null || true" EXIT
  for attempt in {1..25}; do
    if ! kill -0 "$child" 2>/dev/null; then break; fi
    if xwininfo -root -tree | grep -i "OCF Preview"; then exit 0; fi
    sleep 1
  done
  cat "$1/launch.log" >&2
  exit 1
' -- "$work/manual-profile"
test "$before" = "$(sha256sum "$work/manual-profile/data/fixture.txt")"
echo "Verified terminal package upgrade $old_version -> $new_version, installed launch, and unchanged synthetic user-owned file."
echo 'The GUI package handler and interactive authorization are not covered by this hosted test.'
