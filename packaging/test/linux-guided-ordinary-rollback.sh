#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Actual current installed guided candidate -> pinned public baseline -> same candidate.
set -euo pipefail
[[ $# == 4 ]]
source=$1 version=$2 package=$3 out=$4
python3 packaging/guided-desktop-ordinary-review.py scope --source "$source" --platform linux
[[ "$out" == "$RUNNER_TEMP/ocf-held-guided-package-linux/rollback-result.json" && ! -e "$out" ]]
old_version=0.1.0-alpha.380
old_sha=103f95616daaad811ef07c144f732f9060a877553e3ed3465baca2aa04fda011
[[ "$version" =~ ^0\.1\.0-alpha\.[1-9][0-9]*$ ]] && dpkg --compare-versions "${version/-/\~}-1" gt "${old_version/-/\~}-1"
work=$(mktemp -d "$RUNNER_TEMP/ocf-guided-rollback.XXXXXX"); trap 'rm -rf -- "$work"' EXIT
old="$work/baseline.deb"
curl -fL --retry 2 --max-time 200 "https://github.com/ocfproject-org/ocf-app/releases/download/v$old_version/ocf-preview_${old_version}_linux_amd64.deb" -o "$old"
printf '%s  %s\n' "$old_sha" "$old" | sha256sum -c -
for p in "$old" "$package"; do [[ $(dpkg-deb -f "$p" Package) == ocf-preview && $(dpkg-deb -f "$p" Architecture) == amd64 ]]; done
[[ $(dpkg-query -W -f='${Version}' ocf-preview) == "${version/-/\~}-1" ]]
new_sha=$(sha256sum "$package"|cut -d' ' -f1)
work_profile="$work/profile"; mkdir -m700 "$work_profile"; mkdir -m700 "$work_profile"/{home,data,cache,config,runtime}
printf 'Synthetic user-owned rollback fixture\n' > "$work_profile/data/fixture.txt"
before=$(sha256sum "$work_profile/data/fixture.txt")
verify_installed() {
  local p=$1 v=$2
  printf 'Rollback %s: installed version and executable bytes\n' "$v"
  [[ $(dpkg-query -W -f='${Version}' ocf-preview) == "${v/-/\~}-1" ]]
  dpkg-deb --fsys-tarfile "$p" | tar -xOf - ./usr/lib/ocf-preview/ocf_preview | cmp - /usr/lib/ocf-preview/ocf_preview
  [[ "$before" == "$(sha256sum "$work_profile/data/fixture.txt")" ]]
  printf 'Rollback %s: isolated native launch\n' "$v"
  # Match the successful installed candidate's private X11, D-Bus and offline
  # network environment; observe only this exact launched process's mapped UI.
  # Both versions share the same synthetic profile (including its runtime).
  xvfb-run -a -s '-screen 0 1440x1700x24' sudo -n --preserve-env=DISPLAY,XAUTHORITY \
    unshare --net --setuid "$(id -u)" --setgid "$(id -g)" -- /usr/bin/env \
    HOME="$work_profile/home" XDG_CONFIG_HOME="$work_profile/config" XDG_DATA_HOME="$work_profile/data" \
    XDG_CACHE_HOME="$work_profile/cache" XDG_RUNTIME_DIR="$work_profile/runtime" \
    LANG=en_US.UTF-8 LC_MESSAGES=en_US.UTF-8 GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1 \
    timeout 100 dbus-run-session -- /usr/bin/python3 "$PWD/packaging/test/linux-guided-rollback-window.py"
  [[ "$before" == "$(sha256sum "$work_profile/data/fixture.txt")" ]]
  printf 'Rollback %s: owned window and synthetic profile verified\n' "$v"
}
sudo -n apt-get install -y --allow-downgrades -- "$old"
verify_installed "$old" "$old_version"
sudo -n apt-get install -y -- "$package"
verify_installed "$package" "$version"
printf '{"schema":1,"source":"%s","version":"%s","package_sha256":"%s","baseline_version":"%s","baseline_sha256":"%s","actual_downgrade_verified":true,"actual_upgrade_verified":true,"synthetic_profile_unchanged":true}\n' "$source" "$version" "$new_sha" "$old_version" "$old_sha" > "$out"
