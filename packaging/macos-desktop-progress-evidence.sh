#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
: "${RUNNER_TEMP:?}" "${GITHUB_SHA:?}" "${GITHUB_STEP_SUMMARY:?}"
out="$RUNNER_TEMP/ocf-macos-desktop-progress"
archive="$out/ocf-macos-desktop-progress-$GITHUB_SHA.zip"
shopt -s nullglob
case "${1:-}" in
  package)
    src=(build/macos/Build/Products/Debug/*.app)
    [[ ${#src[@]} == 1 ]]
    mkdir -p "$out"
    ditto -c -k --sequesterRsrc --keepParent "${src[0]}" "$archive"
    (cd "$out"; shasum -a 256 -- ./*.zip > SHA256SUMS.txt; shasum -a 256 -c SHA256SUMS.txt)
    plist="${src[0]}/Contents/Info.plist"
    {
      printf 'Workflow commit: %s\nHost architecture: %s\n' "$GITHUB_SHA" "$(uname -m)"
      xcodebuild -version
      for field in CFBundleIdentifier CFBundleShortVersionString CFBundleVersion; do
        printf '%s: ' "$field"
        /usr/libexec/PlistBuddy -c "Print :$field" "$plist"
      done
      printf 'Debug preview only. Not notarized, no distribution signing. Apple native audio, transfer and playback unavailable.\n'
    } | tee "$out/build-info.txt" >> "$GITHUB_STEP_SUMMARY"
    ;;
  launch)
    mounted=$(mktemp -d "$RUNNER_TEMP/ocf-macos-desktop-run.XXXXXX")
    ditto -x -k "$archive" "$mounted"
    apps=("$mounted"/*.app)
    [[ ${#apps[@]} == 1 ]]
    app="${apps[0]}"
    name=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Contents/Info.plist")
    "$app/Contents/MacOS/$name" > "$out/macos-process.log" 2>&1 &
    pid=$!
    trap 'kill "$pid" 2>/dev/null || true' EXIT
    sleep 8
    kill -0 "$pid"
    printf 'PASS: exact archived macOS app process stayed running for eight seconds. No UI or audio claim from this launch check.\n' | tee "$out/launch.txt" >> "$GITHUB_STEP_SUMMARY"
    ;;
  *) exit 2 ;;
esac
