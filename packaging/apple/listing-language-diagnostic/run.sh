#!/usr/bin/env bash
# Exact protected main only; three fresh native iPad app processes, no screenshots.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS && "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app && "${GITHUB_EVENT_NAME:-}" == workflow_dispatch && "${GITHUB_REF:-}" == refs/heads/main && "${GITHUB_REF_PROTECTED:-}" == true ]]
[[ "${SOURCE:?}" == 754dafaf077607460b30ebfcf5ee31a6c7514d5b && "${BUILD:?}" == 329 && "${SLOT:?}" == ipad-13 ]]
root=$(git rev-parse --show-toplevel)
helper="$root/packaging/apple/listing-language-diagnostic"
candidate="$root/listing-proof-candidate"
work="$RUNNER_TEMP/ocf-language-ipad-product";result="$RUNNER_TEMP/ocf-language-ipad-result"
logs="$RUNNER_TEMP/ocf-language-ipad-logs"
umask 077
mkdir "$work" "$result" "$logs"
chmod 700 "$work" "$result" "$logs"
export PYTHONDONTWRITEBYTECODE=1
budget_end=$(python3 - "$helper" <<'BUDGET'
import sys,time
sys.path.insert(0,sys.argv[1])
from native_steps import RUN_BUDGET_SECONDS
print(time.monotonic()+RUN_BUDGET_SECONDS)
BUDGET
)
run_step() {
  python3 "$helper/native_steps.py" --result "$result" --logs "$logs" --budget-end "$budget_end" "$@"
}
udid=''
creation_started=false
[[ "$GITHUB_RUN_ID" =~ ^[0-9]+$ && "$GITHUB_RUN_ATTEMPT" =~ ^[0-9]+$ ]]
simulator_name="OCF exact .329 iPad language diagnostic $GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT-$(python3 -c 'import uuid; print(uuid.uuid4())')"
cleanup_device() {
  local status=0 recovered=''
  # A timed-out create may have completed at the simulator service without
  # returning a UUID. Recover only the exact, uniquely named synthetic device.
  if [[ "$creation_started" == true && -z "$udid" ]]; then
    recovered=$(run_step simulator-resolve-owned python3 - "$simulator_name" <<'RESOLVE'
import json,re,subprocess,sys
devices=json.loads(subprocess.check_output(['xcrun','simctl','list','devices','-j']))
matches=[d['udid'] for rows in devices['devices'].values() for d in rows
         if d['name']==sys.argv[1]]
assert len(matches)<=1
if matches:
    assert re.fullmatch(r'[0-9A-Fa-f-]{36}',matches[0])
    print(matches[0])
else:
    print('not-created')
RESOLVE
    ) || status=1
    if [[ "$recovered" =~ ^[0-9A-Fa-f-]{36}$ ]]; then
      udid="$recovered"
    elif [[ "$recovered" != not-created ]]; then
      status=1  # Unknown identity: never delete any unrelated simulator.
    fi
  fi
  # This simulator belongs only to the current diagnostic. Each cleanup
  # command is independently bounded, even when the run budget expired.
  if [[ -n "$udid" ]]; then
    run_step simulator-shutdown xcrun simctl shutdown "$udid" || status=1
    run_step simulator-delete xcrun simctl delete "$udid" || status=1
    udid=''
  fi
  creation_started=false
  return "$status"
}
cleanup_exit() {
  local original=$? cleanup_status=0
  trap - EXIT
  cleanup_device || cleanup_status=1
  if (( original == 0 && cleanup_status != 0 )); then original=1; fi
  exit "$original"
}
trap cleanup_exit EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
run_step native-admission python3 "$helper/diagnostic.py" native --root "$root" --candidate-root "$candidate"
run_step extract-exact-source bash -c 'set -euo pipefail; git -C "$1" archive "$2" | tar -xf - -C "$3"' _ "$root" "$SOURCE" "$work"
cd "$work"
channel=apple-ios-production
run_step prepare-production python3 packaging/apple/prepare-production.py "$work" "$RUNNER_TEMP/apple-listing-public/$channel" "$channel" "$SOURCE" "$BUILD"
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
run_step pub-get flutter pub get --enforce-lockfile
[[ "$before" == "$(shasum -a 256 pubspec.lock)" ]]
run_step analyze flutter analyze --no-pub integration_test/language_initial.dart integration_test/language_driver.dart integration_test/observed_language_store.dart integration_test/language_witness.dart
selection=$(run_step select-simulator python3 "$candidate/packaging/apple/listing-capture/capture.py" --select-simulator ipad-13)
IFS=$'\t' read -r type runtime name <<< "$selection"
[[ -n "$type" && -n "$runtime" && -n "$name" ]]
creation_started=true
created=$(run_step simulator-create xcrun simctl create "$simulator_name" "$type" "$runtime")
[[ "$created" =~ ^[0-9A-Fa-f-]{36}$ ]]
udid="$created"
run_step simulator-boot xcrun simctl boot "$udid"
run_step simulator-bootstatus xcrun simctl bootstatus "$udid" -b
run_step build-debug-simulator flutter build ios --simulator --debug --no-codesign --no-pub --build-name=0.1.0 --build-number="$BUILD" --target=integration_test/language_initial.dart \
  --dart-define=OCF_APPLE_PRODUCTION=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true --dart-define=OCF_LISTING_LANGUAGE_DIAGNOSTIC=true \
  --dart-define="OCF_APP_VERSION=0.1.0-alpha.$BUILD" --dart-define="OCF_APP_BUILD=$BUILD"
app="$work/build/ios/iphonesimulator/Runner.app";id=org.ocfproject.ocf
[[ ! -e "$app/embedded.mobileprovision" ]]
assets="$app/Frameworks/App.framework/flutter_assets"
run_step verify-native-locale python3 packaging/regular-locale-payload.py --channel "$channel" --app-revision "$SOURCE" --version-name "0.1.0-alpha.$BUILD" --version-code "$BUILD" verify-apple-tree "$assets"
run_step native-identity python3 - "$result" "$SOURCE" "$GITHUB_SHA" "$BUILD" "$name" "$runtime" "$app" "$assets" "$(git -C "$candidate" rev-parse HEAD)" <<'PY'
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
  run_step "$trial-install" xcrun simctl install "$udid" "$app"
  data=$(run_step "$trial-container" xcrun simctl get_app_container "$udid" "$id" data)
  [[ "$data" == /* && -d "$data" && ! -L "$data" ]]
  profile="$data/Library/Application Support/$id"
  [[ ! -e "$profile" && ! -L "$profile" ]]
  export OCF_LANGUAGE_DIAGNOSTIC_RECEIPT="$result/$trial.json"
  export OCF_LANGUAGE_DIAGNOSTIC_DRIVER_PROGRESS="$result/driver-$trial.json"
  export OCF_LANGUAGE_DIAGNOSTIC_TRIAL="$trial"
  # Only the bounded synthetic stage/driver receipts are retained. Raw command
  # output stays outside the artifact; no partial command or receipt is a pass.
  run_step "$trial-drive" flutter drive --debug --no-pub --keep-app-running -d "$udid" --driver=integration_test/language_driver.dart \
     --target=integration_test/language_initial.dart --use-application-binary="$app"
  test -s "$result/$trial.json"
  run_step "$trial-terminate" xcrun simctl terminate "$udid" "$id"
  run_step "$trial-uninstall" xcrun simctl uninstall "$udid" "$id"
done
cleanup_device
trap - EXIT
python3 "$helper/diagnostic.py" summarize --root "$root" --candidate-root "$candidate" --result "$result"
