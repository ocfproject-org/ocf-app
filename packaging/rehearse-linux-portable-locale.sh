#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Only the reviewed GitHub-hosted runner flow may install this synthetic package.
set -euo pipefail
umask 077
[[ $# == 6 ]] || { echo 'usage: rehearse-linux-portable-locale.sh RUNTIME_SHA ARCHIVE ARCHIVE_SHA PLAN PLAN_SHA ORDINARY_CHECKOUT' >&2; exit 2; }
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted && ${RUNNER_OS:-} == Linux &&
   ${GITHUB_REPOSITORY:-} == ocfproject-org/ocf-app ]]
[[ ${GITHUB_EVENT_NAME:-} == workflow_dispatch ||
   ( ${GITHUB_EVENT_NAME:-} == pull_request &&
     ${GITHUB_HEAD_REF:-} == qa/linux-portable-post-title-rehearsal &&
     ${GITHUB_BASE_REF:-} == build/linux-portable-locale-launcher ) ]]
[[ $(dpkg --print-architecture) == amd64 ]]
grep -Fqx 'VERSION_ID="24.04"' /etc/os-release
[[ ! $(dpkg-query -W -f='${db:Status-Status}' ocf-preview 2>/dev/null || true) ]] ||
  { echo 'Refusing to replace any pre-existing package' >&2; exit 1; }
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
opt() { realpath -e -- "$1"; }
runtime=$1 archive=$(opt "$2") archive_sha=$3 plan=$(opt "$4") plan_sha=$5 ordinary=$(opt "$6")
[[ $runtime =~ ^[a-f0-9]{40}$ && $archive_sha =~ ^[a-f0-9]{64}$ && $plan_sha =~ ^[a-f0-9]{64}$ ]]
scratch=$(mktemp -d "${RUNNER_TEMP:?}/ocf-linux-portable.XXXXXXXX")
installed=no
runtime_root=""
cleanup() {
  local status=$?
  if [[ "$installed" == yes ]]; then sudo -n dpkg --purge ocf-preview >/dev/null || status=1; fi
  rm -rf -- "$scratch" || status=1
  if [[ -n "$runtime_root" ]]; then rm -rf -- "$runtime_root" || status=1; fi
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir -- "$scratch"/{staging,extracted,profiles}
python3 "$root/packaging/prepare-linux-portable-rehearsal.py" \
  --runtime-sha "$runtime" --staged-archive "$archive" --archive-sha256 "$archive_sha" \
  --plan "$plan" --plan-sha256 "$plan_sha" --ordinary "$ordinary" --stage "$scratch/staging" \
  --policy "$root" | tee "$scratch/staged.json"
version=$(jq -er .version "$scratch/staged.json")
receipt=$(jq -er .receipt_sha256 "$scratch/staged.json")
[[ $version =~ ^0\.1\.0-alpha\.([1-9][0-9]{0,8})$ ]]
build=${BASH_REMATCH[1]}
export SOURCE_DATE_EPOCH=$(git -C "$ordinary" show -s --format=%ct "$runtime")
build_date=$(date -u -d "@$SOURCE_DATE_EPOCH" +%F)
deb_version="0.1.0~alpha.$build-1"
cd -- "$scratch/staging"
flutter pub get --enforce-lockfile
cmp -- pubspec.lock "$ordinary/pubspec.lock"
package="$scratch/ocf-preview_${version}_linux_amd64.deb"
# Root ownership in the DEB must not preserve the enclosing 077 scratch
# umask in the bundle. Keep the parent private; use ordinary release modes
# for payload generation, then verify launch as the unprivileged runner.
(
  umask 022
  flutter build linux --release --no-pub \
    --dart-define=OCF_HOSTED_PORTABLE_LOCALE_TRACE=true \
    --dart-define="OCF_PORTABLE_LOCALE_RECEIPT_SHA256=$receipt" \
    --dart-define="OCF_PORTABLE_LOCALE_APP_COMMIT=$runtime" \
    --dart-define="OCF_PORTABLE_LOCALE_VERSION=$version" \
    --dart-define="OCF_APP_VERSION=$version" --dart-define="OCF_APP_BUILD=$build" \
    --dart-define="OCF_APP_BUILD_DATE_UTC=$build_date"
  bash "$root/packaging/build-deb.sh" build/linux/x64/release/bundle "$deb_version" "$package"
)
test "$(dpkg-deb -f "$package" Package)" = ocf-preview
test "$(dpkg-deb -f "$package" Version)" = "$deb_version"
test "$(dpkg-deb -f "$package" Architecture)" = amd64
dpkg-deb --ctrl-tarfile "$package" | tar -tf - | tee "$scratch/control-files"
if grep -Eq '(^|/)(preinst|postinst|prerm|postrm|config|triggers)$' "$scratch/control-files"; then
  echo 'Unexpected maintainer scripts; refusing to install.' >&2
  exit 1
fi
dpkg-deb -x "$package" "$scratch/extracted"
relative=usr/lib/ocf-preview/data/flutter_assets
export PYTHONPATH="$root/packaging"
cat >"$scratch/check-assets.py" <<'PY'
import sys
from pathlib import Path
from portable_locale_admission import RECEIPT, candidate_receipt, confined_file, read_plan, verify_assets
plan_path, plan_sha, assets = sys.argv[1:]
plan = read_plan(Path(plan_path), plan_sha)
verify_assets(plan, Path(assets))
if confined_file(Path(assets), RECEIPT).read_bytes() != candidate_receipt(plan, plan_sha):
    raise SystemExit("Package receipt differs from the verified staged input")
PY
python3 "$scratch/check-assets.py" "$plan" "$plan_sha" "$scratch/extracted/$relative"
installed=yes
sudo -n dpkg -i "$package"
test "$(dpkg-query -W -f='${db:Status-Status}' ocf-preview)" = installed
test "$(dpkg-query -W -f='${Version}' ocf-preview)" = "$deb_version"
cmp -- "$scratch/extracted/usr/bin/ocf-preview" /usr/bin/ocf-preview
cmp -- "$scratch/extracted/usr/lib/ocf-preview/ocf_preview" /usr/lib/ocf-preview/ocf_preview
python3 "$scratch/check-assets.py" "$plan" "$plan_sha" "/$relative"
printf '%s\n' 'pcm.!default { type null }' >"$scratch/asound.conf"
for tag in en es pt-BR; do
    case "$tag" in en) lang=en_US.utf8;; es) lang=es_MX.utf8;; pt-BR) lang=pt_BR.utf8;; esac
    profile="$scratch/profiles/$tag"
    mkdir -p -- "$profile"/{home,data,config,cache,runtime}
    chmod 700 "$profile/runtime"
    timeout 45 dbus-run-session -- xvfb-run -a env -u LD_LIBRARY_PATH -u LANGUAGE -u LC_ALL \
      LANG="$lang" LC_MESSAGES="$lang" HOME="$profile/home" \
      XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache" \
      XDG_RUNTIME_DIR="$profile/runtime" ALSA_CONFIG_PATH="$scratch/asound.conf" \
      PULSE_SERVER="unix:$scratch/no-pulse" NO_AT_BRIDGE=0 GTK_A11Y=always GTK_MODULES=atk-bridge \
      bash -e -c '
        # Set up the private accessibility bus before GTK registers the app.
        /usr/bin/python3 -c "import pyatspi; pyatspi.Registry.getDesktop(0)"
        /usr/bin/ocf-preview --safe-graphics >"$1" 2>&1 & pid=$!
        trap "kill $pid 2>/dev/null || true" EXIT
        if /usr/bin/python3 "$2" "$3"; then
          grep -E "^Portable Linux (preferred locale tags|receipt admitted|canonical catalogs admitted|catalog phase):" "$1"
        else
          printf "Installed smoke failed in %s (clean synthetic profile).\n" "$3" >&2
          if kill -0 "$pid" 2>/dev/null; then printf "App process is running.\n" >&2; fi
          tail -n 30 -- "$1" >&2
          exit 1
        fi
      ' _ "$profile/output.log" "$root/packaging/linux-portable-installed-smoke.py" "$tag"
