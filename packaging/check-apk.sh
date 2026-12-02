#!/usr/bin/env bash
set -euo pipefail
apk=${1:?usage: check-apk.sh APK BUILD_TOOLS_DIR EXPECTED_CERT_SHA256}
tools=${2:?missing Android build-tools directory}
cert=${3:?missing test identity fingerprint}
"$tools/apksigner" verify --verbose --print-certs "$apk" | tee /dev/stderr | grep -F "certificate SHA-256 digest: $cert" >/dev/null
"$tools/zipalign" -c -P 16 4 "$apk"
"$tools/aapt2" dump badging "$apk" | grep -E '^package:|^native-code:|^uses-permission:'
test "$("$tools/aapt2" dump badging "$apk" | grep '^native-code:')" = "native-code: 'arm64-v8a'"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
unzip -q "$apk" 'lib/*' -d "$temp"
for lib in "$temp"/lib/arm64-v8a/*.so; do
  printf '%s: ' "${lib##*/}"
  readelf -h "$lib" | grep 'AArch64'
  readelf -W -l "$lib" | awk '$1=="LOAD" { print $NF; if ($NF!="0x4000" && $NF!="0x10000") bad=1; n++ } END {exit (!n || bad)}'
done
