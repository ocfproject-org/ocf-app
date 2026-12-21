#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
[[ "$#" == 3 ]]
app=$1
version=$2
build=$3
plist="$app/Info.plist"
field() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist"; }
[[ "$(field CFBundleIdentifier)" == org.ocfproject.ocfPreview ]]
[[ "$(field CFBundleShortVersionString)" == "$version" ]]
[[ "$(field CFBundleVersion)" == "$build" ]]
[[ "$(field CFBundleSupportedPlatforms:0)" == iPhoneOS ]]
[[ "$(field DTPlatformName)" == iphoneos ]]
[[ "$(field DTSDKName)" =~ ^iphoneos(2[6-9]|[3-9][0-9])\. ]]
[[ ! -e "$app/embedded.mobileprovision" && ! -e "$app/_CodeSignature" ]]
for binary in "$app/$(field CFBundleExecutable)" "$app/Frameworks/App.framework/App"; do
  test -f "$binary"
  test "$(xcrun lipo -archs "$binary")" = arm64
  test "$(xcrun vtool -show-build "$binary" | awk '$1 == "platform" {print $2}')" = IOS
done
printf 'Verified unsigned iPhoneOS arm64 app executable and Flutter AOT bundle: %s (%s). No device install or signing claim.\n' "$version" "$build"
