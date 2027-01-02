#!/usr/bin/env bash
[[ ${GITHUB_ACTIONS:-} == true && ${GITHUB_REPOSITORY:-} == ocfproject-org/ocf-app && ${GITHUB_EVENT_NAME:-} == pull_request && ${RUNNER_OS:-} == macOS && ${GITHUB_RUN_ATTEMPT:-} == 1 ]] || exit 1
set -euo pipefail
test "$(git rev-parse HEAD)" = "$EXPECTED_HEAD"
control="$PWD"
test "$(git rev-parse v0.1.0-alpha.362)" = 548f10a2c9c5435357e1c8f3b89cc8282fb9c1e2
test "$(xcodebuild -version | head -1)" = "Xcode 26.5"
test "$(xcodebuild -version | tail -1)" = "Build version 17F42"
# The release guard tests read HEAD; the later build intentionally has no .git.
tmp=$(mktemp -d "$RUNNER_TEMP/ocf-macos-release-sandbox.XXXXXX")
pid=
fixture=/tmp/ocf-native-picker-acceptance.wav
moved=/tmp/ocf-native-picker-acceptance.wav.removed
test ! -e "$fixture" && test ! -e "$moved"
cleanup() {
  rm -f -- "$fixture" "$moved"
  if [[ -n "$pid" ]]; then
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  fi
  rm -rf -- "$tmp"
}
trap cleanup EXIT
git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$tmp/flutter"
test "$(git -C "$tmp/flutter" rev-parse HEAD)" = "$FLUTTER_REVISION"
export PATH="$tmp/flutter/bin:$PATH"
mkdir "$tmp/source"
git archive --format=tar 548f10a2c9c5435357e1c8f3b89cc8282fb9c1e2 | tar -xf - -C "$tmp/source"
cd "$tmp/source"
flutter pub get --enforce-lockfile
flutter build macos --release --config-only --no-pub
# Build the same standard Release product as the sandbox rehearsal
# before creating the test target. Xcode's testing build can change
# app entitlements even when the app target itself was not edited.
xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$tmp/standard-derived" \
  "CONFIGURATION_BUILD_DIR=$tmp/standard-products" CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO build
# Only the disposable copy gets a UI test target. The Release
# app target, application sources, and signing flags are unchanged.
# Existing nonmusical stereo-check fixture only; repeat it to a
# fixed 24-second source for a visible native playback clock.
python3 - "$fixture" <<'PY'
import sys, wave
from pathlib import Path
with wave.open("assets/starter/stereo-check-left.wav", "rb") as src:
    channels, width, rate, _, comp, desc = src.getparams()
    assert channels == 2 and rate > 0 and comp == "NONE"
    payload = src.readframes(src.getnframes())
