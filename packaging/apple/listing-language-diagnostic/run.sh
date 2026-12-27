#!/usr/bin/env bash
# Exact protected main only; three fresh native iPad app processes, no screenshots.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS && "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app && "${GITHUB_EVENT_NAME:-}" == workflow_dispatch && "${GITHUB_REF:-}" == refs/heads/main && "${GITHUB_REF_PROTECTED:-}" == true ]]
[[ "${SOURCE:?}" == 754dafaf077607460b30ebfcf5ee31a6c7514d5b && "${BUILD:?}" == 329 && "${SLOT:?}" == ipad-13 ]]
root=$(git rev-parse --show-toplevel)
helper="$root/packaging/apple/listing-language-diagnostic"
candidate="$root/listing-proof-candidate"
python3 "$helper/diagnostic.py" native --root "$root" --candidate-root "$candidate"
work="$RUNNER_TEMP/ocf-language-ipad-product";result="$RUNNER_TEMP/ocf-language-ipad-result"
mkdir "$work" "$result"
chmod 700 "$work" "$result"
git -C "$root" archive "$SOURCE" | tar -xf - -C "$work"
cd "$work"
channel=apple-ios-production
python3 packaging/apple/prepare-production.py "$work" "$RUNNER_TEMP/apple-listing-public/$channel" "$channel" "$SOURCE" "$BUILD"
# Same disposable debug identity as the held compositor harness, no product
# language source edits or signing. The diagnostic does not create images.
python3 - <<'PY'
from pathlib import Path
p=Path('ios/Runner.xcodeproj/project.pbxproj');s=p.read_text();old='PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocfPreview;'
assert s.count(old)==3;p.write_text(s.replace(old,'PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocf;'))
PY
mkdir integration_test
cp "$helper/initial.dart.template" integration_test/language_initial.dart
cp "$helper/driver.dart.template" integration_test/language_driver.dart
cp "$helper/observed_language_store.dart" integration_test/observed_language_store.dart
cp "$candidate/packaging/apple/listing-capture/language_witness.dart" integration_test/language_witness.dart
git apply --check packaging/apple/integration-test-dependencies.patch
git apply packaging/apple/integration-test-dependencies.patch
before=$(shasum -a 256 pubspec.lock)
flutter pub get --enforce-lockfile
[[ "$before" == "$(shasum -a 256 pubspec.lock)" ]]
flutter analyze --no-pub integration_test/language_initial.dart integration_test/language_driver.dart integration_test/observed_language_store.dart integration_test/language_witness.dart
IFS=$'\t' read -r type runtime name < <(python3 "$candidate/packaging/apple/listing-capture/capture.py" --select-simulator ipad-13)
udid=$(xcrun simctl create "OCF exact .329 iPad language diagnostic $GITHUB_RUN_ID" "$type" "$runtime")
[[ "$udid" =~ ^[0-9A-Fa-f-]{36}$ ]]
trap 'xcrun simctl shutdown "$udid" || true; xcrun simctl delete "$udid" || true' EXIT
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b
flutter build ios --simulator --debug --no-codesign --no-pub --build-name=0.1.0 --build-number="$BUILD" --target=integration_test/language_initial.dart \
  --dart-define=OCF_APPLE_PRODUCTION=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true --dart-define=OCF_LISTING_LANGUAGE_DIAGNOSTIC=true \
  --dart-define="OCF_APP_VERSION=0.1.0-alpha.$BUILD" --dart-define="OCF_APP_BUILD=$BUILD"
app="$work/build/ios/iphonesimulator/Runner.app";id=org.ocfproject.ocf
[[ ! -e "$app/embedded.mobileprovision" ]]
assets="$app/Frameworks/App.framework/flutter_assets"
python3 packaging/regular-locale-payload.py --channel "$channel" --app-revision "$SOURCE" --version-name "0.1.0-alpha.$BUILD" --version-code "$BUILD" verify-apple-tree "$assets"
python3 - "$result" "$SOURCE" "$GITHUB_SHA" "$BUILD" "$name" "$runtime" "$app" "$assets" "$(git -C "$candidate" rev-parse HEAD)" <<'PY'
from pathlib import Path
import hashlib,json,plistlib,sys,subprocess
result,source,control,build,device,runtime,app,assets,helper=sys.argv[1:]
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
info=plistlib.loads(Path(app+'/Info.plist').read_bytes())
assert (info['CFBundleIdentifier'],info['CFBundleShortVersionString'],info['CFBundleVersion'],info['CFBundleSupportedPlatforms'])==('org.ocfproject.ocf','0.1.0',build,['iPhoneSimulator'])
assert not info.get('TFInternalTestingOnly',False)
(Path(result)/'identity.json').write_text(json.dumps(dict(schema=1,diagnostic_only=True,store_upload_allowed=False,capture_count=0,source=source,control=control,helper_commit=helper,build=int(build),version=f'0.1.0-alpha.{build}',slot='ipad-13',device=device,runtime=runtime,bundle_id=info['CFBundleIdentifier'],native_binary_sha256=sha(app+'/'+info['CFBundleExecutable']),app_info_sha256=sha(app+'/Info.plist'),locale_receipt_sha256=sha(assets+'/assets/locale-package/receipt.json'),xcode=subprocess.check_output(['xcodebuild','-version'],text=True)),indent=2)+'\n')
PY
for trial in 01-english 02-english 03-english; do
  # Only this newly created Simulator and this synthetic QA app. Start a new
  # process with fresh app-private data each time, as the original listing job.
  xcrun simctl install "$udid" "$app"
  data=$(xcrun simctl get_app_container "$udid" "$id" data)
  profile="$data/Library/Application Support/$id"
  [[ ! -e "$profile" && ! -L "$profile" ]]
  export OCF_LANGUAGE_DIAGNOSTIC_RECEIPT="$result/$trial.json"
  if ! flutter drive --debug --no-pub --keep-app-running -d "$udid" --driver=integration_test/language_driver.dart \
     --target=integration_test/language_initial.dart --use-application-binary="$app" > "$RUNNER_TEMP/ocf-language-ipad-$trial.log" 2>&1; then
    # Do not copy raw diagnostic logs into artifact; only selected synthetic
    # receipt fields are retained. Infrastructure failure remains a failure.
    echo "Native diagnostic infrastructure failed for $trial; exact structured receipt incomplete." >&2
    exit 1
  fi
  test -s "$result/$trial.json"
  xcrun simctl terminate "$udid" "$id"
  xcrun simctl uninstall "$udid" "$id"
done
python3 "$helper/diagnostic.py" summarize --root "$root" --candidate-root "$candidate" --result "$result"
