#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Compiles and launches a credential-free, locally signed Release .app in CI.
# This is a packaging smoke, not a distribution or first-use runtime gate.
set -euo pipefail
[[ $(uname -s) == Darwin && ${GITHUB_ACTIONS:-} == true && -d ${RUNNER_TEMP:?} ]]
root=$(git rev-parse --show-toplevel)
tmp=$(mktemp -d "$RUNNER_TEMP/ocf-macos-eyes-release.XXXXXX")
pid=
cleanup() {
  if [[ -n $pid ]]; then
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  fi
  rm -rf -- "$tmp"
}
trap cleanup EXIT
mkdir "$tmp/src" "$tmp/projectm"
git -C "$root" archive --format=tar HEAD | tar -xf - -C "$tmp/src"
cd "$tmp/src"
source packaging/apple/visualizer/build-projectm.sh
arch=$(uname -m)
[[ $arch == arm64 ]]
minimum=12.0
ocf_build_private_macos_projectm "$tmp/src" "$tmp/projectm" "$minimum"
stage="$tmp/projectm/install"
entitlements=Runner/EyesOpenRelease.entitlements
flutter pub get --enforce-lockfile
flutter build macos --release --config-only --no-pub --target=lib/main.dart \
  --dart-define=OCF_MAIN_PROJECTM_MACOS=true --dart-define=OCF_LABS_ORIGINAL_MOTION=true
xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination "platform=macOS,arch=$arch" -derivedDataPath "$tmp/derived" \
  "CONFIGURATION_BUILD_DIR=$tmp/products" "ARCHS=$arch" ONLY_ACTIVE_ARCH=YES \
  "MACOSX_DEPLOYMENT_TARGET=$minimum" CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual \
  "OCF_MACOS_RELEASE_ENTITLEMENTS=$entitlements" \
  OCF_MACOS_VISUAL_FRAME_PROBE=YES "OCF_MACOS_PROJECTM_STAGE=$stage" \
  'OCF_MACOS_VISUAL_FRAME_PROBE_SWIFT_FLAGS=-DOCF_MAIN_PROJECTM_MACOS -DOCF_MAIN_PROJECTM_MACOS_WORKER' \
  "OCF_MACOS_VISUAL_FRAME_PROBE_HEADER=$tmp/src/macos/Runner/EyesOpenProbe-Bridging-Header.h" \
  "OCF_MACOS_PROJECTM_PROBE_LINK_FLAGS=-L$stage/lib -lprojectM-4 -framework OpenGL" build
bundle="$tmp/products/ocf_preview.app"
binary="$bundle/Contents/MacOS/ocf_preview"
frameworks="$bundle/Contents/Frameworks"
test -x "$binary"
[[ $(xcrun lipo -archs "$binary") == "$arch" ]]
for item in "$stage"/lib/libprojectM-4*.dylib; do cp -P "$item" "$frameworks/"; done
link=$(otool -L "$binary" | awk '/@rpath\/libprojectM-4.*\.dylib/ {print $1}')
[[ $link == @rpath/libprojectM-4*.dylib ]]
test -f "$frameworks/${link#@rpath/}"
for item in "$frameworks"/libprojectM-4*.dylib; do
  [[ -L $item ]] && continue
  [[ $(xcrun lipo -archs "$item") == "$arch" ]]
  xcrun vtool -show-build "$item" | awk -v expected="$minimum" '$1 == "minos" && $2 == expected {found=1} END {exit !found}'
  codesign --force --sign - "$item"
done
codesign --force --sign - --entitlements "$tmp/src/macos/$entitlements" "$bundle"
codesign --verify --deep --strict "$bundle"
# Request XML explicitly; the default display may be DER-derived text.
codesign -d --entitlements - --xml "$bundle" |
  plutil -convert xml1 -o "$tmp/entitlements.plist" -
python3 - "$tmp/entitlements.plist" <<'PY'
import plistlib
import sys

with open(sys.argv[1], "rb") as file:
    actual = plistlib.load(file)
assert actual == {
    "com.apple.security.app-sandbox": True,
    "com.apple.security.network.client": True,
    "com.apple.security.files.user-selected.read-only": True,
}, actual
PY
# Launch the sealed bundle without a development library-path override.
unset DYLD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH
"$binary" > "$tmp/launch.log" 2>&1 &
pid=$!
for ((second=0; second<10; second++)); do
  if ! kill -0 "$pid" 2>/dev/null; then
    cat "$tmp/launch.log" >&2
    exit 1
  fi
  sleep 1
done
printf '%s\n' 'Apple Silicon Release app launched with verified sandbox and outbound-client entitlements. First-use download and offline UI are not tested by this step.'