done
# Scope this initial offline route extension to the pinned no-deploy PR.
if [[ ${GITHUB_EVENT_NAME:-} == pull_request && ${GITHUB_HEAD_REF:-} == qa/linux-portable-post-title-rehearsal ]]; then
  runtime_root=$(mktemp -d /tmp/ocf-offline-xdg.XXXXXX)
  for tag in en es pt-BR; do
    case "$tag" in en) lang=en_US.utf8;; es) lang=es_MX.utf8;; pt-BR) lang=pt_BR.utf8;; esac
    profile="$scratch/profiles/offline-$tag"
    mkdir -p -- "$profile"/{home,data,config,cache} "$runtime_root/$tag"
    cache="$profile/data/ocf-preview/catalog-cache"
    mkdir -p -- "$cache"
    for asset in catalog.json documentation-index.json; do
      cp -- "/$relative/assets/catalog/$asset" "$cache/$asset"
      cmp -- "/$relative/assets/catalog/$asset" "$cache/$asset"
    done
    # Create a fresh network namespace, then drop root before OCF/GUI.
    sudo -n unshare --net bash -e -c '
      export OCF_RUNNER_NETNS="$7"
      exec runuser -u "$1" --preserve-environment -- timeout 65         dbus-run-session -- xvfb-run -a env -u LD_LIBRARY_PATH -u LANGUAGE -u LC_ALL         LANG="$2" LC_MESSAGES="$2" HOME="$3/home" XDG_DATA_HOME="$3/data"         XDG_CONFIG_HOME="$3/config" XDG_CACHE_HOME="$3/cache" XDG_RUNTIME_DIR="$8"         ALSA_CONFIG_PATH="$4" PULSE_SERVER="unix:$3/no-pulse"         NO_AT_BRIDGE=0 GTK_A11Y=always GTK_MODULES=atk-bridge         bash -e -c '"'"'
          /usr/bin/python3 -c "import pyatspi; pyatspi.Registry.getDesktop(0)"
          /usr/bin/ocf-preview --safe-graphics >"$1" 2>&1 & pid=$!
          trap "kill $pid 2>/dev/null || true" EXIT
          if ! /usr/bin/python3 "$2" "$3" "$pid"; then tail -n 30 -- "$1" >&2; exit 1; fi
        '"'"' _ "$3/output.log" "$5" "$6"
    ' _ "$(id -un)" "$lang" "$profile" "$scratch/asound.conf" \
      "$root/packaging/linux-portable-offline-prep.py" "$tag" "$(readlink /proc/self/ns/net)" "$runtime_root/$tag"
  done
fi
printf 'Linux rehearsal only: runtime=%s installer_sha256=%s receipt_sha256=%s; installed Home/Settings EN/ES/PT-BR checked. Not full #248 acceptance.\n' \
  "$runtime" "$(sha256sum "$package" | cut -d' ' -f1)" "$receipt"
