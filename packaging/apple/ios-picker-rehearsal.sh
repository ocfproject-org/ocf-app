#!/usr/bin/env bash
# Simulator-only native UI probe, no real hardware, credentials or publication.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app &&
   "${GITHUB_REF:-}" == refs/heads/qa/apple-ocf-picker-selector-trace-20261226 &&
   "${RUNNER_OS:-}" == macOS ]]
test "$(git rev-parse HEAD)" = "$GITHUB_SHA"
readonly QA_PRODUCT_SHA=9b1ffda3998e5d5fc9af737e0d42a61fadb9ac36
test "$(git rev-parse HEAD^)" = "$QA_PRODUCT_SHA"
harness_root=$PWD
# No source or signer edits are admitted to this corrected harness.
python3 - "$QA_PRODUCT_SHA" <<'PYCODE'
import subprocess,sys
expected={'.github/workflows/apple-consolidated-picker-correction.yml','packaging/apple/ios-picker-rehearsal.sh','packaging/apple/ios_native_picker_probe.swift','packaging/apple/picker_selector_trace.py','packaging/apple/picker_trace_watch.py'}
actual=set(subprocess.check_output(['git','diff','--name-only',sys.argv[1],'HEAD'],text=True).splitlines())
assert actual==expected,actual
PYCODE
printf 'QA product %s; QA-only harness %s\n' "$QA_PRODUCT_SHA" "$GITHUB_SHA"
test "$(xcodebuild -version | head -1)" = 'Xcode 26.5'
test "$(xcodebuild -version | tail -1)" = 'Build version 17F42'
tmp=$(mktemp -d "$RUNNER_TEMP/ocf-ios-picker.XXXXXX")
udid=
id=org.ocfproject.ocfPreview
fixture_id=org.ocfproject.qaFixture
cleanup() {
  rc=$?
  trap - EXIT
  if [[ -n "$udid" ]]; then
    xcrun simctl terminate "$udid" "$id" >/dev/null 2>&1 || true
    xcrun simctl uninstall "$udid" "$fixture_id" >/dev/null 2>&1 || true
    xcrun simctl uninstall "$udid" "$id" >/dev/null 2>&1 || true
  fi
  rm -rf "$tmp"
  exit "$rc"
}
trap cleanup EXIT
git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$tmp/flutter"
test "$(git -C "$tmp/flutter" rev-parse HEAD)" = "$FLUTTER_REVISION"
export PATH="$tmp/flutter/bin:$PATH"
mkdir "$tmp/source"
git archive "$QA_PRODUCT_SHA" | tar -xf - -C "$tmp/source"
cd "$tmp/source"
python3 packaging/prepare-apple-regular-locale.py "$PWD" "$RUNNER_TEMP/apple-public/apple-ios-preview"
flutter pub get --enforce-lockfile
flutter build ios --debug --simulator --no-codesign --no-pub --build-name=0.1.0 --build-number="$QA_BUILD" \
  --dart-define=OCF_APPLE_LOCALE_PREVIEW=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true \
  --dart-define="OCF_APP_VERSION=$QA_VERSION" --dart-define="OCF_APP_BUILD=$QA_BUILD"
standard="$PWD/build/ios/iphonesimulator/Runner.app"
test "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$standard/Info.plist")" = "$id"
python3 packaging/regular-locale-payload.py --channel apple-ios-preview --app-revision "$QA_PRODUCT_SHA" --version-name "$QA_VERSION" --version-code "$QA_BUILD" verify-apple-tree "$standard/Frameworks/App.framework/flutter_assets"
udid=$(xcrun simctl list devices available --json | python3 packaging/select-apple-simulator.py)
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b
# Build our own separate, empty fixture supplier. Only that test fixture app,
# not OCF, exposes Documents to Files.
provider="$tmp/Fixture.app"
mkdir "$provider"
xcrun --sdk iphonesimulator swiftc -parse-as-library -target "$(uname -m)-apple-ios15.0-simulator" \
    -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -framework UIKit \
    packaging/apple/ios_fixture_provider.swift -o "$provider/Fixture"
python3 - "$provider/Info.plist" "$fixture_id" <<'PY'
import plistlib,sys
with open(sys.argv[1],"wb") as f:
    plistlib.dump({"CFBundleIdentifier":sys.argv[2],"CFBundleExecutable":"Fixture",
        "CFBundleName":"OCF QA Fixture","CFBundleDisplayName":"OCF QA Fixture",
        "CFBundlePackageType":"APPL","CFBundleShortVersionString":"1.0","CFBundleVersion":"1",
        "LSRequiresIPhoneOS":True,"MinimumOSVersion":"15.0","CFBundleSupportedPlatforms":["iPhoneSimulator"],
        "UIDeviceFamily":[1,2],"UIFileSharingEnabled":True,"LSSupportsOpeningDocumentsInPlace":True},f)
