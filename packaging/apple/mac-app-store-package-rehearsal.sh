#!/usr/bin/env bash
# Synthetic no-credential package exercise. Never installs, signs with Apple,
# uploads, accesses Keychain credentials or treats a fixture as production.
set -euo pipefail
umask 077
[[ "${RUNNER_OS:-}" == macOS && "${GITHUB_ACTIONS:-}" == true ]]
xcode=$(xcodebuild -version)
grep -Fxq 'Xcode 26.5' <<< "$xcode"
grep -Fxq 'Build version 17F42' <<< "$xcode"
work=$(mktemp -d "$RUNNER_TEMP/ocf-unsigned-store-package.XXXXXX")
cleanup() { rc=$?; trap - EXIT; rm -rf -- "$work"; exit "$rc"; }
trap cleanup EXIT
app="$work/OCF.app"
mkdir -p "$app/Contents/MacOS"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.ocfproject.fixture</string>
<key>CFBundleExecutable</key><string>OCF</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>0.0.1</string>
</dict></plist>
PLIST
printf '%s\n' 'int main(void) { return 0; }' > "$work/main.c"
xcrun clang -arch arm64 -arch x86_64 "$work/main.c" -o "$app/Contents/MacOS/OCF"
archs=$(xcrun lipo -archs "$app/Contents/MacOS/OCF")
[[ "$archs" == 'x86_64 arm64' || "$archs" == 'arm64 x86_64' ]]
# Only local ad hoc fixture signature; no Apple identity or environment secrets.
codesign --sign - "$app"
codesign --verify --deep --strict "$app"
productbuild --component "$app" /Applications "$work/fixture.pkg"
pkgutil --expand-full "$work/fixture.pkg" "$work/expanded"
packaged=$(python3 packaging/apple/mac-app-store-release.py package-tree "$app" "$work/expanded")
codesign --verify --deep --strict "$packaged"
# Unsigned installer must not be accepted by the production signature guard.
pkgutil --check-signature "$work/fixture.pkg" > "$work/unsigned.log" 2>&1 || :
if python3 packaging/apple/mac-app-store-release.py package-signature "$work/unsigned.log" \
  '3rd Party Mac Developer Installer: Synthetic (ZZZZZZZZZZ)' \
  '0000000000000000000000000000000000000000000000000000000000000000'; then
  echo 'Unexpected unsigned package admission.' >&2
  exit 1
fi
printf '%s\n' 'UNSIGNED_SYNTHETIC_MAC_PACKAGE_PASS' > "$RUNNER_TEMP/ocf-mac-store-rehearsal-witness"
echo 'Synthetic universal app and exact package payload verified; installer unsigned, no OCF production signing proof.'
