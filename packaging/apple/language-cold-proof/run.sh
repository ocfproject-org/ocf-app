#!/usr/bin/env bash
# Read-only native QA, exact ordinary public Preview, no credentials/signing or release.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS && "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app && "${GITHUB_REF:-}" == refs/heads/supervisor/apple-language-cold-start-proof-20261227 ]]
[[ "${SOURCE:?}" == 754dafaf077607460b30ebfcf5ee31a6c7514d5b && "${BUILD:?}" == 329 ]]
root=$(git rev-parse --show-toplevel)
work="$RUNNER_TEMP/ocf-cold-product"; result="$RUNNER_TEMP/ocf-cold-result"; mkdir "$work" "$result"
git -C "$root" archive "$SOURCE" | tar -xf - -C "$work"
cd "$work"
python3 packaging/prepare-apple-regular-locale.py "$work" "$RUNNER_TEMP/ocf-cold-preview"
mkdir integration_test
cp "$root/packaging/apple/language-cold-proof/cold.dart.template" integration_test/language_cold.dart
cp "$root/packaging/apple/listing-capture/driver.dart.template" integration_test/language_driver.dart
git apply --check packaging/apple/integration-test-dependencies.patch
git apply packaging/apple/integration-test-dependencies.patch
before=$(shasum -a 256 pubspec.lock)
flutter pub get --enforce-lockfile
[[ "$before" == "$(shasum -a 256 pubspec.lock)" ]]
flutter analyze --no-pub integration_test/language_cold.dart integration_test/language_driver.dart
IFS=$'\t' read -r type runtime name < <(python3 "$root/packaging/apple/listing-capture/capture.py" --select-simulator iphone-large)
udid=$(xcrun simctl create "OCF exact .329 cold startup ${GITHUB_RUN_ID}" "$type" "$runtime")
[[ "$udid" =~ ^[0-9A-Fa-f-]{36}$ ]]
trap 'xcrun simctl shutdown "$udid" || true; xcrun simctl delete "$udid" || true' EXIT
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b
flutter build ios --simulator --debug --no-codesign --no-pub --build-name=0.1.0 --build-number="$BUILD" --target=integration_test/language_cold.dart \
  --dart-define=OCF_APPLE_LOCALE_PREVIEW=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true \
  --dart-define="OCF_APP_VERSION=0.1.0-alpha.$BUILD" --dart-define="OCF_APP_BUILD=$BUILD"
app="$work/build/ios/iphonesimulator/Runner.app"; id=org.ocfproject.ocfPreview
[[ $(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist") == "$id" ]]
[[ $(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$app/Info.plist") == "$BUILD" ]]
[[ ! -e "$app/embedded.mobileprovision" ]]
assets="$app/Frameworks/App.framework/flutter_assets"
python3 packaging/regular-locale-payload.py --channel apple-ios-preview --app-revision "$SOURCE" --version-name "0.1.0-alpha.$BUILD" --version-code "$BUILD" verify-apple-tree "$assets"
python3 - "$result" "$SOURCE" "$GITHUB_SHA" "$BUILD" "$name" "$runtime" "$app" "$assets" <<'PY'
from pathlib import Path
import hashlib,json,sys,subprocess
result,source,control,build,device,runtime,app,assets=sys.argv[1:]
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
info=json.loads(subprocess.check_output(['/usr/bin/plutil','-convert','json','-o','-',app+'/Info.plist']))
(Path(result)/'identity.json').write_text(json.dumps(dict(schema=1,source=source,control=control,build=int(build),version=f'0.1.0-alpha.{build}',device=device,runtime=runtime,bundle=info['CFBundleIdentifier'],binary_sha256=sha(app+'/'+info['CFBundleExecutable']),locale_receipt_sha256=sha(assets+'/assets/locale-package/receipt.json'),xcode=subprocess.check_output(['xcodebuild','-version'],text=True),review_only=True,store_upload_allowed=False),indent=2)+'\n')
PY
xcrun simctl install "$udid" "$app"
data=$(xcrun simctl get_app_container "$udid" "$id" data)
profile="$data/Library/Application Support/$id"
[[ ! -e "$profile" && ! -L "$profile" ]]
mkdir -p "$profile"
# Only host-owned synthetic settings fixture in freshly created simulator.
printf 'dark\n' > "$profile/appearance-v1.txt"
touch "$profile/welcome-v1-dismissed"
for scenario in 01-english 02-english 03-spanish 04-english; do
  # Flutter drive may reinstall the exact app and migrate it to a new
  # simulator data-container UUID. Re-resolve the only owned device each time.
  data=$(xcrun simctl get_app_container "$udid" "$id" data)
  profile="$data/Library/Application Support/$id"
  [[ -d "$profile" && ! -L "$profile" ]]
  choice=${scenario#*-}
  printf '%s\n' "$choice" > "$profile/app-language-v1.txt"
  printf '%s\n' "$choice" > "$profile/qa-cold-expected.txt"
  export OCF_LISTING_DRIVER_RECEIPT="$result/$scenario.json"
  # Every scenario is a separately launched process, not a widget remount.
  xcrun simctl terminate "$udid" "$id" >/dev/null 2>&1 || true
  flutter drive --debug --no-pub --keep-app-running -d "$udid" --driver=integration_test/language_driver.dart \
    --target=integration_test/language_cold.dart --use-application-binary="$app" > "$RUNNER_TEMP/ocf-cold-$scenario.log" 2>&1 || {
      tail -80 "$RUNNER_TEMP/ocf-cold-$scenario.log" | sed -E 's@https?://[^ ]+@<redacted ephemeral URL>@g'; exit 1; }
  test -s "$result/$scenario.json"
  cat "$result/$scenario.json"; echo
  xcrun simctl terminate "$udid" "$id"
  data=$(xcrun simctl get_app_container "$udid" "$id" data)
  profile="$data/Library/Application Support/$id"
  [[ -d "$profile" && ! -L "$profile" && -f "$profile/app-language-v1.txt" ]]
  [[ $(cat "$profile/app-language-v1.txt") == "$choice" ]]
done
python3 - "$result" <<'PY'
import json,sys
from pathlib import Path
p=Path(sys.argv[1]); failures=[]
for scenario in ('01-english','02-english','03-spanish','04-english'):
 r=json.loads((p/(scenario+'.json')).read_text()); choice=scenario.split('-')[1]; locale='en' if choice=='english' else 'es'
 if not (r['ordinaryAppMain'] and not r['storeWarmedByTestBeforeMain'] and r['actualLocaleMarker'] and r['expected']==r['persistedAfterStartup']==r['initialChoice']==r['settingsChoice']==choice and r['initialLocale']==r['settingsLocale']==locale and not any(r[k] for k in ('initialLoadError','initialReadFailed','settingsWarning','settingsLoadError','settingsReadFailed','dialog'))): failures.append(scenario)
(p/'outcome.json').write_text(json.dumps({'normal_preview_cold_start_passed':not failures,'scenarios':4,'failures':failures,'review_only':True},indent=2)+'\n')
print((p/'outcome.json').read_text()); assert not failures, 'Actual ordinary startup language warning or mismatch reproduced'
PY
