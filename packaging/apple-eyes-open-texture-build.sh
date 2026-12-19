#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# SDK compile/link gate; does not launch, sign, package or expose the app.
set -euo pipefail
[[ $(uname -s) == Darwin ]] || { echo 'Requires macOS and Xcode.' >&2; exit 2; }
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$root"
tmp=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ocf-texture-build.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT

flutter pub get --enforce-lockfile
git diff --exit-code -- pubspec.lock
flutter build macos --debug --config-only --no-pub
args=(-workspace macos/Runner.xcworkspace -scheme Runner -configuration Debug
      -destination "platform=macOS,arch=$(uname -m)"
      CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=)
xcodebuild "${args[@]}" -derivedDataPath "$tmp/off" \
  OCF_MACOS_VISUAL_FRAME_PROBE=NO build
xcodebuild "${args[@]}" -derivedDataPath "$tmp/on" \
  OCF_MACOS_VISUAL_FRAME_PROBE=YES \
  OCF_MACOS_VISUAL_FRAME_PROBE_SWIFT_FLAGS=-DOCF_MAIN_PROJECTM_MACOS \
  "OCF_MACOS_VISUAL_FRAME_PROBE_HEADER=$root/macos/Runner/EyesOpenProbe-Bridging-Header.h" build
for mode in off on; do
  engine=$(find "$tmp/$mode/Build" -name libocf_engine.a -print -quit)
  if [[ -z $engine ]]; then
    # The project sets Flutter's build directory for app products, but the
    # explicit -derivedDataPath still owns the per-target intermediates.
    engine=$(find "$tmp/$mode" -name libocf_engine.a -print -quit)
  fi
  test -f "$engine"
  xcrun nm "$engine" > "$tmp/$mode.nm"
done
if grep -Fq '_ocf_apple_copy_visual_frame' "$tmp/off.nm"; then
  echo 'Unexpected Eyes Open code in the default build.' >&2; exit 1
fi
grep -Fq '_ocf_apple_copy_visual_frame' "$tmp/on.nm"
printf '%s\n' 'macOS runner compile/link: normal path off; optional Core Video texture compiles.'
