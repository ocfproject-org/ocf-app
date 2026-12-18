#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Branch-scoped dependency-only experiment; no signed inputs or retained outputs.
set -euo pipefail

if [[ ${1-} == provision ]]; then
  set -euo pipefail
  sdk="$RUNNER_TEMP/flutter"
  git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$sdk"
  test "$(git -C "$sdk" rev-parse HEAD)" = "$FLUTTER_REVISION"
  export JAVA_HOME="$JAVA_HOME_21_X64"
  export PATH="$JAVA_HOME/bin:$PATH"
  android_sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
  test -d "$android_sdk/cmdline-tools"
  sdkmanager="$android_sdk/cmdline-tools/latest/bin/sdkmanager"
  if [[ ! -x "$sdkmanager" ]]; then
    sdkmanager=$(find "$android_sdk/cmdline-tools" -mindepth 3 -maxdepth 3 -type f -path '*/bin/sdkmanager' | sort -V | tail -1)
  fi
  test -x "$sdkmanager"
  "$sdkmanager" --sdk_root="$android_sdk" --install 'platforms;android-36' 'build-tools;36.0.0' 'ndk;27.1.12297006' 'cmake;3.22.1'
  # The public repository deliberately does not track a wrapper JAR.
  properties=android/gradle/wrapper/gradle-wrapper.properties
  grep -Fx 'distributionUrl=https\://services.gradle.org/distributions/gradle-9.5.0-all.zip' "$properties"
  digest=$(sed -n 's/^distributionSha256Sum=//p' "$properties")
  [[ "$digest" =~ ^[a-f0-9]{64}$ ]]
  zip="$RUNNER_TEMP/gradle-9.5.0-all.zip"
  curl --proto '=https' --proto-redir '=https' --fail --silent --show-error --location --retry 2 \
    https://services.gradle.org/distributions/gradle-9.5.0-all.zip --output "$zip"
  printf '%s  %s\n' "$digest" "$zip" | sha256sum -c -
  unzip -q "$zip" -d "$RUNNER_TEMP/ocf-gradle"
  gradle="$RUNNER_TEMP/ocf-gradle/gradle-9.5.0/bin/gradle"
  test -x "$gradle"
  {
    echo "ANDROID_HOME=$android_sdk"
    echo "FLUTTER_SDK=$sdk"
    echo "JAVA_HOME=$JAVA_HOME"
    echo "GRADLE_BIN=$gradle"
    echo "GRADLE_USER_HOME=$RUNNER_TEMP/ocf-gradle-home"
    echo "PUB_CACHE=$RUNNER_TEMP/ocf-pub-cache"
  } >> "$GITHUB_ENV"
  echo "$JAVA_HOME/bin" >> "$GITHUB_PATH"
  "$sdk/bin/flutter" precache --android
  exit 0
fi

[[ "$GRADLE_USER_HOME" == "$RUNNER_TEMP/ocf-gradle-home" ]]
[[ "$PUB_CACHE" == "$RUNNER_TEMP/ocf-pub-cache" ]]
unset OCF_ANDROID_SIGNING_DIR
export SOURCE_DATE_EPOCH
SOURCE_DATE_EPOCH=$(git show -s --format=%ct HEAD)
d=$(mktemp -d "$RUNNER_TEMP/ocf-unsigned-rehearsal.XXXXXX")
trap 'rm -rf -- "$d"' EXIT

build() {
  local format=$1 mode=$2 tree="$d/$1"
  local -a apk_flags=() aab_flags=()
  if [[ "$mode" == online ]]; then apk_flags=(--online); else aab_flags=(--offline); fi
  mkdir "$tree"
  git archive HEAD | tar -xf - -C "$tree"
  case "$format" in
    apk) bash packaging/fdroid/build-unsigned.sh "$tree" 0.0.0-rehearsal 1 "${apk_flags[@]}" ;;
    aab) bash packaging/rehearse-play-aab.sh "$tree" "${aab_flags[@]}" ;;
    *) return 2 ;;
  esac
}

case "${1-}" in
  warm)
    test ! -e "$GRADLE_USER_HOME/caches/modules-2"
    test ! -e "$PUB_CACHE/hosted"
    build apk online
    build aab online
    test -d "$GRADLE_USER_HOME/caches/modules-2/files-2.1"
    test -d "$PUB_CACHE/hosted"
    test -d "$PUB_CACHE/hosted-hashes"
    find "$GRADLE_USER_HOME/caches/modules-2" -type f \( -name '*.lock' -o -name gc.properties \) -delete
    ;;
  verify)
    test -d "$GRADLE_USER_HOME/caches/modules-2/files-2.1"
    test -d "$PUB_CACHE/hosted"
    test ! -e "$GRADLE_USER_HOME/caches/build-cache-1"
    build "${2-}" offline
    ;;
  *) exit 2 ;;
esac
