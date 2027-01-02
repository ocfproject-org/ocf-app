#!/usr/bin/env bash
# Read-only hosted QA; no signing identity, credential, production-release action or public binary.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app &&
   "${GITHUB_REF:-}" == refs/heads/feat/apple-native-managed-import-20261225 &&
   "${RUNNER_OS:-}" == macOS ]]
[[ "${PLATFORM:?}" == ios || "$PLATFORM" == macos ]]
root=$(git rev-parse --show-toplevel)
[[ "$(git rev-parse HEAD)" == "$GITHUB_SHA" ]]
tmp=$(mktemp -d "$RUNNER_TEMP/ocf-native-parity.XXXXXX")
pid=
cleanup() {
  if [[ -n "$pid" ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  rm -rf "$tmp"
}
trap cleanup EXIT
prepare() {
  local channel=$1 work=$2
  mkdir "$work"
  git -C "$root" archive "$GITHUB_SHA" | tar -xf - -C "$work"
  local stage="$RUNNER_TEMP/apple-public/$channel"
  if [[ "$channel" == *-production ]]; then
    PYTHONPATH="$work/packaging/apple" python3 - "$work" "$stage" "$channel" "$GITHUB_SHA" "$QA_BUILD" <<'PY'
import importlib.util, pathlib, sys
work, stage, channel, sha, build = sys.argv[1:]
p = pathlib.Path(work)
spec = importlib.util.spec_from_file_location("production", p/"packaging/apple/prepare-production.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
m.prepare(p, pathlib.Path(stage), channel, sha, int(build))
PY
    # On iOS, use the production identity only in a disposable unsigned device
    # archive. Actual signed TestFlight preparation sets Release via its profile.
    if [[ "$PLATFORM" == ios ]]; then
      python3 - "$work" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1])/"ios/Runner.xcodeproj/project.pbxproj"
s=p.read_text()
old="PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocfPreview;"
assert s.count(old)==3
p.write_text(s.replace(old,"PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocf;"))
PY
    fi
  else
    python3 "$work/packaging/prepare-apple-regular-locale.py" "$work" "$stage"
  fi
  cd "$work"
  if [[ -f packaging/audio-sources/prepare-mega-apple-package.sh ]]; then
    target=macos-host
    if [[ "$channel" == apple-ios-production ]]; then target=ios-device
    elif [[ "$channel" == apple-ios-preview ]]; then target=ios-simulator
    elif [[ "$channel" == apple-macos-production ]]; then target=macos-universal
    elif [[ -d "$tmp/production/native/audio_sources/staged-mega-sdk" ]]; then
      cp -R "$tmp/production/native/audio_sources/staged-mega-sdk" native/audio_sources/
      cp -R "$tmp/production/native/audio_sources/apple/GeneratedSDKNotices" native/audio_sources/apple/
    fi
    bash packaging/audio-sources/prepare-mega-apple-package.sh "$PWD" "$target"
  fi
  local before
  before=$(shasum -a 256 pubspec.lock)
  flutter pub get --enforce-lockfile
  [[ "$before" == "$(shasum -a 256 pubspec.lock)" ]]
}
verify() {
  local channel=$1 app=$2 info=$3 assets=$4 privacy=$5
  local expected=org.ocfproject.ocfPreview
  [[ "$channel" != *-production ]] || expected=org.ocfproject.ocf
  [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$info")" == "$expected" ]]
  [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$info")" == 0.1.0 ]]
  [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$info")" == "$QA_BUILD" ]]
  [[ -f "$privacy/PrivacyInfo.xcprivacy" ]]
  cmp "$privacy/PrivacyInfo.xcprivacy" "$PWD/$PLATFORM/Runner/PrivacyInfo.xcprivacy" ||     python3 - "$privacy/PrivacyInfo.xcprivacy" "$PWD/$PLATFORM/Runner/PrivacyInfo.xcprivacy" <<'PY'
