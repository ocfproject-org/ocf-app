#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# SDK compile/link gate; does not sign, publish or expose the candidate.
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

# Compile the actual worker/channel and the same Dart gate used by ordinary
# Now Playing. The real pinned projectM library is only staged in this job.
mkdir "$tmp/projectm-stage"
source "$root/packaging/apple/visualizer/build-projectm.sh"
ocf_build_private_macos_projectm "$root" "$tmp/projectm-stage"
stage="$tmp/projectm-stage/install"
flutter build macos --debug --config-only --no-pub --dart-define=OCF_MAIN_PROJECTM_MACOS=true \
  --dart-define=OCF_LABS_ORIGINAL_MOTION=true
xcodebuild "${args[@]}" -derivedDataPath "$tmp/worker" \
  "CONFIGURATION_BUILD_DIR=$tmp/worker-products" \
  OCF_MACOS_VISUAL_FRAME_PROBE=YES \
  "OCF_MACOS_PROJECTM_STAGE=$stage" \
  'OCF_MACOS_VISUAL_FRAME_PROBE_SWIFT_FLAGS=-DOCF_MAIN_PROJECTM_MACOS -DOCF_MAIN_PROJECTM_MACOS_WORKER' \
  "OCF_MACOS_VISUAL_FRAME_PROBE_HEADER=$root/macos/Runner/EyesOpenProbe-Bridging-Header.h" \
  "OCF_MACOS_PROJECTM_PROBE_LINK_FLAGS=-L$stage/lib -lprojectM-4 -framework OpenGL" build
engine=$(find "$tmp/worker" -name libocf_engine.a -print -quit)
test -f "$engine"
xcrun nm "$engine" > "$tmp/worker.nm"
grep -Fq '_ocf_macos_projectm_open' "$tmp/worker.nm"
grep -Fq '_ocf_labs_visual_read' "$tmp/worker.nm"
app="$tmp/worker-products/ocf_preview.app/Contents/MacOS/ocf_preview"
test -f "$app"
otool -L "$app" | tee "$tmp/app-links.txt"
grep -Eq '^[[:space:]]+@rpath/libprojectM-4([.][0-9]+)*[.]dylib[[:space:]]' "$tmp/app-links.txt"
printf '%s\n' 'Opt-in Now Playing worker, Dart gate and passive stereo tap linked. No installer or app UI smoke performed.'
