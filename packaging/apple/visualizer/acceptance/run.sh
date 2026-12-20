#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Installs/runs the private QA .app from scratch on an ephemeral hosted runner.
set -euo pipefail
[[ $(uname -s) == Darwin && ${GITHUB_ACTIONS:-} == true && -d ${RUNNER_TEMP:?} ]]
root=$(git rev-parse --show-toplevel)
cd "$root"
tmp=$(mktemp -d "$RUNNER_TEMP/ocf-macos-eyes-acceptance.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/src" "$tmp/projectm"
git archive --format=tar HEAD | tar -xf - -C "$tmp/src"
cd "$tmp/src"
source packaging/apple/visualizer/build-projectm.sh
ocf_build_private_macos_projectm "$tmp/src" "$tmp/projectm"
stage="$tmp/projectm/install"
# The app uses locked normal dependencies plus the already-pinned test overlay.
git apply --check packaging/apple/integration-test-dependencies.patch
git apply packaging/apple/integration-test-dependencies.patch
python3 packaging/apple/visualizer/acceptance/overlay-texture.py
mkdir -p integration_test
entry=integration_test/macos_eyes_open_test.dart
cp packaging/apple/visualizer/acceptance/macos_eyes_open_test.dart.template "$entry"
# Standard driver emits a result, without any sign-in credentials or test artifacts.
printf "%s\n" "import 'package:integration_test/integration_test_driver.dart';" \
  "Future<void> main() => integrationDriver();" > integration_test/macos_eyes_open_driver.dart
flutter pub get --enforce-lockfile
flutter build macos --debug --config-only --no-pub --target="$entry" \
  --dart-define=OCF_MAIN_PROJECTM_MACOS=true --dart-define=OCF_LABS_ORIGINAL_MOTION=true
xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$tmp/derived" \
  "CONFIGURATION_BUILD_DIR=$tmp/products" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= \
  OCF_MACOS_VISUAL_FRAME_PROBE=YES "OCF_MACOS_PROJECTM_STAGE=$stage" \
  'OCF_MACOS_VISUAL_FRAME_PROBE_SWIFT_FLAGS=-DOCF_MAIN_PROJECTM_MACOS -DOCF_MAIN_PROJECTM_MACOS_WORKER -DOCF_MACOS_EYES_OPEN_ACCEPTANCE' \
  "OCF_MACOS_VISUAL_FRAME_PROBE_HEADER=$tmp/src/macos/Runner/EyesOpenProbe-Bridging-Header.h" \
  "OCF_MACOS_PROJECTM_PROBE_LINK_FLAGS=-L$stage/lib -lprojectM-4 -framework OpenGL" build
bundle="$tmp/products/ocf_preview.app"
test -x "$bundle/Contents/MacOS/ocf_preview"
link=$(otool -L "$bundle/Contents/MacOS/ocf_preview" | awk '/@rpath\/libprojectM-4.*\.dylib/ {print $1}')
test -n "$link"
frameworks="$bundle/Contents/Frameworks"
for item in "$stage"/lib/libprojectM-4*.dylib; do cp -P "$item" "$frameworks/"; done
test -f "$frameworks/${link#@rpath/}"
app_id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$bundle/Contents/Info.plist")
[[ $app_id == org.ocfproject.ocfPreview ]]
synthetic="$HOME/Library/Application Support/$app_id"
[[ ! -e $synthetic && ! -L $synthetic ]]
trap 'rm -rf -- "$tmp" "$synthetic"' EXIT
unset DYLD_LIBRARY_PATH DYLD_FALLBACK_LIBRARY_PATH
for phase in fresh offline; do
  output="$tmp/$phase.log"
  OCF_MACOS_QA_PHASE="$phase" flutter drive -d macos --debug --no-pub \
    --driver=integration_test/macos_eyes_open_driver.dart --target="$entry" \
    --use-application-binary="$bundle" 2>&1 | tee "$output"
  grep -F "OCF_MAC_ACCEPTANCE $phase 552_originals 67_textures" "$output"
done
