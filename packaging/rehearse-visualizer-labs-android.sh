#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Invoke in a disposable source checkout: never builds the Preview/Play app.
set -euo pipefail
: "${ANDROID_HOME:?}" "${FLUTTER_SDK:?}" "${GRADLE_BIN:?}"
[[ $# == 1 || $# == 4 || $# == 5 ]]
[[ ! -e $1 ]]
out=$(realpath -m "$1")
mode=debug
task=Debug
version=0.1.0-alpha.990031
build=992031
flags=()
stage_flags=()
if [[ $# == 5 ]]; then
  [[ $5 == --measured ]]
  stage_flags=(--measured-labs)
fi
if [[ $# -ge 4 ]]; then
  [[ $2 == --unsigned && $4 =~ ^[1-9][0-9]{0,8}$ ]]
  if [[ $3 =~ ^0[.]1[.]0-labs[.]([1-9][0-9]{0,6})$ ]]; then
    [[ $4 == "$((5000 + 10#${BASH_REMATCH[1]}))" ]]
  else
    [[ $3 == 0.1.0-alpha.990031 && $4 == 992031 ]]
  fi
  mode=release
  task=Release
  version=$3
  build=$4
  flags=(-Pocf-labs-unsigned=true)
fi
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
export OCF_ANDROID_SIGNING_DIR="$scratch/empty-signing" ANDROID_USER_HOME="$scratch/android-user"
mkdir -p "$OCF_ANDROID_SIGNING_DIR" "$ANDROID_USER_HOME"
unset OCF_PROJECTM_NOTICES OCF_ANDROID_DIRECT_GITHUB_INSTALL
SOURCE_DATE_EPOCH=$(git show -s --format=%ct HEAD)
export SOURCE_DATE_EPOCH
bash packaging/stage-android-projectm.sh "$scratch/labs-abi" arm64 --fetch "${stage_flags[@]}"
export OCF_LABS_NATIVE_LIBS="$scratch/labs-abi/libs"
test "$(git -C "$FLUTTER_SDK" rev-parse HEAD)" = ae9b586f34a8443573f82ef57c3bf914a908cbf7
"$FLUTTER_SDK/bin/flutter" pub get --enforce-lockfile
printf 'flutter.sdk=%s\nsdk.dir=%s\nflutter.buildMode=%s\nflutter.versionName=%s\nflutter.versionCode=%s\n' "$FLUTTER_SDK" "$ANDROID_HOME" "$mode" "$version" "$build" > android/local.properties
encode() { printf '%s' "$1" | base64 -w0; }
defines="$(encode OCF_PRIVATE_LABS=true),$(encode OCF_LABS_ORIGINAL_MOTION=true),$(encode OCF_EXPERIMENTAL_VISUAL_SOURCES=true)"
if [[ ${#stage_flags[@]} -ne 0 ]]; then
  defines+=",$(encode OCF_LABS_MEASURED_ANALYSIS=true)"
fi
(cd android && "$GRADLE_BIN" --no-daemon --no-build-cache -Pdisable-abi-filtering=true -Ptarget-platform=android-arm64 "-Pdart-defines=$defines" "${flags[@]}" ":app:assemble$task")
apk="build/app/outputs/flutter-apk/app-$mode.apk"
tools="$ANDROID_HOME/build-tools/36.0.0"
"$tools/aapt2" dump badging "$apk" > "$scratch/apk.badging"
grep -F "package: name='org.ocfproject.ocf.labs' versionCode='$build' versionName='$version'" "$scratch/apk.badging"
grep -Fx "native-code: 'arm64-v8a'" "$scratch/apk.badging"
if grep -q REQUEST_INSTALL_PACKAGES "$scratch/apk.badging"; then
  echo "The separate Labs APK must not have updater permission" >&2
  exit 1
fi
unzip -Z1 "$apk" > "$scratch/files"
grep -Fx 'lib/arm64-v8a/libocf_engine.so' "$scratch/files"
if [[ $mode == release ]]; then
  unzip -tq "$apk"
  if "$tools/apksigner" verify "$apk"; then
    echo "Signing inputs must not contain an Android signature" >&2
    exit 1
  fi
else
  "$tools/apksigner" verify "$apk"
fi
cp -- "$apk" "$out"
sha256sum "$out"