frames = 24 * rate
needed = frames * channels * width
with wave.open(sys.argv[1], "wb") as out:
    out.setparams((channels, width, rate, frames, comp, desc))
    out.writeframes((payload * (needed // len(payload) + 1))[:needed])
PY
fixture_sha=$(shasum -a 256 "$fixture" | cut -d' ' -f1)
container="$HOME/Library/Containers/org.ocfproject.ocfPreview"
test ! -e "$container" && test ! -L "$container"
cp "$control/packaging/apple/store_macos_picker_probe.swift" macos/RunnerTests/RunnerTests.swift
python3 - <<'PYCODE'
from pathlib import Path
import re
project = Path("macos/Runner.xcodeproj/project.pbxproj")
s = project.read_text()
assert s.count("com.apple.product-type.bundle.unit-test") == 1
s = s.replace("com.apple.product-type.bundle.unit-test", "com.apple.product-type.bundle.ui-testing")
s, count = re.subn(r'^([ \t]*)TEST_HOST = .*?;$', r'\1TEST_TARGET_NAME = Runner;', s, flags=re.M)
assert count == 3
s, count = re.subn(r'^[ \t]*BUNDLE_LOADER = .*?;\n', '', s, flags=re.M)
assert count == 3
project.write_text(s)
PYCODE
xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
  -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$tmp/derived" \
  "CONFIGURATION_BUILD_DIR=$tmp/products" CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO build-for-testing
shopt -s nullglob
# build-for-testing also creates RunnerTests-Runner.app.
app="$tmp/products/ocf_preview.app"
standard="$tmp/standard-products/ocf_preview.app"
test -d "$app"
test -d "$standard"
# Put the original signed bundle at the test plan's app path.
# Never re-sign it or substitute the testing build.
mv "$app" "$tmp/test-build-only.app"
ditto "$standard" "$app"
cat > "$tmp/verify_bundle_copy.py" <<'PY'
import hashlib, os, stat, sys
from pathlib import Path
def manifest(root):
    rows = {}
    def walk(folder, prefix=Path()):
        for child in folder.iterdir():
            key = str(prefix / child.name)
            info = child.lstat()
            mode = stat.S_IMODE(info.st_mode)
            if stat.S_ISLNK(info.st_mode):
                rows[key] = ("link", mode, os.readlink(child))
            elif stat.S_ISDIR(info.st_mode):
                rows[key] = ("dir", mode)
                walk(child, prefix / child.name)
            elif stat.S_ISREG(info.st_mode):
                rows[key] = ("file", mode, hashlib.sha256(child.read_bytes()).hexdigest())
            else:
                raise SystemExit("Nonregular entry in generated app bundle")
    walk(Path(root))
    return rows
a, b = map(manifest, sys.argv[1:])
assert a == b, "Standard Release bundle bytes/modes/symlinks changed"
print(f"OCF_MAC_UNCHANGED_RELEASE entries={len(a)}")
PY
python3 "$tmp/verify_bundle_copy.py" "$standard" "$app"
plist="$app/Contents/Info.plist"
name=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist")
id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist")
test "$id" = org.ocfproject.ocfPreview
test -f "$app/Contents/Frameworks/App.framework/App"
codesign --verify --deep --strict "$app"
codesign --display --verbose=4 "$app" 2>"$tmp/signature.txt"
grep -Fx 'Signature=adhoc' "$tmp/signature.txt"
codesign --display --entitlements - --xml "$app" \
  | plutil -convert xml1 -o "$tmp/actual.entitlements" -
python3 - "$tmp/actual.entitlements" <<'PY'
import plistlib, sys
from pathlib import Path
expected = {
    "com.apple.security.app-sandbox": True,
    "com.apple.security.network.client": True,
    "com.apple.security.files.user-selected.read-write": True,
        "com.apple.security.device.microphone": True,
        "com.apple.security.device.audio-input": True,
}
for file in ("macos/Runner/Release.entitlements", sys.argv[1]):
    if plistlib.loads(Path(file).read_bytes()) != expected:
        raise SystemExit("Standard signed Release has unexpected entitlements")
PY
printf '%s\n' 'Verified credential-free ad hoc Release: App Sandbox on, outbound client and user-selected files and microphone entitlements.'
test -x "$app/Contents/MacOS/$name"
plans=("$tmp/derived"/Build/Products/*.xctestrun)
test "${#plans[@]}" -eq 1
run_phase() {
  xcodebuild test-without-building -xctestrun "${plans[0]}" \
    -destination "platform=macOS,arch=$(uname -m)" \
    -only-testing:"RunnerTests/ManagedPickerKeyboardProbe/$1" \
    -parallel-testing-enabled NO \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 300 \
    -maximum-test-execution-time-allowance 360
}
verify_unchanged() {
  codesign --verify --deep --strict "$app"
  python3 "$tmp/verify_bundle_copy.py" "$standard" "$app"
}
verify_managed() {
  python3 - "$container" "$fixture_sha" "$1" <<'PY'
import hashlib, json, sys
from pathlib import Path
base = Path(sys.argv[1]) / "Data/Library/Application Support/org.ocfproject.ocfPreview/media"
digest = sys.argv[2]
managed = base / (digest + ".wav")
sidecar = Path(str(managed) + ".json")
assert managed.is_file() and not managed.is_symlink()
assert sidecar.is_file() and not sidecar.is_symlink()
assert managed.read_bytes() == Path(sys.argv[3]).read_bytes()
assert hashlib.sha256(managed.read_bytes()).hexdigest() == digest
metadata = json.loads(sidecar.read_bytes())
assert metadata["sha256"] == digest and metadata["format"] == "wav"
title_matches = metadata["title"] == "ocf-native-picker-acceptance.wav"
role = metadata["role"] if metadata["role"] in {"ambience", "narration", "affirmation", "signalBed", "completeRecording"} else "invalid"
print(f"OCF_MAC_MANAGED_META title_matches={title_matches} role={role}")
assert title_matches, "Synthetic source title did not match"
assert role == "signalBed", "Imported source role did not match the selected role"
assert abs(metadata["seconds"] - 24) < .02
print("OCF_MAC_MANAGED_HASH_ROLE_DURATION_PASS")
PY
}
if [[ ${OCF_MAC_DENIAL_ONLY:-} == true ]]; then
  # Register only this disposable hosted app and reset only its microphone
  # permission; never pre-grant or use a physical-user device.
  /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
  tccutil reset Microphone "$id"
  run_phase testDeniedMicrophoneNeverStartsRecording
  verify_unchanged
  drafts="$container/Data/Library/Application Support/$id/recording-drafts"
  test ! -e "$drafts"
  printf '%s\n' "COMPLETE ${EXPECTED_HEAD} Mac frozen 362 native denied microphone; no recording draft" > "$RUNNER_TEMP/ocf-macos-recorder-denial.proof"
  exit 0
fi
test_status=0
run_phase testManagedImportUsingKeyboardAndNativeSheet || test_status=$?
verify_unchanged
if (( test_status != 0 )); then exit "$test_status"; fi
test -f "$fixture" && test ! -L "$fixture" && test ! -e "$moved"
test "$(shasum -a 256 "$fixture" | cut -d' ' -f1)" = "$fixture_sha"
verify_managed "$fixture"
verify_unchanged
printf '%s\n' "COMPLETE ${EXPECTED_HEAD} Mac frozen 362 native Open/Cancel managed bytes and role" > "$RUNNER_TEMP/ocf-macos-picker.proof"
