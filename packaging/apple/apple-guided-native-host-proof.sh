#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# One disposable hosted native target, exact head, no signing identities,
# release reservation, store credentials, accounts or artifact publication.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${GITHUB_REPOSITORY:-} == ocfproject-org/ocf-app && ${GITHUB_EVENT_NAME:-} == pull_request && ${RUNNER_OS:-} == macOS ]]
[[ ${EXPECTED_HEAD:?} =~ ^[0-9a-f]{40}$ && ( ${PLATFORM:?} == ios || $PLATFORM == macos ) ]]
[[ ${PROOF_PHASE:?} == unmarked || $PROOF_PHASE == marked ]]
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
  [[ $(uname -m) == arm64 && $(xcrun --sdk iphonesimulator --show-sdk-version) == 26.5 ]]
else
  [[ $(uname -m) == arm64 && $(xcrun --sdk macosx --show-sdk-version) == 26.5 ]]
fi
[[ $(git -C "$RUNNER_TEMP/flutter-guided" rev-parse HEAD) == ae9b586f34a8443573f82ef57c3bf914a908cbf7 ]]
export PATH="$RUNNER_TEMP/flutter-guided/bin:$PATH" CI=true FLUTTER_SUPPRESS_ANALYTICS=true PYTHONDONTWRITEBYTECODE=1
command -v cmake >/dev/null
umask 077
tmp=$(mktemp -d "$RUNNER_TEMP/ocf-guided-apple-proof.XXXXXX")
receipt="$RUNNER_TEMP/ocf-guided-apple-$PROOF_PHASE-phase.json"
progress="$RUNNER_TEMP/ocf-guided-apple-$PROOF_PHASE-progress.json"
[[ ! -e $receipt && ! -e $progress ]]
udid=; macapp=
phase_command() {
  local operation=$1; shift
  python3 "$root/packaging/apple/bounded-guided-host-command.py" --phase "$PROOF_PHASE" --operation "$operation" --log "$tmp/$operation.log" --progress "$progress" -- "$@"
}
phase_output() {
  local operation=$1 output=$2; shift 2
  python3 "$root/packaging/apple/bounded-guided-host-command.py" --phase "$PROOF_PHASE" --operation "$operation" --log "$tmp/$operation.log" --output "$output" --progress "$progress" -- "$@"
}
cleanup_command() {
  local operation=$1; shift
  # Cleanup must not depend on an intact progress journal.
  python3 "$root/packaging/apple/bounded-guided-host-command.py" --phase "$PROOF_PHASE" --operation "$operation" --log "$tmp/$operation.log" -- "$@"
}
driver_checkpoint() {
  python3 "$root/packaging/apple/bounded-guided-host-command.py" --phase "$PROOF_PHASE" --operation driver --progress "$progress" --checkpoint "$1"
}
stop_macapp() {
  if [[ -z $macapp ]]; then return; fi
  python3 - "$macapp" <<'PYCLEAN'
import os,signal,subprocess,sys,time
exe=sys.argv[1]
def matching():
    rows=[]
    for row in subprocess.check_output(['ps','-axo','pid=,command='],text=True,timeout=5).splitlines():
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
  # A timed-out create may have emitted its own exact ID before exit.
  if [[ -z $udid && -f "$tmp/udid.txt" ]]; then
    candidate=$(cat "$tmp/udid.txt"); if [[ $candidate =~ ^[A-Fa-f0-9]{8}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{12}$ ]]; then udid=$candidate; fi
  fi
  if [[ -n $udid ]]; then cleanup_command shutdown xcrun simctl shutdown "$udid" || true; cleanup_command delete xcrun simctl delete "$udid" || true; fi
  # Match only the exact disposable app executable, never another app.
  stop_macapp || true
  rm -rf -- "$tmp"
}
trap 'rc=$?; trap - EXIT; cleanup; exit "$rc"' EXIT
cd "$root"
python3 -m unittest discover -s packaging/tests -p test_apple_guided_qualification.py
python3 packaging/apple/test-run-guided-host-drive.py
phase_command swift-contract xcrun swiftc native/apple/GuidedVisualContract.swift packaging/apple/tests/GuidedVisualContractProbe.swift -o "$tmp/contract-probe"
"$tmp/contract-probe" | grep -x GUIDED_APPLE_CONTRACT_PASS
# A shallow Flutter clone has not initialized the Dart SDK, tool snapshot or
# Apple engine artifacts. Time these distinct actual operations before app
# resolution, with no live simulator consuming runner resources. The app's
# own locked dependency command and unchanged lock hash remain mandatory.
phase_command sdk-bootstrap flutter --version
if [[ $PLATFORM == ios ]]; then
  phase_command sdk-precache flutter precache --ios
