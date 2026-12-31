#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# One disposable hosted native target, exact head, no signing identities,
# release reservation, store credentials, accounts or artifact publication.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${GITHUB_REPOSITORY:-} == ocfproject-org/ocf-app && ${GITHUB_EVENT_NAME:-} == pull_request && ${RUNNER_OS:-} == macOS ]]
[[ ${EXPECTED_HEAD:?} =~ ^[0-9a-f]{40}$ && ( ${PLATFORM:?} == ios || $PLATFORM == macos ) ]]
root=$(git rev-parse --show-toplevel)
[[ $(git -C "$root" rev-parse HEAD) == "$EXPECTED_HEAD" ]]
# Verify exact held body marker on this edited event again before allocation.
python3 - "$GITHUB_EVENT_PATH" "$EXPECTED_HEAD" "$PLATFORM" "$root" <<'PYROUTE'
import importlib.util, json, os, sys
from pathlib import Path
path, head, platform, root = sys.argv[1:]
spec = importlib.util.spec_from_file_location('apple_route', Path(root)/'packaging/route-guided-apple-successor.py')
route = importlib.util.module_from_spec(spec)
spec.loader.exec_module(route)
selection = route.select(json.loads(Path(path).read_text()), os.environ.get('GITHUB_RUN_ATTEMPT'))
if not selection or selection['source'] != head or selection['platform'] != platform:
    raise SystemExit('Held: event does not match exact Apple native proof')
PYROUTE
[[ $(xcodebuild -version | head -1) == 'Xcode 26.5' && $(xcodebuild -version | tail -1) == 'Build version 17F42' ]]
if [[ $PLATFORM == ios ]]; then
  [[ $(uname -m) == x86_64 && $(xcrun --sdk iphonesimulator --show-sdk-version) == 26.5 ]]
else
  [[ $(uname -m) == arm64 && $(xcrun --sdk macosx --show-sdk-version) == 26.5 ]]
fi
[[ $(git -C "$RUNNER_TEMP/flutter-guided" rev-parse HEAD) == ae9b586f34a8443573f82ef57c3bf914a908cbf7 ]]
export PATH="$RUNNER_TEMP/flutter-guided/bin:$PATH" CI=true FLUTTER_SUPPRESS_ANALYTICS=true PYTHONDONTWRITEBYTECODE=1
command -v cmake >/dev/null
umask 077
tmp=$(mktemp -d "$RUNNER_TEMP/ocf-guided-apple-proof.XXXXXX")
receipt="$RUNNER_TEMP/ocf-guided-apple-host-receipt.json"
[[ ! -e $receipt ]]
udid=; macapp=
stop_macapp() {
  if [[ -z $macapp ]]; then return; fi
  python3 - "$macapp" <<'PYCLEAN'
import os,signal,subprocess,sys,time
exe=sys.argv[1]
def matching():
    rows=[]
    for row in subprocess.check_output(['ps','-axo','pid=,command='],text=True).splitlines():
        parts=row.strip().split(None,1)
        if len(parts)==2 and (parts[1]==exe or parts[1].startswith(exe+' ')):rows.append(int(parts[0]))
    return rows
for pid in matching():
    try: os.kill(pid,signal.SIGTERM)
    except ProcessLookupError: pass
for i in range(20):
    if not matching():break
    time.sleep(.25)
else:
    for pid in matching():
        try:os.kill(pid,signal.SIGKILL)
        except ProcessLookupError:pass
assert not matching(),'Disposable host still active'
PYCLEAN
}
cleanup() {
  # Simulator ID generated solely for this proof. Never access another.
  if [[ -n $udid ]]; then xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true; xcrun simctl delete "$udid" >/dev/null 2>&1 || true; fi
  # Match only the exact disposable app executable, never another app.
  stop_macapp || true
  rm -rf -- "$tmp"
}
trap 'rc=$?; trap - EXIT; cleanup; exit "$rc"' EXIT
cd "$root"
python3 -m unittest discover -s packaging/tests -p test_apple_guided_qualification.py
python3 packaging/apple/test-run-guided-host-drive.py
xcrun swiftc native/apple/GuidedVisualContract.swift packaging/apple/tests/GuidedVisualContractProbe.swift -o "$tmp/contract-probe"
"$tmp/contract-probe" | grep -x GUIDED_APPLE_CONTRACT_PASS
if [[ $PLATFORM == ios ]]; then
  xcrun simctl list runtimes -j > "$tmp/runtimes.json"
  runtime=$(python3 - "$tmp/runtimes.json" <<'PY'
import json,sys
rows=[r for r in json.load(open(sys.argv[1]))['runtimes'] if r['isAvailable'] and r['identifier']=='com.apple.CoreSimulator.SimRuntime.iOS-26-5'];assert len(rows)==1;print(rows[0]['identifier'])
PY
)
  xcrun simctl list devicetypes -j > "$tmp/types.json"
  model=$(python3 - "$tmp/types.json" <<'PY'
import json,sys
rows=[r for r in json.load(open(sys.argv[1]))['devicetypes'] if r['name']=='iPhone 17'];assert len(rows)==1;print(rows[0]['identifier'])
PY
)
  udid=$(xcrun simctl create OCF-Guided-Host-Disposable "$model" "$runtime")
  [[ $udid =~ ^[A-Fa-f0-9-]{36}$ ]]
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b
else
  # Hosted runner only; refuse a pre-existing ordinary container. Synthetic
  # proof roots are isolated in temporary directories and no user profile is read.
  test ! -e "$HOME/Library/Containers/org.ocfproject.ocfPreview"
  test ! -e "$HOME/Library/Application Support/org.ocfproject.ocfPreview"
