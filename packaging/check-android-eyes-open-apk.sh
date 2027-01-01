#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Independently verify the exact unsigned OCF Preview APK before any signing.
set -euo pipefail
[[ $# == 5 || $# == 6 || ( $# == 7 && ${7-} == --experimental-visual-sources ) ]] || {
  echo "Usage: $0 APK RENDERER_STAGE VERSION_NAME PREVIEW_VERSION_CODE armv7|arm64|x64|arm64-x64 [preview|github-preview] [--experimental-visual-sources]" >&2
  exit 2
}
: "${ANDROID_HOME:?Set ANDROID_HOME to the prepared Android SDK}"
apk=$1
stage=$2
version=$3
build=$4
[[ $version =~ ^0\.1\.0-alpha\.[1-9][0-9]{0,8}$ && $build =~ ^[1-9][0-9]{0,9}$ ]]
[[ $build == "$((2000 + 10#${version##*.}))" ]]
case "$5" in
  armv7) abis=(armeabi-v7a) ;;
  arm64) abis=(arm64-v8a) ;;
  x64) abis=(x86_64) ;;
  arm64-x64) abis=(arm64-v8a x86_64) ;;
  *) exit 2 ;;
esac
tools="$ANDROID_HOME/build-tools/36.0.0"
readelf="$ANDROID_HOME/ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf"
badging=$("$tools/aapt2" dump badging "$apk")
first=${badging%%$'\n'*}
[[ $first == "package: name='org.ocfproject.ocf.preview' versionCode='$build' versionName='$version' "* ]]
grep -Ex "(minSdkVersion|sdkVersion):'24'" <<<"$badging"
grep -Fx "targetSdkVersion:'36'" <<<"$badging"
grep -Fx "application-label:'OCF Preview'" <<<"$badging"
channel=${6-preview}
manifest=
case "$channel" in
  preview)
    if grep -q 'android.permission.REQUEST_INSTALL_PACKAGES' <<<"$badging"; then
      echo 'Unexpected installer permission on Eyes Open Preview.' >&2
      exit 1
    fi
    ;;
  github-preview)
    [[ $5 == armv7 || $5 == arm64 || $5 == x64 ]]
    analyzer=${APKANALYZER:-"$ANDROID_HOME/cmdline-tools/latest/bin/apkanalyzer"}
    manifest=$(mktemp)
    trap 'rm -f -- "$manifest"' EXIT
    "$analyzer" manifest print "$apk" >"$manifest"
    python3 "$(dirname "$0")/check-android-installer-manifest.py" --channel github-preview "$manifest"
    ;;
  *) exit 2 ;;
esac
"$tools/zipalign" -c -P 16 4 "$apk"
if "$tools/apksigner" verify "$apk" >/dev/null 2>&1; then
  echo 'Unexpected signed APK.' >&2
  exit 1
fi

verify=$(mktemp -d "${TMPDIR:-/tmp}/ocf-eyes-open-apk.XXXXXXXX")
trap 'rm -rf -- "$verify"; if [[ -n $manifest ]]; then rm -f -- "$manifest"; fi' EXIT
python3 - "$apk" "$stage" "$verify" "${abis[@]}" <<'PY'
from pathlib import Path, PurePosixPath
from zipfile import ZipFile
import re
import sys

apk, stage, verify, *expected_abis = sys.argv[1:]
expected_libs = {
    "libapp.so", "libflutter.so", "libocf_engine.so", "libocf_labs_projectm.so",
    "libprojectM-4.so", "libc++_shared.so",
}
with ZipFile(apk) as z:
    names = z.namelist()
    assert len(names) == len(set(names)), "Duplicate package member"
    assert z.testzip() is None, "Corrupt package entry"
    assert not any(
        PurePosixPath(p).suffix.lower() in {".milk", ".zip", ".p12", ".jks", ".keystore", ".pem", ".ocfbackup"}
        or re.fullmatch(r"META-INF/[^/]+\.(SF|RSA|DSA|EC)", p, re.I)
        for p in names
    ), "Unexpected preset archive, private material or signature"
    prefix = "assets/ocf-eyes-open-notices/"
    notices = Path(stage) / prefix
    assert notices.is_dir()
    for notice in notices.iterdir():
        assert notice.is_file() and z.read(prefix + notice.name) == notice.read_bytes(), f"Notice mismatch {notice.name}"
    libs = {}
    for name in names:
        entry = re.fullmatch(r"lib/([^/]+)/(lib[-+._\w]+\.so)", name)
        if entry:
            abi, lib = entry.groups()
            libs.setdefault(abi, set()).add(lib)
            out = Path(verify, abi, lib)
            out.parent.mkdir(exist_ok=True)
            out.write_bytes(z.read(name))
    assert set(libs) == set(expected_abis), f"Unexpected ABI set: {set(libs)}"
    for abi in expected_abis:
        assert expected_libs <= libs[abi], f"{abi} missing {expected_libs - libs[abi]}"
PY
for abi in "${abis[@]}"; do
  machine=AArch64
  if [[ $abi == x86_64 ]]; then machine='Advanced Micro Devices X86-64'; elif [[ $abi == armeabi-v7a ]]; then machine=ARM; fi
  for library in "$verify/$abi/"*.so; do
    "$readelf" -hW "$library" | grep -Eq "Machine:[[:space:]]+$machine$"
    # ARMv7 is a distinct 4 KiB system ABI; all packaged 64-bit ELF checks
    # are unchanged. The staged OCF libraries independently retain 16 KiB
    # alignment and all APKs retain the 16 KiB ZIP alignment check above.
    armv7=0
    if [[ $abi == armeabi-v7a ]]; then armv7=1; fi
    "$readelf" -lW "$library" |
      awk -v armv7="$armv7" '$1=="LOAD" {n++; if ($NF !~ /^0x(4000|8000|10000|20000|40000|80000|100000|200000)$/ && !(armv7 && $NF ~ /^0x(1000|2000)$/)) bad=1} END {exit (!n || bad)}'
  done
  if [[ ${7-} == --experimental-visual-sources ]]; then
    bash "$(dirname "$0")/check-android-measured-engine.sh" "$verify/$abi/libocf_engine.so"
  fi
done
sha256sum "$apk"