else
  phase_command sdk-precache flutter precache --macos
fi
if [[ $PLATFORM == macos ]]; then
  # Hosted runner only; refuse a pre-existing ordinary container. Synthetic
  # proof roots are isolated in temporary directories and no user profile is read.
  test ! -e "$HOME/Library/Containers/org.ocfproject.ocfPreview"
  test ! -e "$HOME/Library/Application Support/org.ocfproject.ocfPreview"
fi
phase=$PROOF_PHASE
# Separate actual hosted runner, worktree, simulator and phase receipt.
for phase in "$PROOF_PHASE"; do
  work="$tmp/$phase"; mkdir "$work"
  phase_command archive bash -o pipefail -c 'git -C "$1" archive "$2" | tar -xf - -C "$3"' -- "$root" "$EXPECTED_HEAD" "$work"
  cd "$work"
  if [[ -f packaging/audio-sources/prepare-mega-apple-package.sh ]]; then
    target=macos-host; if [[ "$PLATFORM" == ios ]]; then target=ios-simulator; fi
    if [[ "$phase" == marked && -d "$tmp/unmarked/native/audio_sources/staged-mega-sdk" ]]; then
      cp -R "$tmp/unmarked/native/audio_sources/staged-mega-sdk" native/audio_sources/
      cp -R "$tmp/unmarked/native/audio_sources/apple/GeneratedSDKNotices" native/audio_sources/apple/
    fi
    bash packaging/audio-sources/prepare-mega-apple-package.sh "$PWD" "$target"
  fi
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
  lock=$(shasum -a 256 pubspec.lock); phase_command dependencies flutter pub get --enforce-lockfile
  [[ $(shasum -a 256 pubspec.lock) == "$lock" ]]
  phase_command analyze flutter analyze --no-pub integration_test/apple_guided_host_test.dart
  target=integration_test/apple_guided_host_test.dart; driver=integration_test/apple_guided_host_driver.dart
  export OCF_PARITY_RECEIPT="$tmp/$phase.json"
  # macOS ships Bash 3.2: expanding an empty array under nounset exits.
  common=(--debug --no-pub --target="$target" --build-name=0.1.0 --build-number=9011)
  if [[ $phase == marked ]]; then
    common+=(--dart-define=OCF_MAIN_GUIDED_VISUALS=true --dart-define=OCF_APPLE_GUIDED_HOST_PROOF=true)
  fi
  if [[ $PLATFORM == ios ]]; then
    # Both independent hosted jobs built successfully but timed out in
    # cold boot readiness afterward. Prove the same owned Simulator is
    # boot-ready before spending another full Xcode build on an unusable host.
    # Same one-shot CoreSimulator inventory as the successful ARM64 listing
    # capture; allow cold enumeration its existing 180-second bound.
    phase_output list-runtimes "$tmp/runtimes.json" xcrun simctl list --json
    runtime=$(python3 - "$tmp/runtimes.json" <<'PY'
import json,sys
rows=[r for r in json.load(open(sys.argv[1]))['runtimes'] if r['isAvailable'] and r['identifier']=='com.apple.CoreSimulator.SimRuntime.iOS-26-5'];assert len(rows)==1;print(rows[0]['identifier'])
PY
)
    model=$(python3 - "$tmp/runtimes.json" <<'PY'
import json,sys
rows=[r for r in json.load(open(sys.argv[1]))['devicetypes'] if r['name']=='iPhone 17'];assert len(rows)==1;print(rows[0]['identifier'])
PY
)
    phase_output create "$tmp/udid.txt" xcrun simctl create OCF-Guided-Host-Disposable "$model" "$runtime"
    udid=$(cat "$tmp/udid.txt")
    [[ $udid =~ ^[A-Fa-f0-9]{8}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{12}$ ]]
    phase_command boot xcrun simctl boot "$udid"
    phase_command boot-ready xcrun simctl bootstatus "$udid" -b
    phase_command build flutter build ios --simulator --no-codesign "${common[@]}"
    app="$work/build/ios/iphonesimulator/Runner.app"
    [[ -f "$app/Runner" && ! -e "$app/embedded.mobileprovision" ]]
    bundle=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist"); [[ $bundle == org.ocfproject.ocfPreview ]]
    python3 packaging/prepare-apple-guided-visual.py "$work" --verify-flutter-assets "$app/Frameworks/App.framework/flutter_assets" "${assetargs[@]}"
    phase_command install xcrun simctl install "$udid" "$app"
    phase_output installed-container "$tmp/installed.txt" xcrun simctl get_app_container "$udid" "$bundle" app
    installed=$(cat "$tmp/installed.txt")
    cmp -s "$app/Runner" "$installed/Runner"
    python3 packaging/prepare-apple-guided-visual.py "$work" --verify-flutter-assets "$installed/Frameworks/App.framework/flutter_assets" "${assetargs[@]}"
    # Match the existing exact-binary loopback driver path, avoiding simulator
    # log-stream VM discovery. This is an isolated hosted Simulator only.
    port=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
    phase_command launch xcrun simctl launch "$udid" "$bundle" --start-paused --enable-checked-mode --verify-entry-points --vm-service-host=127.0.0.1 --vm-service-port="$port" --disable-service-auth-codes
    ready=false; for _ in {1..90}; do if nc -z 127.0.0.1 "$port"; then ready=true; break; fi; sleep 1; done; [[ $ready == true ]]
    driver_checkpoint start
    if ! python3 packaging/apple/run-guided-host-drive.py --log "$tmp/$phase-drive.log" -- flutter drive --debug --no-pub --keep-app-running -d "$udid" --use-existing-app="http://127.0.0.1:$port/" --timeout=900 --driver="$driver" --target="$target"; then
      driver_checkpoint fail
      # Only the fixed proof-only native checkpoints, not a raw Simulator log.
      if phase_output native-log "$tmp/native-log.txt" xcrun simctl spawn "$udid" log show --last 10m --style compact --predicate 'eventMessage CONTAINS "OCF_GUIDED_PROOF"'; then
        grep -oE 'OCF_GUIDED_PROOF (offline-rules (ready|unavailable) code=[0-9-]+|assets count=[0-9]+ available=(yes|no)|stage=(waiting-rules|starting-navigation|response-accepted|document-finished|initializing|native-ready))' "$tmp/native-log.txt" | tail -64 || true
      fi
      exit 1
    fi
    driver_checkpoint pass
    phase_command terminate xcrun simctl terminate "$udid" "$bundle"
    phase_command uninstall xcrun simctl uninstall "$udid" "$bundle"
  else
    phase_command build flutter build macos "${common[@]}"
    app="$work/build/macos/Build/Products/Debug/ocf_preview.app"
    macapp="$app/Contents/MacOS/ocf_preview"
    [[ -x "$macapp" ]]
    [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")" == org.ocfproject.ocfPreview ]]
    codesign --verify --deep --strict "$app"
    codesign --display --verbose=4 "$app" 2> "$tmp/signature-$phase.txt"
    grep -Fx 'Signature=adhoc' "$tmp/signature-$phase.txt"
    # Check the signed debug artifact, not merely the project entitlement file.
    # Never print raw entitlements or signature identities. The renderer still
    # uses its immutable local scheme, CSP and native request-deny rules.
    codesign -d --entitlements :- "$app" > "$tmp/entitlements-$phase.plist" 2>/dev/null
    python3 packaging/apple/verify-guided-macos-host-entitlements.py "$tmp/entitlements-$phase.plist"
    python3 packaging/prepare-apple-guided-visual.py "$work" --verify-flutter-assets "$app/Contents/Frameworks/App.framework/Resources/flutter_assets" "${assetargs[@]}"
    binary_before=$(shasum -a 256 "$macapp")
    driver_checkpoint start
    if python3 packaging/apple/run-guided-host-drive.py --log "$tmp/$phase-drive.log" -- flutter drive --debug --no-pub -d macos --use-application-binary="$app" --timeout=900 --driver="$driver" --target="$target"; then
      driver_checkpoint pass
    else
      driver_checkpoint fail; exit 1
    fi
    [[ $(shasum -a 256 "$macapp") == "$binary_before" ]]
    stop_macapp
    macapp=
  fi
  [[ -s $OCF_PARITY_RECEIPT ]]
done
cd "$root"
python3 packaging/apple/verify-guided-native-host-phase.py phase "$tmp/$PROOF_PHASE.json" "$PLATFORM" "$EXPECTED_HEAD" "$PROOF_PHASE" "$GITHUB_RUN_ID" "$GITHUB_RUN_ATTEMPT" "$receipt"
[[ -s $receipt ]]
