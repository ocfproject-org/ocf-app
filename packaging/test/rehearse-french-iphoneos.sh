#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Compile and verify an unsigned physical-device input; do not sign or install.
set -euo pipefail
: "${PRODUCT:?}" "${RUNNER_TEMP:?}" "${VERSION:?}" "${BUILD:?}"
scratch=$(mktemp -d "$RUNNER_TEMP/ocf-fr-iphoneos.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/source"
git -c core.autocrlf=false -c core.eol=lf archive "$PRODUCT" | tar -xf - -C "$scratch/source"
cd "$scratch/source"
payload="$RUNNER_TEMP/paired-apple/apple-ios-preview"
python3 packaging/prepare-apple-regular-locale.py "$PWD" "$payload"
flutter pub get --enforce-lockfile
flutter build ios --release --no-codesign --no-pub --build-name=0.1.0 --build-number="$BUILD" \
  --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true --dart-define="OCF_APP_VERSION=$VERSION" --dart-define="OCF_APP_BUILD=$BUILD"
app=build/ios/iphoneos/Runner.app
plist="$app/Info.plist"
test -d "$app"
plutil -lint "$plist"
[[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist") == org.ocfproject.ocfPreview ]]
[[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundlePackageType' "$plist") == APPL ]]
[[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist") == 0.1.0 ]]
[[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist") == "$BUILD" ]]
[[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundleSupportedPlatforms:0' "$plist") == iPhoneOS ]]
exe=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist")
[[ $(lipo -archs "$app/$exe") == arm64 ]]
test ! -e "$app/embedded.mobileprovision"
if codesign -dv --verbose=2 "$app" > "$scratch/codesign.log" 2>&1; then
  echo 'Expected an unsigned iPhoneOS app; no signing is authorized.' >&2
  exit 1
fi
mkdir "$scratch/Payload"
ditto "$app" "$scratch/Payload/Runner.app"
(cd "$scratch"; zip -qr private-qa.ipa Payload)
mkdir "$scratch/extracted"
ditto -x -k "$scratch/private-qa.ipa" "$scratch/extracted"
tree=$(find "$scratch/extracted/Payload/Runner.app" -type d -name flutter_assets)
[[ $(printf '%s\n' "$tree" | wc -l | tr -d ' ') == 1 && -d "$tree" ]]
python3 packaging/regular-locale-payload.py --channel apple-ios-preview --app-revision "$PRODUCT" --version-name "$VERSION" --version-code "$BUILD" verify-apple-tree "$tree"
shasum -a 256 "$scratch/private-qa.ipa" > "$RUNNER_TEMP/french-unsigned-iphoneos-receipt.txt"
printf 'Exact unsigned iPhoneOS arm64 input, French locale payload and bundle identity verified. No installation, signing, or publication.\n' | tee -a "$RUNNER_TEMP/french-unsigned-iphoneos-receipt.txt"