PY
codesign --force --sign - "$provider"
xcrun simctl install "$udid" "$provider"
xcrun simctl launch "$udid" "$fixture_id"
fixture_data=$(xcrun simctl get_app_container "$udid" "$fixture_id" data)
mkdir -p "$fixture_data/Documents"
fixture="$fixture_data/Documents/OCFQA24s.wav"
python3 - "$fixture" <<'PY'
import sys,wave
with wave.open("assets/starter/stereo-check-left.wav","rb") as src:
    channels,width,rate,_,comp,desc=src.getparams()
    assert channels==2 and rate>0 and comp=="NONE"
    payload=src.readframes(src.getnframes())
frames=24*rate
needed=frames*channels*width
with wave.open(sys.argv[1],"wb") as out:
    out.setparams((channels,width,rate,frames,comp,desc))
    out.writeframes((payload*(needed//len(payload)+1))[:needed])
PY
# Exactly one regular known external fixture, no other candidate media.
python3 - "$fixture" <<'PYCODE'
from pathlib import Path
import sys
fixture=Path(sys.argv[1]); assert fixture.is_file() and not fixture.is_symlink()
assert list(fixture.parent.iterdir()) == [fixture]
PYCODE
fixture_sha=$(shasum -a 256 "$fixture" | cut -d' ' -f1)
xcrun simctl terminate "$udid" "$fixture_id"
# Only the disposable test project adds a UI test target. Ordinary app code
# remains unchanged. Use the exact original standard app at the test plan path.
cp "$harness_root/packaging/apple/ios_native_picker_probe.swift" ios/RunnerTests/RunnerTests.swift
python3 - <<'PY'
from pathlib import Path
import re
p=Path("ios/Runner.xcodeproj/project.pbxproj")
s=p.read_text()
assert s.count("com.apple.product-type.bundle.unit-test")==1
s=s.replace("com.apple.product-type.bundle.unit-test","com.apple.product-type.bundle.ui-testing")
s,n=re.subn(r'^([ \t]*)TEST_HOST = .*?;$',r'\1TEST_TARGET_NAME = Runner;',s,flags=re.M)
assert n==3
s,n=re.subn(r'^[ \t]*BUNDLE_LOADER = .*?;\n','',s,flags=re.M)
assert n==3
p.write_text(s)
PY
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
  -destination "platform=iOS Simulator,id=$udid" -derivedDataPath "$tmp/derived" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build-for-testing
app="$tmp/derived/Build/Products/Debug-iphonesimulator/Runner.app"
test -d "$app"
mv "$app" "$tmp/test-build-only.app"
ditto "$standard" "$app"
python3 - "$standard" "$app" <<'PY'
from pathlib import Path
import hashlib,os,stat,sys
def rows(root):
    result={}
    for folder,dirs,files in os.walk(root,followlinks=False):
        for name in dirs+files:
            p=Path(folder)/name; key=str(p.relative_to(root)); mode=p.lstat().st_mode
            if stat.S_ISLNK(mode): result[key]=(mode,os.readlink(p))
            elif stat.S_ISREG(mode): result[key]=(mode,hashlib.sha256(p.read_bytes()).hexdigest())
            else: result[key]=(mode,)
    return result
a,b=map(lambda p:rows(Path(p)),sys.argv[1:])
assert a==b, "Standard Simulator app changed"
print("OCF_IOS_UNCHANGED_STANDARD_APP",len(a))
PY
# No real hardware capture. Enforce denied simulated microphone permission
# before the test. Failure to apply it aborts before touching Record.
xcrun simctl install "$udid" "$app"
xcrun simctl privacy "$udid" revoke microphone "$id"
run() {
  local method=$1
  xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug \
    -destination "platform=iOS Simulator,id=$udid" -derivedDataPath "$tmp/derived" \
    -parallel-testing-enabled NO -only-testing:"RunnerTests/AppleNativePickerProbe/$method" \
    -resultBundlePath "$tmp/$method.xcresult" test-without-building
}
status=0
# Fresh app install has not yet invoked the actual import staging path.
data=$(xcrun simctl get_app_container "$udid" "$id" data)
library="$data/Library/Application Support/$id"
test ! -e "$library/apple-intake"
test ! -e "$library/media/$fixture_sha.wav"
# Read-only debugger watcher is restricted to freshly installed ordinary
# Simulator app; all arguments and raw debugger output remain unprinted.
exact_runner_sha=$(shasum -a 256 "$app/Runner" | cut -d' ' -f1)
python3 "$harness_root/packaging/apple/picker_trace_watch.py" "$udid" "$exact_runner_sha" "$harness_root/packaging/apple/picker_selector_trace.py" "$tmp" &
watcher=$!
picker_status=0
run testManagedPickerCancelThenImport || picker_status=$?
# The traced user flow terminates its app process; let the bounded watcher
# collect literal markers before any later cold playback/locale tests.
wait "$watcher" || true
if [[ "$picker_status" == 0 ]]; then
  test "$(shasum -a 256 "$fixture" | cut -d' ' -f1)" = "$fixture_sha"
data=$(xcrun simctl get_app_container "$udid" "$id" data)
library="$data/Library/Application Support/$id"
python3 - "$library" "$fixture_sha" <<'PY'
from pathlib import Path
import hashlib,json,sys
root=Path(sys.argv[1])
sha=sys.argv[2]
f=root/"media"/(sha+".wav")
assert f.is_file() and hashlib.sha256(f.read_bytes()).hexdigest()==sha
meta=json.loads(Path(str(f)+".json").read_text())
assert meta["title"]=="OCFQA24s.wav"
assert meta["role"]=="signalBed"
assert abs(meta["seconds"]-24)<0.1
intake=root/"apple-intake"
assert not list(intake.glob("ocf-*.wav")), "Private intake should be consumed"
print("OCF_IOS_VERIFIED_MANAGED_BYTES_ROLE_DURATION_PASS")
PY
rm "$fixture"
test ! -e "$fixture"
  run testColdRetainedAndPlayingAfterExternalSourceRemoved || status=1
else
  status=1
  # Read-only exact synthetic evidence even if the rendered witness failed.
  # A newly created intake directory positively identifies native staging;
  # absence does not prove that a delegate callback did not occur.
  data=$(xcrun simctl get_app_container "$udid" "$id" data)
  library="$data/Library/Application Support/$id"
  python3 - "$library" "$fixture_sha" <<'PYCODE'
from pathlib import Path
import hashlib,json,sys
root=Path(sys.argv[1]); sha=sys.argv[2]
intake=root/"apple-intake"; media=root/"media"/(sha+".wav")
meta=Path(str(media)+".json")
same=media.is_file() and hashlib.sha256(media.read_bytes()).hexdigest()==sha
metadata=False
if meta.is_file():
    data=json.loads(meta.read_text())
    metadata=data.get("title")=="OCFQA24s.wav" and data.get("role")=="signalBed" and abs(data.get("seconds",0)-24)<0.1
print("OCF_IOS_RESULT_DIAGNOSTIC", "native_stage_dir",intake.is_dir(),"intake_files",len(list(intake.glob("ocf-*.wav"))),"managed_exact_sha",same,"managed_exact_metadata",metadata)
PYCODE
  echo "Native picker did not pass; cold playback not attempted."
fi
xcrun simctl privacy "$udid" revoke microphone "$id"
run testExplicitMicrophoneDenialKeepsPlaybackAvailable || status=1
data=$(xcrun simctl get_app_container "$udid" "$id" data)
library="$data/Library/Application Support/$id"
test ! -e "$library/recording-drafts"
run testMarkedLanguageChoicesAndColdPersistence || status=1
data=$(xcrun simctl get_app_container "$udid" "$id" data)
test "$(cat "$data/Library/Application Support/$id/app-language-v1.txt")" = english
python3 packaging/regular-locale-payload.py --channel apple-ios-preview --app-revision "$QA_PRODUCT_SHA" --version-name "$QA_VERSION" --version-code "$QA_BUILD" verify-apple-tree "$app/Frameworks/App.framework/flutter_assets"
[[ "$status" == 0 ]] || exit "$status"
printf 'Native Simulator file picker Cancel, exact managed import, cold source-absent playback and explicit denied microphone proof.\n' >> "$GITHUB_STEP_SUMMARY"
printf 'COMPLETE %s iOS native picker, managed bytes, cold playback clock, denied microphone and four-language cold persistence\n' "$QA_PRODUCT_SHA" > "$RUNNER_TEMP/ocf-ios-picker.proof"
