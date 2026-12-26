#!/usr/bin/env bash
# Standalone synthetic reference comparison, no product build or signing key.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${GITHUB_REPOSITORY:-} == ocfproject-org/ocf-app && ${GITHUB_REF:-} == refs/heads/qa/apple-native-picker-reference-cancel-20261226 && ${RUNNER_OS:-} == macOS ]]
test "$(git rev-parse HEAD)" = "$GITHUB_SHA"
readonly PRODUCT=9b1ffda3998e5d5fc9af737e0d42a61fadb9ac36
test "$(git rev-parse HEAD^)" = "$PRODUCT"
test "$(xcodebuild -version | head -1)" = 'Xcode 26.5'
test "$(xcodebuild -version | tail -1)" = 'Build version 17F42'
# No product or native source mutation in this comparison.
python3 - "$PRODUCT" <<'PY'
import subprocess,sys
changed=set(subprocess.check_output(['git','diff','--name-only',sys.argv[1],'HEAD'],text=True).splitlines())
assert changed=={'.github/workflows/apple-reference-picker-rehearsal.yml','packaging/apple/reference-picker-rehearsal.sh','packaging/apple/reference-picker-project.py','packaging/apple/reference_picker_app.swift','packaging/apple/reference_picker_ui.swift'},changed
PY
work=$(mktemp -d "$RUNNER_TEMP/ocf-reference-picker.XXXXXX")
udid=
fixture_id=org.ocfproject.qaFixture
ref_id=org.ocfproject.qaReferencePicker
cleanup(){ rc=$?; trap - EXIT; if [[ -n "$udid" ]];then xcrun simctl terminate "$udid" "$fixture_id" >/dev/null 2>&1||true;xcrun simctl uninstall "$udid" "$fixture_id" >/dev/null 2>&1||true;xcrun simctl uninstall "$udid" "$ref_id" >/dev/null 2>&1||true;fi;rm -rf "$work";exit "$rc"; }
trap cleanup EXIT
udid=$(xcrun simctl list devices available --json | python3 packaging/select-apple-simulator.py)
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b
provider="$work/Fixture.app";mkdir "$provider"
xcrun --sdk iphonesimulator swiftc -parse-as-library -target "$(uname -m)-apple-ios15.0-simulator" -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -framework UIKit packaging/apple/ios_fixture_provider.swift -o "$provider/Fixture"
python3 - "$provider/Info.plist" "$fixture_id" <<'PY'
import plistlib,sys
with open(sys.argv[1],"wb") as f:
    plistlib.dump({"CFBundleIdentifier":sys.argv[2],"CFBundleExecutable":"Fixture","CFBundleName":"OCF QA Fixture","CFBundleDisplayName":"OCF QA Fixture","CFBundlePackageType":"APPL","CFBundleShortVersionString":"1.0","CFBundleVersion":"1","LSRequiresIPhoneOS":True,"MinimumOSVersion":"15.0","CFBundleSupportedPlatforms":["iPhoneSimulator"],"UIDeviceFamily":[1,2],"UIFileSharingEnabled":True,"LSSupportsOpeningDocumentsInPlace":True},f)
PY
codesign --force --sign - "$provider"
xcrun simctl install "$udid" "$provider"
xcrun simctl launch "$udid" "$fixture_id"
fixture_data=$(xcrun simctl get_app_container "$udid" "$fixture_id" data)
mkdir -p "$fixture_data/Documents"
fixture="$fixture_data/Documents/OCFQA24s.wav"
python3 - "$fixture" <<'PY'
import sys,wave
from pathlib import Path
with wave.open('assets/starter/stereo-check-left.wav','rb') as src:
    channels,width,rate,_,comp,desc=src.getparams();assert channels==2 and rate>0 and comp=='NONE';payload=src.readframes(src.getnframes())
frames=24*rate;needed=frames*channels*width
with wave.open(sys.argv[1],'wb') as out:
    out.setparams((channels,width,rate,frames,comp,desc));out.writeframes((payload*(needed//len(payload)+1))[:needed])
assert list(Path(sys.argv[1]).parent.iterdir())==[Path(sys.argv[1])]
PY
fixture_sha=$(shasum -a 256 "$fixture" | cut -d' ' -f1)
xcrun simctl terminate "$udid" "$fixture_id"
python3 packaging/apple/reference-picker-project.py "$work"
python3 - "$work/Reference.swift" "$fixture_sha" <<'PY'
from pathlib import Path
import sys
s=Path('packaging/apple/reference_picker_app.swift').read_text();assert s.count('__REFERENCE_FIXTURE_SHA__')==1
Path(sys.argv[1]).write_text(s.replace('__REFERENCE_FIXTURE_SHA__',sys.argv[2]))
PY
cp packaging/apple/reference_picker_ui.swift "$work/ReferenceUITests.swift"
status=0
xcodebuild -project "$work/Reference.xcodeproj" -scheme Reference -configuration Debug -destination "platform=iOS Simulator,id=$udid" -derivedDataPath "$work/derived" -parallel-testing-enabled NO CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= -resultBundlePath "$work/reference.xcresult" test | tee "$work/reference.log" || status=$?
test "$(shasum -a 256 "$fixture" | cut -d' ' -f1)" = "$fixture_sha"
[[ "$status" == 0 ]] || exit "$status"
grep -Fq OCF_REFERENCE_CANCEL_DELEGATE_PASS "$work/reference.log"
grep -Fq OCF_REFERENCE_SELECTED_DELEGATE_SCOPED_SHA_PASS "$work/reference.log"
printf '%s\n' "REFERENCE_NATIVE_PICKER_COMPLETE $PRODUCT" > "$RUNNER_TEMP/ocf-reference-picker.proof"
