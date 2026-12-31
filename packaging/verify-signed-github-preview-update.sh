#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Verify final signed bytes; print an update inventory without publishing it.
set -euo pipefail
[[ $# == 3 ]] || {
  echo "Usage: $0 v0.1.0-alpha.N VERIFIED_UNSIGNED_INPUT SIGNED_APK" >&2
  exit 2
}
: "${ANDROID_HOME:?Set ANDROID_HOME to the prepared Android SDK}"
tag=$1
[[ $tag =~ ^v0\.1\.0-alpha\.([1-9][0-9]{0,8})$ ]]
build=$((2000 + 10#${BASH_REMATCH[1]}))
receipt_mode=()
case "${3##*/}" in
  "ocf-preview_${tag#v}_android_arm64.apk"|"ocf-preview_${tag#v}_android_x64.apk") ;;
  "ocf-preview_${tag#v}_android_armv7.apk") receipt_mode=(--armv7-only) ;;
  *) echo 'Expected an exact single-ABI GitHub Preview release APK filename.' >&2; exit 2 ;;
esac
script=$(dirname "$0")
tools="$ANDROID_HOME/build-tools/36.0.0"
analyzer=${APKANALYZER:-"$ANDROID_HOME/cmdline-tools/latest/bin/apkanalyzer"}
manifest=$(mktemp)
trap 'rm -f -- "$manifest"' EXIT
"$analyzer" manifest print "$3" >"$manifest"
python3 "$script/check-android-installer-manifest.py" --channel github-preview "$manifest" >&2
"$tools/zipalign" -c -P 16 4 "$3"
# Signing may add private ZIP metadata and signature files, never app payload.
python3 - "$2" "$3" <<'PY'
import hashlib
import re
import sys
from zipfile import ZipFile

def contents(path):
    with ZipFile(path) as apk:
        names = apk.namelist()
        if len(names) != len(set(names)):
            raise SystemExit("Duplicate APK ZIP entries")
        return {
            name: hashlib.sha256(apk.read(name)).hexdigest()
            for name in names
            if not re.fullmatch(r"META-INF/(?:MANIFEST\.MF|[A-Z0-9_-]+\.(?:SF|RSA|DSA|EC))", name)
        }

if contents(sys.argv[1]) != contents(sys.argv[2]):
    raise SystemExit("Signed APK payload differs from the validated unsigned input")
PY
python3 "$script/android-update-receipt.py" "${receipt_mode[@]}" --tag "$tag" --build "$build" \
  --build-tools "$tools" \
  --cert-sha256 768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c \
  "$3"
