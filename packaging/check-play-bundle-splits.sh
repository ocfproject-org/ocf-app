#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Offline device-spec check. Never install or distribute the throwaway-signed APKs.
set -euo pipefail
if [[ $# != 3 || ! $2 =~ ^[1-9][0-9]{0,8}$ || ! $3 =~ ^[0-9a-f]{64}$ ]]; then
  echo 'Usage: check-play-bundle-splits.sh BUNDLE.aab VERSION_CODE SHA256' >&2
  exit 2
fi
bundle=$(realpath -e -- "$1")
version_code=$2
sha256=$3
scripts=$(cd -- "$(dirname -- "$0")" && pwd)
: "${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK}"
tools=$(realpath -e -- "$ANDROID_HOME/build-tools/36.0.0")
java=java
keytool=keytool
if [[ -n ${JAVA_HOME:-} ]]; then
  java=$JAVA_HOME/bin/java
  keytool=$JAVA_HOME/bin/keytool
fi
if [[ -n ${BUNDLETOOL_JAR:-} ]]; then
  command=("$java" -jar "$(realpath -e -- "$BUNDLETOOL_JAR")")
else
  : "${BUNDLETOOL_CLASSPATH:?Provide BUNDLETOOL_JAR or a complete BUNDLETOOL_CLASSPATH}"
  command=("$java" -cp "$BUNDLETOOL_CLASSPATH" com.android.tools.build.bundletool.BundleToolMain)
fi
printf '%s  %s\n' "$sha256" "$bundle" | sha256sum -c
printf 'bundletool: '
"${command[@]}" version
umask 077
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
# This is a password for a fresh, short-lived key used only in this test.
test_password=disposable
"$keytool" -genkeypair -storetype PKCS12 -keystore "$scratch/test.p12" \
  -storepass "$test_password" -keypass "$test_password" -alias ocf-disposable \
  -keyalg RSA -keysize 2048 -validity 2 -dname 'CN=OCF Disposable Split Test'
cert=$("$keytool" -exportcert -keystore "$scratch/test.p12" \
  -storepass "$test_password" -alias ocf-disposable | sha256sum | cut -d' ' -f1)
for abi in arm64-v8a x86_64; do
  spec="$scratch/$abi.json"
  printf '{"supportedAbis":["%s"],"supportedLocales":["en-US"],"screenDensity":420,"sdkVersion":36}\n' "$abi" >"$spec"
  "${command[@]}" build-apks "--bundle=$bundle" "--output=$scratch/$abi.apks" \
    "--device-spec=$spec" "--ks=$scratch/test.p12" --ks-key-alias=ocf-disposable \
    "--ks-pass=pass:$test_password" "--key-pass=pass:$test_password" "--aapt2=$tools/aapt2"
  "${command[@]}" extract-apks "--apks=$scratch/$abi.apks" \
    "--output-dir=$scratch/$abi" "--device-spec=$spec"
  mapfile -d '' -t apks < <(find "$scratch/$abi" -type f -name '*.apk' -print0 | sort -z)
  python3 "$scripts/check-android-delivery.py" --build-tools "$tools" \
    --package org.ocfproject.ocf --version-code "$version_code" --cert-sha256 "$cert" \
    --abi "$abi" "${apks[@]}"
done
printf 'Both synthetic API 36 split sets passed. No device, Play delivery or release key tested.\n'