import plistlib,sys
assert plistlib.load(open(sys.argv[1],"rb"))==plistlib.load(open(sys.argv[2],"rb"))
PY
  for lang in en es pt-BR fr zh-Hans; do
    [[ -f "$privacy/$lang.lproj/InfoPlist.strings" ]]
    /usr/libexec/PlistBuddy -c 'Print NSMicrophoneUsageDescription' "$privacy/$lang.lproj/InfoPlist.strings" >/dev/null
  done
  python3 packaging/regular-locale-payload.py --channel "$channel" --app-revision "$GITHUB_SHA" --version-name "$QA_VERSION" --version-code "$QA_BUILD" verify-apple-tree "$assets"
  find "$app" -name PrivacyInfo.xcprivacy -print | sort
  printf 'QA exact %s identity, resource manifest, five permission purpose translations and all locale bytes.\n' "$channel"
}
common=(--no-pub --build-name=0.1.0 --build-number="$QA_BUILD" --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true --dart-define="OCF_APP_VERSION=$QA_VERSION" --dart-define="OCF_APP_BUILD=$QA_BUILD")
if [[ "$PLATFORM" == ios ]]; then
  channel=apple-ios-production
  prepare "$channel" "$tmp/production"
  flutter build ios --release --no-codesign "${common[@]}" --dart-define=OCF_APPLE_PRODUCTION=true
  app="$PWD/build/ios/iphoneos/Runner.app"
  [[ ! -e "$app/embedded.mobileprovision" ]]
  verify "$channel" "$app" "$app/Info.plist" "$app/Frameworks/App.framework/flutter_assets" "$app"
  channel=apple-ios-preview
  prepare "$channel" "$tmp/preview"
  udid=$(xcrun simctl list devices available --json | python3 packaging/select-apple-simulator.py)
  FLUTTER_DEVICE_ID="$udid" flutter build ios --debug --simulator --no-codesign "${common[@]}" --dart-define=OCF_APPLE_LOCALE_PREVIEW=true
  app="$PWD/build/ios/iphonesimulator/Runner.app"
  verify "$channel" "$app" "$app/Info.plist" "$app/Frameworks/App.framework/flutter_assets" "$app"
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b
  xcrun simctl install "$udid" "$app"
  id=org.ocfproject.ocfPreview
  data=$(xcrun simctl get_app_container "$udid" "$id" data)
  xcrun simctl launch "$udid" "$id"
  sleep 8
  [[ -d "$data/Library/Application Support/$id" ]]
  xcrun simctl terminate "$udid" "$id"
  xcrun simctl launch "$udid" "$id"
  sleep 4
  xcrun simctl terminate "$udid" "$id"
  printf 'QA iOS preview exact marked startup and private data root cold relaunch; device production compile only (not installable).\n'
else
  for kind in preview production; do
    channel="apple-macos-$kind"
    prepare "$channel" "$tmp/$kind"
    extra=()
    id=org.ocfproject.ocfPreview; name=ocf_preview
    if [[ "$kind" == production ]]; then
      extra+=(--dart-define=OCF_APPLE_PRODUCTION=true)
      id=org.ocfproject.ocf; name=OCF
    fi
    flutter build macos --release --config-only "${common[@]}" "${extra[@]}"
    xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
      -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath "$tmp/derived-$kind" \
      "CONFIGURATION_BUILD_DIR=$tmp/products-$kind" CODE_SIGN_STYLE=Manual \
      CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO build
    app="$tmp/products-$kind/$name.app"
    resources="$app/Contents/Resources"
    verify "$channel" "$app" "$app/Contents/Info.plist" "$app/Contents/Frameworks/App.framework/Versions/A/Resources/flutter_assets" "$resources"
    codesign --verify --deep --strict "$app"
    codesign --display --verbose=4 "$app" 2>"$tmp/signature"
    grep -Fx 'Signature=adhoc' "$tmp/signature"
    codesign --display --entitlements - --xml "$app" | plutil -convert xml1 -o "$tmp/actual.entitlements" -
    python3 - "$tmp/actual.entitlements" <<'PY'
import plistlib,sys
assert plistlib.load(open(sys.argv[1],"rb")) == plistlib.load(open("macos/Runner/Release.entitlements","rb"))
PY
    private="$HOME/Library/Containers/$id/Data/Library/Application Support/$id"
    [[ ! -e "$private" ]]
    "$app/Contents/MacOS/$name" > "$tmp/launch-$kind.log" 2>&1 &
    pid=$!
    sleep 12
    kill -0 "$pid"
    [[ -d "$private" ]]
    printf '%s\n' "$id" > "$private/.ocf-parity-owned"
    kill "$pid"; wait "$pid" || true; pid=
    "$app/Contents/MacOS/$name" > "$tmp/cold-$kind.log" 2>&1 &
    pid=$!
    sleep 5
    kill -0 "$pid"
    [[ "$(cat "$private/.ocf-parity-owned")" == "$id" ]]
    kill "$pid"; wait "$pid" || true; pid=
    printf 'QA %s exact normal Release launch, separate app-private data and cold relaunch.\n' "$channel"
  done
fi
