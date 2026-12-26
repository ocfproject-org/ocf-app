#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
cd "$(dirname "$0")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
xcrun --sdk macosx clang++ -std=c++17 -Wall -Wextra -Werror -fobjc-arc \
  flow_probe.mm -framework Foundation -framework Metal -o "$work/probe"
# Compile the actual shared ObjC++/Metal API source for both SDKs only;
# not a signed iOS app, not a Simulator or physical-device runtime claim.
xcrun --sdk iphoneos clang++ -std=c++17 -Wall -Wextra -Werror -fobjc-arc \
  -target arm64-apple-ios15.0 -c flow_probe.mm -o "$work/ios.o"
xcrun --sdk iphonesimulator clang++ -std=c++17 -Wall -Wextra -Werror -fobjc-arc \
  -target arm64-apple-ios15.0-simulator -c flow_probe.mm -o "$work/simulator.o"
echo 'NATIVE_FLOW_APPLE_SDK_COMPILE_PASS macOS/iOS/simulator; not app admission'
set +e
"$work/probe"
status=$?
set -e
if [[ "$status" == 77 ]]; then
  echo 'Metal context unavailable; no runtime receipt and no admission.'
  exit 77
fi
exit "$status"
