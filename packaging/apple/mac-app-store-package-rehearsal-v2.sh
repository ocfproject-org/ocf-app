#!/usr/bin/env bash
# Actual native unsigned synthetic package mode/BOM check; no Store signing.
set -euo pipefail
umask 077
[[ "${RUNNER_OS:-}" == macOS && "${GITHUB_ACTIONS:-}" == true ]]
xcode=$(xcodebuild -version)
grep -Fxq 'Xcode 26.5' <<< "$xcode"
grep -Fxq 'Build version 17F42' <<< "$xcode"
root=$(mktemp -d "${RUNNER_TEMP:?}/ocf-mac-native-v2.XXXXXXXX")
trap 'rm -rf -- "$root"' EXIT
work="$root/public-product"
app="$work/OCF.app"
# Deliberately reproduce the old private creation mask in source fixtures.
mkdir -p "$app/Contents/MacOS" "$app/Contents/_CodeSignature"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>org.ocfproject.fixture</string>
<key>CFBundleExecutable</key><string>OCF</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>0.0.1</string>
<key>LSApplicationCategoryType</key><string>public.app-category.healthcare-fitness</string>
</dict></plist>
PLIST
printf 'int main(void) { return 0; }\n' > "$work/main.c"
xcrun clang -arch arm64 -arch x86_64 "$work/main.c" -o "$app/Contents/MacOS/OCF"
# This is deliberately not an actual valid signature: exercise the path/mode.
printf '%s\n' 'Synthetic permissions fixture, not a signature' > "$app/Contents/_CodeSignature/CodeResources"
chmod 600 "$app/Contents/_CodeSignature/CodeResources"
if python3 packaging/apple/mac-store-payload-permissions.py verify-app "$app"; then
  echo 'Root-only signature-like resource incorrectly admitted.' >&2; exit 1
fi
python3 packaging/apple/mac-store-payload-permissions.py normalize-source "$work" "$root"
python3 packaging/apple/mac-store-payload-permissions.py verify-app "$app"
(umask 022; productbuild --component "$app" /Applications "$root/unsigned.pkg")
(umask 022; pkgutil --expand-full "$root/unsigned.pkg" "$root/expanded")
packaged=$(python3 packaging/apple/mac-app-store-release.py package-tree "$app" "$root/expanded")
python3 packaging/apple/mac-store-payload-permissions.py verify-bom "$packaged" "$root/expanded"
echo 'MAC_STORE_UNSIGNED_SYNTHETIC_CATEGORY_MODE_BOM_PASS; no Store signing or upload.'
