#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
: "${APPLE_EVIDENCE:?}" "${GITHUB_SHA:?}" "${GITHUB_STEP_SUMMARY:?}"
case "${1:-}" in
  package)
    : "${OCF_APP_VERSION:?}" "${OCF_APPLE_NATIVE_VERSION:?}" "${OCF_APP_BUILD:?}"
    mkdir -p "$APPLE_EVIDENCE"
    packages=("$PWD/build/ios/iphoneos/Runner.app" "$PWD/build/ios/iphonesimulator/Runner.app")
    shopt -s nullglob
    macos=( "$PWD"/build/macos/Build/Products/Debug/*.app )
    [[ ${#macos[@]} -eq 1 ]]
    packages+=("${macos[0]}")
    labels=(iphoneos-unsigned ios-simulator-debug macos-debug)
    {
      printf 'App version: %s\nApple marketing version: %s\nApple build: %s\n' "$OCF_APP_VERSION" "$OCF_APPLE_NATIVE_VERSION" "$OCF_APP_BUILD"
      printf 'Commit: %s\nRunner image: %s %s\nHost architecture: %s\n' "$GITHUB_SHA" "${ImageOS:-unknown}" "${ImageVersion:-unknown}" "$(uname -m)"
      xcodebuild -version
      printf 'Device SDK: %s\nSimulator SDK: %s\nmacOS SDK: %s\n' \
        "$(xcrun --sdk iphoneos --show-sdk-version)" "$(xcrun --sdk iphonesimulator --show-sdk-version)" "$(xcrun --sdk macosx --show-sdk-version)"
      flutter --version
      printf 'Dart lockfile SHA256: %s\n' "$(shasum -a 256 pubspec.lock | cut -d' ' -f1)"
      for i in "${!packages[@]}"; do
        app="${packages[i]}"
        label="${labels[i]}"
        plist="$app/Info.plist"
        [[ "$label" != macos-debug ]] || plist="$app/Contents/Info.plist"
        [[ -f "$plist" ]]
        id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")
        version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist")
        build=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist")
        if [[ "$version" != "$OCF_APPLE_NATIVE_VERSION" || "$build" != "$OCF_APP_BUILD" ]]; then
          printf '%s embedded version %s (%s), expected %s (%s)\n' \
            "$label" "$version" "$build" "$OCF_APPLE_NATIVE_VERSION" "$OCF_APP_BUILD" >&2
          exit 1
        fi
        if [[ "$label" == iphoneos-unsigned ]]; then
          [[ ! -e "$app/embedded.mobileprovision" ]]
        fi
        printf '%s: %s %s (%s)\n' "$label" "$id" "$version" "$build"
        ditto -c -k --sequesterRsrc --keepParent "$app" "$APPLE_EVIDENCE/ocf-$label-$GITHUB_SHA.zip"
      done
      printf '\nUnsigned device build: not installable on an ordinary iPhone. macOS debug: not notarized. No IPA or store release.\n'
    } | tee "$APPLE_EVIDENCE/build-info.txt"
    (cd "$APPLE_EVIDENCE"; shasum -a 256 ./*.zip > SHA256SUMS.txt; shasum -a 256 -c SHA256SUMS.txt)
    { printf '### Apple preview packages\n\n'; cat "$APPLE_EVIDENCE/build-info.txt"; } >> "$GITHUB_STEP_SUMMARY"
    ;;
  simulator)
    : "${GITHUB_OUTPUT:?}" "${RUNNER_TEMP:?}"
    report="$APPLE_EVIDENCE/simulator-launch.txt"
    archive="$APPLE_EVIDENCE/ocf-ios-simulator-debug-$GITHUB_SHA.zip"
    mounted=$(mktemp -d "$RUNNER_TEMP/ocf-simulator.XXXXXX")
    ditto -x -k "$archive" "$mounted"
    app="$mounted/Runner.app"
    id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
    udid=$(xcrun simctl list devices available --json | python3 packaging/select-apple-simulator.py)
    printf 'udid=%s\n' "$udid" >> "$GITHUB_OUTPUT"
    {
      printf 'Simulator UDID: %s\nBundle identifier: %s\n' "$udid" "$id"
      xcrun simctl boot "$udid"
      xcrun simctl bootstatus "$udid" -b
      xcrun simctl install "$udid" "$app"
      xcrun simctl get_app_container "$udid" "$id" app >/dev/null
      xcrun simctl launch "$udid" "$id"
      sleep 8
      xcrun simctl terminate "$udid" "$id"
      xcrun simctl launch "$udid" "$id"
      sleep 4
      xcrun simctl terminate "$udid" "$id"
      printf 'PASS exact Simulator archive install, launch, termination and relaunch\n'
    } >"$RUNNER_TEMP/ocf-simulator-launch.log" 2>&1 || {
      tail -20 "$RUNNER_TEMP/ocf-simulator-launch.log" >&2
      exit 1
    }
    printf "PASS exact unsigned Simulator archive installed, launched, terminated and relaunched.\n" >"$report"
    printf '\nExact Simulator archive installed, launched, terminated and relaunched.\n' >> "$GITHUB_STEP_SUMMARY"
    ;;
  macos)
    mounted=$(mktemp -d "$RUNNER_TEMP/ocf-macos.XXXXXX")
    archive="$APPLE_EVIDENCE/ocf-macos-debug-$GITHUB_SHA.zip"
    ditto -x -k "$archive" "$mounted"
    shopt -s nullglob
    apps=("$mounted"/*.app)
    [[ ${#apps[@]} -eq 1 ]]
    app="${apps[0]}"
    name=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")
    "$app/Contents/MacOS/$name" > "$RUNNER_TEMP/ocf-macos-process.log" 2>&1 &
    pid=$!
    trap 'kill "$pid" 2>/dev/null || true' EXIT
    sleep 8
    kill -0 "$pid"
    printf 'PASS archived macOS app process launched and stayed running for 8 seconds. No GUI or audio claim.\n' | tee "$APPLE_EVIDENCE/macos-launch.txt" >> "$GITHUB_STEP_SUMMARY"
    ;;
  *) echo 'Use package, simulator or macos' >&2; exit 2 ;;
esac
