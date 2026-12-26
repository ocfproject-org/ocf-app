#!/usr/bin/env bash
# Inspect actual reviewed universal archive or package app; no identity, upload
# or secret access. Thin disposable slices are never signed or distributed.
set -euo pipefail
umask 077
[[ $# == 2 && "${RUNNER_OS:-}" == macOS && "${GITHUB_ACTIONS:-}" == true ]]
source_root=$1
app=$2
[[ -d "$app" && ! -L "$app" ]]
exe=$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$app/Contents/Info.plist")
[[ "$exe" == OCF ]]
temp=$(mktemp -d "${RUNNER_TEMP:?}/ocf-mac-runtime.XXXXXXXX")
trap 'rm -rf -- "$temp"' EXIT
for binary in "$app/Contents/MacOS/$exe" "$app/Contents/Frameworks/App.framework/App" "$app/Contents/Frameworks/FlutterMacOS.framework/FlutterMacOS"; do
  [[ -f "$binary" ]]
  archs=$(xcrun lipo -archs "$binary")
  [[ "$archs" == 'x86_64 arm64' || "$archs" == 'arm64 x86_64' ]]
  for arch in arm64 x86_64; do
    xcrun vtool -arch "$arch" -show-build "$binary" > "$temp/platform.log"
    grep -Eq '^[[:space:]]*platform MACOS[[:space:]]*$' "$temp/platform.log"
  done
done
for arch in arm64 x86_64; do
  thin="$temp/OCF-$arch"
  xcrun lipo "$app/Contents/MacOS/$exe" -thin "$arch" -output "$thin"
  [[ "$(xcrun lipo -archs "$thin")" == "$arch" ]]
  xcrun vtool -show-build "$thin" > "$temp/platform-$arch.log"
  grep -Eq '^[[:space:]]*platform MACOS[[:space:]]*$' "$temp/platform-$arch.log"
  xcrun dyld_info -exports "$thin" > "$temp/runtime-$arch.log"
  python3 "$source_root/packaging/apple/verify-runtime-native-exports.py" "$source_root" "$thin" "$temp/runtime-$arch.log" --arch "$arch"
  printf 'UNIVERSAL_MAC_RUNTIME_ABI_PASS %s\n' "$arch"
done
python3 "$source_root/packaging/apple/verify-native-localized-permissions.py" "$source_root" "$app" macos
python3 - "$source_root" "$app" <<'PY'
import plistlib,sys
from pathlib import Path
root,app=map(Path,sys.argv[1:])
actual=app/'Contents/Resources/PrivacyInfo.xcprivacy'
expected=root/'macos/Runner/PrivacyInfo.xcprivacy'
assert plistlib.loads(actual.read_bytes())==plistlib.loads(expected.read_bytes())
PY
plutil -lint "$app/Contents/Resources/PrivacyInfo.xcprivacy"
