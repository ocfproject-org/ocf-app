#!/usr/bin/env bash
# Source-held proposal: only the ordinary protected hosted signed package may reach this.
# Runs external UI test, never embeds test code or re-signs the product. No upload.
set +x
set -euo pipefail
umask 077
[[ $# == 3 && "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS &&
   "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app && "${GITHUB_REF:-}" == refs/heads/main &&
   "${GITHUB_REF_PROTECTED:-}" == true && "${GITHUB_RUN_ATTEMPT:-}" == 1 &&
   "${GITHUB_WORKFLOW_REF:-}" == ocfproject-org/ocf-app/.github/workflows/apple-mac-app-store.yml@refs/heads/main &&
   "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 && "${OCF_APPLE_VERSION:-}" == 1.0 ]]
app=$1;pkg=$2;bound=$3
[[ ! -L "$app" && -d "$app" && ! -L "$pkg" && -s "$pkg" && ! -L "$bound" && -s "$bound" ]]
[[ "$app" == "$RUNNER_TEMP"/ocf-mac-app-store/expanded/*/OCF.app || "$app" == "$RUNNER_TEMP"/ocf-mac-app-store/expanded/*/*/OCF.app ]]
[[ "$pkg" == "$RUNNER_TEMP/ocf-mac-app-store/verified.pkg" && "$bound" == "$RUNNER_TEMP/ocf-mac-app-store/production-features-macos.json" ]]
# Require isolated original user session, not a broad local/real Mac test.
[[ "$(stat -f '%Su' /dev/console)" == "$(id -un)" ]]
[[ ! -e "$HOME/Library/Containers/org.ocfproject.ocf" && ! -L "$HOME/Library/Containers/org.ocfproject.ocf" &&
   ! -e "$HOME/Library/Application Support/org.ocfproject.ocf" && ! -L "$HOME/Library/Application Support/org.ocfproject.ocf" &&
   ! -e /Applications/OCF.app ]]
# Validate exact receipt's source/build and product-bound Sources feature; no secrets involved.
python3 - "$bound" <<'PY'
import json,os,sys
r=json.load(open(sys.argv[1]));assert r['route']=='macos-store' and r['source']==os.environ['OCF_REVIEWED_SHA'] and str(r['build'])==os.environ['OCF_APPLE_BUILD_NUMBER'] and r['sources'] is True and r['distribution_authorized'] is False
PY
codesign --verify --deep --strict "$app"
expected=$(/usr/bin/shasum -a 256 "$pkg" | cut -d ' ' -f1)
exe="$app/Contents/MacOS/OCF"
[[ -f "$exe" && ! -L "$exe" ]]
binary_sha=$(/usr/bin/shasum -a 256 "$exe" | cut -d ' ' -f1)
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Contents/Info.plist")" == org.ocfproject.ocf ]]
[[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$app/Contents/Info.plist")" == "$OCF_APPLE_BUILD_NUMBER" ]]
# Prior ordinary signature+profile validation, package-tree and BOM verification
# remain mandatory. The UI runner is separate from the app and never receives
# a keychain item, profile contents, provider URL, private bookmark, or upload key.
here=$(cd "$(dirname "$0")" && pwd)
proof=$(mktemp -d "$RUNNER_TEMP/ocf-mac-sources-ui.XXXXXXXX")
trap 'rm -rf -- "$proof"' EXIT
# Xcode TEST_RUNNER_ variables are passed only to XCTest, not to the target app.
# Do not manipulate TCC or run with elevated privileges. Host may refuse
# distribution signature/receipt launch; that must remain an explicit failure.
TEST_RUNNER_OCF_EXACT_SIGNED_MAC_APP="$app" xcodebuild test \
  -project "$here/Proof.xcodeproj" -scheme SignedMacSourcesUITests \
  -destination 'platform=macOS' -derivedDataPath "$proof/derived" \
  -resultBundlePath "$proof/result.xcresult" -parallel-testing-enabled NO \
  -disableAutomaticPackageResolution > "$proof/xcodebuild.log" 2>&1 || {
    printf '%s\n' 'Actual signed Mac Sources UI test did not pass; retain explicit platform qualification pending.' >&2
    exit 1
  }
# Verify actual positive XCTest result, not merely grep stdout from an app.
xcrun xcresulttool get test-results summary --path "$proof/result.xcresult" > "$proof/result.json"
python3 - "$proof/result.json" <<'PY'
import json,sys
r=json.load(open(sys.argv[1]));assert r['result']=='Passed' and r['passedTests']==1 and r['failedTests']==0 and r['skippedTests']==0 and r['totalTestCount']==1
PY
codesign --verify --deep --strict "$app"
[[ "$(shasum -a 256 "$pkg" | cut -d ' ' -f1)" == "$expected" && "$(shasum -a 256 "$exe" | cut -d ' ' -f1)" == "$binary_sha" ]]
# No app data, screenshot, test result bundle, logs or private input is uploaded.
python3 - "$expected" "$binary_sha" <<'PY'
import json,os,sys
print(json.dumps({'schema':1,'source':os.environ['OCF_REVIEWED_SHA'],'build':int(os.environ['OCF_APPLE_BUILD_NUMBER']),'run':os.environ['GITHUB_RUN_ID'],'package_sha256':sys.argv[1],'app_executable_sha256':sys.argv[2],'actual_signed_mac_bookmark_save_cold_read_remove':True,'remote_transfer_verified':False,'distribution_authorized':False},sort_keys=True))
PY