fi
for phase in unmarked marked; do
  work="$tmp/$phase"; mkdir "$work"
  git -C "$root" archive "$EXPECTED_HEAD" | tar -xf - -C "$work"
  cd "$work"
  git apply --check packaging/apple/integration-test-dependencies.patch
  git apply packaging/apple/integration-test-dependencies.patch
  mkdir -p integration_test
  cp packaging/apple/apple_guided_host_test.dart.template integration_test/apple_guided_host_test.dart
  cp packaging/apple/apple_official_offline_driver.dart.template integration_test/apple_guided_host_driver.dart
  assetargs=(--unmarked)
  if [[ $phase == marked ]]; then
    python3 packaging/prepare-apple-guided-visual.py "$work" --host-proof
    assetargs=(--host-proof)
  fi
  lock=$(shasum -a 256 pubspec.lock); flutter pub get --enforce-lockfile
  [[ $(shasum -a 256 pubspec.lock) == "$lock" ]]
  flutter analyze --no-pub integration_test/apple_guided_host_test.dart
  target=integration_test/apple_guided_host_test.dart; driver=integration_test/apple_guided_host_driver.dart
  export OCF_PARITY_RECEIPT="$tmp/$phase.json"
  # macOS ships Bash 3.2: expanding an empty array under nounset exits.
  common=(--debug --no-pub --target="$target" --build-name=0.1.0 --build-number=9011)
  if [[ $phase == marked ]]; then
    common+=(--dart-define=OCF_MAIN_GUIDED_VISUALS=true --dart-define=OCF_APPLE_GUIDED_HOST_PROOF=true)
  fi
  if [[ $PLATFORM == ios ]]; then
    flutter build ios --simulator --no-codesign "${common[@]}"
    app="$work/build/ios/iphonesimulator/Runner.app"
    [[ -f "$app/Runner" && ! -e "$app/embedded.mobileprovision" ]]
    bundle=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist"); [[ $bundle == org.ocfproject.ocfPreview ]]
    python3 packaging/prepare-apple-guided-visual.py "$work" --verify-flutter-assets "$app/Frameworks/App.framework/flutter_assets" "${assetargs[@]}"
    xcrun simctl install "$udid" "$app"
    installed=$(xcrun simctl get_app_container "$udid" "$bundle" app)
    cmp -s "$app/Runner" "$installed/Runner"
    python3 packaging/prepare-apple-guided-visual.py "$work" --verify-flutter-assets "$installed/Frameworks/App.framework/flutter_assets" "${assetargs[@]}"
    # Match the existing exact-binary loopback driver path, avoiding simulator
    # log-stream VM discovery. This is an isolated hosted Simulator only.
    port=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
    xcrun simctl launch "$udid" "$bundle" --start-paused --enable-checked-mode --verify-entry-points --vm-service-host=127.0.0.1 --vm-service-port="$port" --disable-service-auth-codes
    ready=false; for _ in {1..90}; do if nc -z 127.0.0.1 "$port"; then ready=true; break; fi; sleep 1; done; [[ $ready == true ]]
    if ! python3 packaging/apple/run-guided-host-drive.py --log "$tmp/$phase-drive.log" -- flutter drive --debug --no-pub --keep-app-running -d "$udid" --use-existing-app="http://127.0.0.1:$port/" --timeout=900 --driver="$driver" --target="$target"; then
      # Only the fixed proof-only native checkpoints, not a raw Simulator log.
      xcrun simctl spawn "$udid" log show --last 10m --style compact --predicate 'eventMessage CONTAINS "OCF_GUIDED_PROOF"' 2>/dev/null | grep -oE 'OCF_GUIDED_PROOF (offline-rules (ready|unavailable) code=[0-9-]+|assets count=[0-9]+ available=(yes|no))' | tail -12 || true
      exit 1
    fi
    xcrun simctl terminate "$udid" "$bundle"
    xcrun simctl uninstall "$udid" "$bundle"
  else
    flutter build macos "${common[@]}"
    app="$work/build/macos/Build/Products/Debug/ocf_preview.app"
    macapp="$app/Contents/MacOS/ocf_preview"
    [[ -x "$macapp" ]]
    [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")" == org.ocfproject.ocfPreview ]]
    codesign --verify --deep --strict "$app"
    codesign --display --verbose=4 "$app" 2> "$tmp/signature-$phase.txt"
    grep -Fx 'Signature=adhoc' "$tmp/signature-$phase.txt"
    python3 packaging/prepare-apple-guided-visual.py "$work" --verify-flutter-assets "$app/Contents/Frameworks/App.framework/Resources/flutter_assets" "${assetargs[@]}"
    binary_before=$(shasum -a 256 "$macapp")
    python3 packaging/apple/run-guided-host-drive.py --log "$tmp/$phase-drive.log" -- flutter drive --debug --no-pub -d macos --use-application-binary="$app" --timeout=900 --driver="$driver" --target="$target"
    [[ $(shasum -a 256 "$macapp") == "$binary_before" ]]
    stop_macapp
    macapp=
  fi
  [[ -s $OCF_PARITY_RECEIPT ]]
done
cd "$root"
python3 packaging/apple/verify-guided-native-host-receipt.py "$tmp/unmarked.json" "$tmp/marked.json" "$PLATFORM" "$EXPECTED_HEAD" "$receipt"
[[ -s $receipt ]]
