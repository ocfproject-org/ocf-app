#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Offline device-spec check. Never install or distribute the throwaway-signed APKs.
set -euo pipefail
if [[ $# -lt 3 || ! $2 =~ ^[1-9][0-9]{0,8}$ || ! $3 =~ ^[0-9a-f]{64}$ ]]; then
  echo 'Usage: check-play-bundle-splits.sh BUNDLE.aab VERSION_CODE SHA256 [--include-armv7] [--sources-sdk-receipt RECEIPT]' >&2
  exit 2
fi
bundle=$(realpath -e -- "$1")
version_code=$2
sha256=$3
abis=(arm64-v8a x86_64)
include_armv7=false
shift 3
sources_receipt_args=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --include-armv7) [[ $include_armv7 == false ]]; include_armv7=true; abis=(armeabi-v7a arm64-v8a x86_64); shift;;
    --sources-sdk-receipt) [[ $# -ge 2 && ${#sources_receipt_args[@]} == 0 ]]; sources_receipt_args=(--sources-sdk-receipt "$(realpath -e -- "$2")"); shift 2;;
    *) exit 2;;
  esac
done
[[ ${#sources_receipt_args[@]} == 0 || $include_armv7 == true ]]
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
bundletool_version=$("${command[@]}" version)
printf 'bundletool: %s\n' "$bundletool_version"
[[ $bundletool_version == 1.18.3 ]] || { echo 'Expected bundletool 1.18.3.' >&2; exit 1; }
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

build_for() {
  local abi=$1 sdk=$2 case_id="api$2-$1"
  local spec="$scratch/$case_id.json"
  printf '{"supportedAbis":["%s"],"supportedLocales":["en-US"],"screenDensity":420,"sdkVersion":%s}\n' "$abi" "$sdk" >"$spec"
  "${command[@]}" build-apks "--bundle=$bundle" "--output=$scratch/$case_id.apks" \
    "--device-spec=$spec" "--ks=$scratch/test.p12" --ks-key-alias=ocf-disposable \
    "--ks-pass=pass:$test_password" "--key-pass=pass:$test_password" "--aapt2=$tools/aapt2"
}

for sdk in 24 36; do
  for abi in "${abis[@]}"; do
    case_id="api$sdk-$abi"
    printf 'Checking %s\n' "$case_id"
    build_for "$abi" "$sdk"
    "${command[@]}" extract-apks "--apks=$scratch/$case_id.apks" \
      "--output-dir=$scratch/$case_id" "--device-spec=$scratch/$case_id.json"
    mapfile -d '' -t apks < <(find "$scratch/$case_id" -type f -name '*.apk' -print0 | sort -z)
    armv7_check=()
    if [[ $abi == armeabi-v7a ]]; then armv7_check=(--play-armv7-rehearsal); fi
    python3 "$scripts/check-android-delivery.py" "${armv7_check[@]}" "${sources_receipt_args[@]}" --build-tools "$tools" \
      --package org.ocfproject.ocf --version-code "$version_code" --cert-sha256 "$cert" \
      --abi "$abi" "${apks[@]}"
  done
done

expect_incompatible() {
  local abi=$1 sdk=$2 expected=$3
  local error="$scratch/api$sdk-$abi.log"
  if build_for "$abi" "$sdk" >"$error" 2>&1; then
    printf 'Unexpectedly accepted API %s with ABI %s.\n' "$sdk" "$abi" >&2
    return 1
  fi
  if ! grep -Fq -- "IncompatibleDeviceException: $expected" "$error"; then
    cat "$error" >&2
    printf 'Unexpected error for API %s with ABI %s.\n' "$sdk" "$abi" >&2
    return 1
  fi
  printf 'Expected rejection: API %s with ABI %s.\n' "$sdk" "$abi"
}

expect_incompatible arm64-v8a 23 'SDK version (23) of the device is not supported.'
if [[ $include_armv7 == true ]]; then
  expect_incompatible armeabi-v7a 23 'SDK version (23) of the device is not supported.'
  printf 'Synthetic API 24 and 36 split sets passed for all three ABIs; API 23 correctly rejected. No install, Play delivery, or release key tested.\n'
else
  expect_incompatible armeabi-v7a 24 "The app doesn't support ABI architectures of the device."
  printf 'Synthetic API 24 and 36 split sets passed; API 23 and ARMv7 correctly rejected. No install, Play delivery, or release key tested.\n'
fi
