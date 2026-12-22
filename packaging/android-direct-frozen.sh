#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Shared by the release train and the no-publish frozen-input rehearsal.
set -euo pipefail

case "${1:-}" in
  provision)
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
      echo "GRADLE_USER_HOME=$HOME/.gradle"
      echo "PUB_CACHE=$HOME/.pub-cache"
    } >> "$GITHUB_ENV"
    echo "$JAVA_HOME/bin" >> "$GITHUB_PATH"
    ;;
  build)
    version=${TAG#v}
    ordinal=${version##*.}
    [[ "$SOURCE" =~ ^[a-f0-9]{40}$ && "$TAG" =~ ^v0[.]1[.]0-alpha[.][1-9][0-9]{0,7}$ ]]
    [[ "$ABI" == arm64 || "$ABI" == x64 ]]
    test "$(git rev-parse HEAD)" = "$SOURCE"
    test "$(git rev-parse "refs/tags/$TAG")" = "$SOURCE"
    git merge-base --is-ancestor "$SOURCE" refs/remotes/origin/main
    test "$ordinal" = "${BUILD:-$ordinal}"
    temp=$(mktemp -d "$RUNNER_TEMP/ocf-frozen-android.XXXXXXXX")
    trap 'rm -rf -- "$temp"' EXIT
    mkdir "$temp/source" "$RUNNER_TEMP/unsigned"
    git archive "$SOURCE" | tar -xf - -C "$temp/source"
    cp "$RUNNER_TEMP/frozen/bundled-changelog.md" "$temp/source/CHANGELOG.md"
    SOURCE_DATE_EPOCH=$(git show -s --format=%ct "$SOURCE")
    export SOURCE_DATE_EPOCH
    bash packaging/stage-android-projectm.sh "$temp/native" "$ABI" --fetch
    bash packaging/build-android-eyes-open-preview.sh "$temp/source" "$temp/native" \
      "$version" "$ordinal" "$ABI" --github-direct-signing-input
    apk="$temp/source/build/app/outputs/flutter-apk/app-release.apk"
    unzip -p "$apk" assets/flutter_assets/CHANGELOG.md | cmp - "$RUNNER_TEMP/frozen/bundled-changelog.md"
    cp "$apk" "$RUNNER_TEMP/unsigned/ocf-preview_${version}_android_${ABI}.unsigned.apk"
    cp "$RUNNER_TEMP/frozen/"{bundled-changelog,release-notes}.md "$RUNNER_TEMP/unsigned/"
    cp "$temp/native/SHA256SUMS.txt" "$RUNNER_TEMP/unsigned/native-staging-SHA256SUMS.txt"
    printf 'source=%s\ntag=%s\nabi=%s\n' "$SOURCE" "$TAG" "$ABI" > "$RUNNER_TEMP/unsigned/source.txt"
    (cd "$RUNNER_TEMP/unsigned"; sha256sum -- *.apk *.md *.txt) > "$temp/SHA256SUMS"
    mv "$temp/SHA256SUMS" "$RUNNER_TEMP/unsigned/SHA256SUMS.txt"
    ;;
  *)
    echo "Usage: $0 provision|build" >&2
    exit 2
    ;;
esac
