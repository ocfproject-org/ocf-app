#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
[[ $# == 2 && $2 =~ ^[0-9a-f]{64}$ ]]
stage=$(realpath -e -- "$1")
cert=$2
product="$stage/product-source"
[[ -d "$product" && ! -L "$product" ]]
: "${BUNDLETOOL_JAR:?Pinned bundletool JAR required}"
: "${ANDROID_HOME:?Pinned Android SDK required}"
mapfile -t inputs < <(find "$stage" -maxdepth 1 -type f -name '*_unsigned.aab')
[[ ${#inputs[@]} == 1 ]]
signed="$stage/signed.aab"
[[ -f "$signed" && ! -L "$signed" ]]
java packaging/play/VerifyPlayJar.java "$signed" "$cert"
java -jar "$BUNDLETOOL_JAR" validate "--bundle=$signed"
java -jar "$BUNDLETOOL_JAR" dump manifest "--bundle=$signed" > "$stage/manifest.xml"
java -jar "$BUNDLETOOL_JAR" dump resources "--bundle=$signed" > "$stage/native-resources.txt"
java -jar "$BUNDLETOOL_JAR" dump config "--bundle=$signed" > "$stage/bundle-config.json"
python3 "$product/packaging/check-android-installer-manifest.py" --channel play "$stage/manifest.xml"
python3 "$product/packaging/check-android-notification-resources.py" "$product" aab "$stage/native-resources.txt" "$stage/bundle-config.json"
digest=$(python3 packaging/play/verify_bundle.py "${inputs[0]}" "$signed" "$stage/manifest.xml" "$stage/candidate.json")
[[ $digest =~ ^[0-9a-f]{64}$ ]]
code=$(python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["build"])' "$stage/candidate.json")
selected=$(python3 packaging/android_release_abi.py --repo "$product" --candidate "$stage/candidate.json" --scope play-alpha)
split_args=()
if [[ "$selected" == armv7-arm64-x64 ]]; then split_args+=(--include-armv7); fi
bash "$product/packaging/check-play-bundle-splits.sh" "$signed" "$code" "$digest" "${split_args[@]}"
printf '%s\n' "$digest" > "$stage/signed-sha256.txt"
