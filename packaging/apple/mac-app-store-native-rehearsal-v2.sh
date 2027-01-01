#!/usr/bin/env bash
# Actual production identity/bytes, but no Apple credential or real signed pkg.
set -euo pipefail
umask 077
[[ ( $# == 4 || $# == 5 ) && "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS &&
   "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app && "${GITHUB_REF:-}" == refs/heads/main &&
   "${GITHUB_REF_PROTECTED:-}" == true && "${GITHUB_RUN_ATTEMPT:-}" == 1 ]]
control=$1 stage=$2 source=$3 number=$4 marketing=${5:-0.1.0}
[[ "$marketing" == 0.1.0 || "$marketing" == 1.0 ]]
[[ "$source" =~ ^[0-9a-f]{40}$ && "$number" =~ ^[1-9][0-9]{0,3}$ && "$number" -gt 295 ]]
if [[ "$marketing" == 1.0 ]]; then
  [[ "$source" == "$OCF_REVIEWED_SHA" && "$number" == "$OCF_APPLE_BUILD_NUMBER" ]]
  (cd "$control" && python3 packaging/apple/public-store-source-admission.py)
else
  [[ "$source" == "$(git -C "$control" rev-parse HEAD)" ]]
fi
root=$(mktemp -d "${RUNNER_TEMP:?}/ocf-mac-native-v2.XXXXXXXX")
trap 'rm -rf -- "$root"' EXIT
work="$root/public-product"
mkdir "$work"
(
umask 022
git -C "$control" archive "$source" | tar -xf - -C "$work"
cd "$work"
if [[ "$marketing" == 1.0 ]]; then
  python3 packaging/apple/prepare-production.py "$work" "$stage" apple-macos-production "$source" "$number"
  python3 "$control/packaging/apple/public-store-native-marketing.py" "$work" macos
else
  python3 packaging/apple/prepare-production.py "$work" "$stage" apple-macos-production "$source" "$number"
fi
notes_sha=$(shasum -a 256 "$stage/notes/bundled-changelog.md" | cut -d ' ' -f1)
python3 packaging/stage-localized-release-notes.py stage "$work" "0.1.0-alpha.$number" "$notes_sha"
python3 "$control/packaging/apple/mac-store-payload-permissions.py" normalize-source "$work" "$root"
before=$(shasum -a 256 pubspec.lock)
flutter pub get --enforce-lockfile
[[ "$before" == "$(shasum -a 256 pubspec.lock)" ]]
flutter build macos --release --config-only --no-pub \
  --build-name "$marketing" --build-number "$number" \
  --dart-define=OCF_APPLE_PRODUCTION=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true \
  --dart-define="OCF_APP_VERSION=0.1.0-alpha.$number" --dart-define="OCF_APP_BUILD=$number"
python3 "$control/packaging/apple/mac-store-payload-permissions.py" normalize-source "$work" "$root"
xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$root/OCF.xcarchive" archive \
  ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO

)
cd "$work"
app="$root/OCF.xcarchive/Products/Applications/OCF.app"
[[ -d "$app" && ! -L "$app" && ! -e "$app/Contents/embedded.provisionprofile" ]]
python3 "$control/packaging/apple/mac-store-payload-permissions.py" verify-app "$app"
python3 - "$app" "$number" "$marketing" <<'PY'
import plistlib,re,sys
from pathlib import Path
app=Path(sys.argv[1]);num=sys.argv[2];marketing=sys.argv[3]
obj=plistlib.loads((app/'Contents/Info.plist').read_bytes())
assert tuple(obj[k] for k in ('CFBundleIdentifier','CFBundleExecutable','CFBundleShortVersionString','CFBundleVersion','CFBundlePackageType','CFBundleSupportedPlatforms'))==('org.ocfproject.ocf','OCF',marketing,num,'APPL',['MacOSX'])
assert re.fullmatch(r'macosx26\.\d+(?:\.\d+)?',obj['DTSDKName'])
PY
bash packaging/apple/mac-app-store-runtime-check.sh "$work" "$app"
assets="$app/Contents/Frameworks/App.framework/Versions/A/Resources/flutter_assets"
python3 packaging/regular-locale-payload.py --channel apple-macos-production \
  --app-revision "$source" --version-name "0.1.0-alpha.$number" --version-code "$number" verify-apple-tree "$assets"
cmp "$assets/CHANGELOG.md" "$stage/notes/bundled-changelog.md"
for locale in es fr pt-BR zh-Hans; do
  cmp "$assets/assets/help/release-notes-$locale.json" "$work/assets/help/release-notes-$locale.json"
done
# Validate reviewed sandbox source grants; this is deliberately not a claim of
# effective signed entitlements in an uncredentialed archive.
PYTHONPATH=packaging/apple python3 - <<'PY'
import plistlib
from pathlib import Path
import importlib
m=importlib.import_module('mac-app-store-release')
ent=plistlib.loads(Path('macos/Runner/Release.entitlements').read_bytes())
assert isinstance(ent,dict) and set(ent)<=m.NARROW_ENTITLEMENTS and all(x is True for x in ent.values())
assert ent.get('com.apple.security.app-sandbox') is True
assert not {'com.apple.security.files.user-selected.read-only','com.apple.security.files.user-selected.read-write'}<=set(ent)
PY
(umask 022; productbuild --component "$app" /Applications "$root/unsigned.pkg")
(umask 022; pkgutil --expand-full "$root/unsigned.pkg" "$root/expanded")
packaged=$(python3 packaging/apple/mac-app-store-release.py package-tree "$app" "$root/expanded")
[[ -d "$packaged" ]]
python3 "$control/packaging/apple/mac-store-payload-permissions.py" verify-bom "$packaged" "$root/expanded"
# The exact unsigned production app must still pass the same runtime proof
# after packaging; the unsigned installer must fail the production signature gate.
bash packaging/apple/mac-app-store-runtime-check.sh "$work" "$packaged"
pkgutil --check-signature "$root/unsigned.pkg" > "$root/unsigned.log" 2>&1 || :
if python3 packaging/apple/mac-app-store-release.py package-signature "$root/unsigned.log" \
  '3rd Party Mac Developer Installer: Synthetic (ZZZZZZZZZZ)' \
  '0000000000000000000000000000000000000000000000000000000000000000'; then
  echo 'Unsigned production rehearsal incorrectly admitted for Store signing.' >&2
  exit 1
fi
if [[ "$marketing" == 1.0 ]]; then
  printf 'MAC_STORE_NATIVE_UNSIGNED_PACKAGE_V2_PASS %s %s %s 1.0\n' "$source" "$number" "$RUNNER_LABEL" > "$RUNNER_TEMP/ocf-mac-native-witness"
else
  printf 'MAC_STORE_NATIVE_UNSIGNED_PACKAGE_V2_PASS %s %s %s\n' "$source" "$number" "$RUNNER_LABEL" > "$RUNNER_TEMP/ocf-mac-native-witness"
fi
echo 'Actual production identity universal unsigned archive and exact unsigned installer payload verified; no signed package, upload or install claim.'
