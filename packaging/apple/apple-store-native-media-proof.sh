#!/usr/bin/env bash
# Credential-free hosted media proof. Not a distribution or platform release gate override.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${GITHUB_REPOSITORY:-} == ocfproject-org/ocf-app && ${GITHUB_EVENT_NAME:-} == pull_request && ${RUNNER_OS:-} == macOS && ${GITHUB_RUN_ATTEMPT:-} == 1 ]]
[[ ${PLATFORM:?} == ios || $PLATFORM == macos ]]
root=$(git rev-parse --show-toplevel)
[[ $(git -C "$root" rev-parse HEAD) == "${EXPECTED_HEAD:?}" ]]
source=548f10a2c9c5435357e1c8f3b89cc8282fb9c1e2
[[ $(git -C "$root" rev-parse v0.1.0-alpha.362) == "$source" ]]
python3 - "$GITHUB_EVENT_PATH" "$EXPECTED_HEAD" <<'PY'
import json,sys
p=json.load(open(sys.argv[1]))['pull_request']
assert p['draft'] and p['head']['sha']==sys.argv[2] and p['head']['repo']['full_name']=='ocfproject-org/ocf-app' and p['head']['ref']=='supervisor/apple-store-native-media-proof-20270101'
PY
umask 077
tmp=$(mktemp -d "$RUNNER_TEMP/ocf-store-media.XXXXXX")
udid=
cleanup(){ if [[ -n $udid ]]; then xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true; xcrun simctl delete "$udid" >/dev/null 2>&1 || true; fi; rm -rf -- "$tmp"; }
trap cleanup EXIT
work="$tmp/product"; mkdir "$work"
git -C "$root" archive "$source" | tar -xf - -C "$work"
cd "$work"
git apply --check packaging/apple/integration-test-dependencies.patch
git apply packaging/apple/integration-test-dependencies.patch
mkdir -p integration_test
cp "$root/packaging/apple/apple_store_native_media_test.dart.template" integration_test/apple_store_native_media_test.dart
cp packaging/apple/apple_official_offline_driver.dart.template integration_test/apple_store_native_media_driver.dart
lock=$(shasum -a 256 pubspec.lock); flutter pub get --enforce-lockfile; [[ $(shasum -a 256 pubspec.lock) == "$lock" ]]
flutter analyze --no-pub integration_test/apple_store_native_media_test.dart
target=integration_test/apple_store_native_media_test.dart; driver=integration_test/apple_store_native_media_driver.dart
common=(--debug --no-pub --target="$target" --build-name=0.1.0 --build-number=9012 --dart-define=OCF_APPLE_STORE_MEDIA_PROOF=true)
bundle=org.ocfproject.ocfPreview
if [[ $PLATFORM == ios ]]; then
  [[ $(uname -m) == x86_64 && $(xcrun --sdk iphonesimulator --show-sdk-version) == 26.5 ]]
  runtime=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x["identifier"] for x in json.load(sys.stdin)["runtimes"] if x["isAvailable"] and x["identifier"]=="com.apple.CoreSimulator.SimRuntime.iOS-26-5"]; assert len(r)==1;print(r[0])')
  model=$(xcrun simctl list devicetypes -j | python3 -c 'import json,sys; r=[x["identifier"] for x in json.load(sys.stdin)["devicetypes"] if x["name"]=="iPhone 17"]; assert len(r)==1;print(r[0])')
  udid=$(xcrun simctl create OCF-Store-Media-Disposable "$model" "$runtime"); [[ $udid =~ ^[A-Fa-f0-9-]{36}$ ]]
  xcrun simctl boot "$udid"; xcrun simctl bootstatus "$udid" -b
  flutter build ios --simulator --no-codesign "${common[@]}"
  app="$work/build/ios/iphonesimulator/Runner.app"
  [[ $(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist") == "$bundle" && ! -e "$app/embedded.mobileprovision" ]]
  xcrun simctl install "$udid" "$app"
  installed=$(xcrun simctl get_app_container "$udid" "$bundle" app); cmp -s "$app/Runner" "$installed/Runner"
  for phase in initial cold; do
    export OCF_PARITY_RECEIPT="$tmp/$phase.json"
    port=$(python3 -c 'import socket;s=socket.socket();s.bind(("127.0.0.1",0)); print(s.getsockname()[1]);s.close()')
    xcrun simctl launch "$udid" "$bundle" --start-paused --enable-checked-mode --verify-entry-points --vm-service-host=127.0.0.1 --vm-service-port="$port" --disable-service-auth-codes
    ready=false; for _ in {1..90}; do if nc -z 127.0.0.1 "$port"; then ready=true; break; fi; sleep 1; done; [[ $ready == true ]]
    python3 "$root/packaging/apple/run-guided-host-drive.py" --log "$tmp/$phase-drive.log" -- flutter drive --debug --no-pub --keep-app-running -d "$udid" --use-existing-app="http://127.0.0.1:$port/" --timeout=900 --driver="$driver" --target="$target"
    xcrun simctl terminate "$udid" "$bundle"
    [[ -s $OCF_PARITY_RECEIPT ]]
  done
else
  [[ $(uname -m) == arm64 && $(xcrun --sdk macosx --show-sdk-version) == 26.5 ]]
  test ! -e "$HOME/Library/Containers/$bundle"; test ! -e "$HOME/Library/Application Support/$bundle"
  flutter build macos "${common[@]}"
  app="$work/build/macos/Build/Products/Debug/ocf_preview.app"
  [[ $(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist") == "$bundle" ]]
  codesign --verify --deep --strict "$app"
  binary="$app/Contents/MacOS/ocf_preview"; before=$(shasum -a 256 "$binary")
  for phase in initial cold; do
    export OCF_PARITY_RECEIPT="$tmp/$phase.json"
    python3 "$root/packaging/apple/run-guided-host-drive.py" --log "$tmp/$phase-drive.log" -- flutter drive --debug --no-pub -d macos --use-application-binary="$app" --timeout=900 --driver="$driver" --target="$target"
    [[ $(shasum -a 256 "$binary") == "$before" && -s $OCF_PARITY_RECEIPT ]]
    # The existing driver must have stopped its exact test app, not a second copy.
    ! pgrep -f "^$binary($| )" >/dev/null
  done
fi
python3 - "$tmp" "$RUNNER_TEMP/ocf-store-media-proof.json" "$PLATFORM" "$source" "$EXPECTED_HEAD" <<'PY'
import json,sys,os
from pathlib import Path
root,out,platform,source,head=sys.argv[1:];rows={}
for phase in ('initial','cold'):
    p=Path(root)/f'{phase}.json';v=json.loads(p.read_text());assert v['schema']==1 and v['phase']==phase and v['platform']==platform
    assert all(v[x] is True for x in ('nativeDataRoot','sameBytes','independentLibraryReopen','nativePlaybackClock','completed'))
    assert v['managedImport']==(phase=='initial') and v['coldProcessReopen']==(phase=='cold')
    assert all(v[x] is False for x in ('systemPicker','recording','physical'))
    rows[phase]=v
Path(out).write_text(json.dumps({'schema':1,'source':source,'workflow_head':head,'run':os.environ['GITHUB_RUN_ID'],'platform':platform,'build':362,'phases':rows,'distributionAuthorized':False},sort_keys=True))
PY
