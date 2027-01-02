#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
cd "$(dirname "$0")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
common=(-std=c++17 -Wall -Wextra -Werror)
arc=(-fobjc-arc -Werror=unguarded-availability-new)
mac_sdk=$(xcrun --sdk macosx --show-sdk-path)
ios_sdk=$(xcrun --sdk iphoneos --show-sdk-path)
sim_sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
# Compile the actual controller tests with the same Apple toolchain; no GPU
# or playback is involved in this stage.
xcrun --sdk macosx clang++ "${common[@]}" -pedantic -isysroot "$mac_sdk"   -mmacosx-version-min=12.0 flow_control_test.cpp -o "$work/control"
"$work/control"
# The actual Objective-C++ Metal probe uses explicit SDK/deployment targets.
xcrun --sdk macosx clang++ "${common[@]}" "${arc[@]}" -isysroot "$mac_sdk"   -mmacosx-version-min=12.0 flow_probe.mm -framework Foundation -framework Metal -o "$work/probe"
# Actual iPhoneOS/Simulator SDK compile-only; never an iOS runtime claim.
xcrun --sdk iphoneos clang++ "${common[@]}" "${arc[@]}" -isysroot "$ios_sdk"   -target arm64-apple-ios15.0 -c flow_probe.mm -o "$work/ios.o"
xcrun --sdk iphonesimulator clang++ "${common[@]}" "${arc[@]}" -isysroot "$sim_sdk"   -target arm64-apple-ios15.0-simulator -c flow_probe.mm -o "$work/simulator.o"
echo 'NATIVE_FLOW_APPLE_SDK_COMPILE_PASS macOS/iOS/simulator; not app admission'
set +e
"$work/probe"
status=$?
set -e
if [[ "$status" == 77 ]]; then
  echo 'Metal device unavailable; no runtime receipt and no admission.'
  exit 77
fi
exit "$status"
