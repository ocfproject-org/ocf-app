#!/usr/bin/env bash
# Credential-free review. Never run on a personal Mac or publish any binaries.
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS && "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app ]]
[[ "${GITHUB_REF:-}" == refs/heads/supervisor/apple-listing-device-screenshots-20261227 || ( "${GITHUB_REF:-}" == refs/heads/main && "${GITHUB_REF_PROTECTED:-}" == true ) ]]
[[ "${SOURCE:?}" =~ ^[a-f0-9]{40}$ && "${BUILD:?}" =~ ^[1-9][0-9]{0,3}$ ]]
[[ "${SLOT:?}" == iphone-medium || "$SLOT" == iphone-large || "$SLOT" == ipad-13 || "$SLOT" == mac ]]
root=$(git rev-parse --show-toplevel)
helper="$root/packaging/apple/listing-capture"
work="$RUNNER_TEMP/ocf-listing-product"
result="$RUNNER_TEMP/ocf-listing-review"
mkdir "$work"
git -C "$root" archive "$SOURCE" | tar -xf - -C "$work"
cd "$work"
platform=ios
[[ "$SLOT" != mac ]] || platform=macos
channel="apple-$platform-production"
python3 packaging/apple/prepare-production.py "$work" "$RUNNER_TEMP/apple-listing-public/$channel" "$channel" "$SOURCE" "$BUILD"
# Exactly scoped disposable test-harness adjustments: debug simulator bundle ID,
# ordinary production title, no debug ribbon (absent in actual Release), and a
# native Mac window size. Product code, layout widgets and original repo remain untouched.
python3 - "$platform" <<'PY'
from pathlib import Path
import sys
main=Path('lib/main.dart');text=main.read_text();needle='Widget build(BuildContext context) => MaterialApp(\n';assert text.count(needle)==1
main.write_text(text.replace(needle,needle+'    debugShowCheckedModeBanner: false,\n'))
if sys.argv[1]=='ios':
 p=Path('ios/Runner.xcodeproj/project.pbxproj');s=p.read_text();old='PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocfPreview;';assert s.count(old)==3;p.write_text(s.replace(old,'PRODUCT_BUNDLE_IDENTIFIER = org.ocfproject.ocf;'))
else:
 p=Path('macos/Runner/MainFlutterWindow.swift');s=p.read_text();old='    super.awakeFromNib()\n';assert s.count(old)==1
 p.write_text(s.replace(old,old+'    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in\n      guard let self else { return }\n      self.setFrame(NSRect(x: 0, y: 0, width: 1280, height: 800), display: true)\n      self.center()\n      self.makeKeyAndOrderFront(nil)\n      NSApp.activate(ignoringOtherApps: true)\n    }\n'))
PY
mkdir integration_test
cp "$helper/storyboard.dart.template" integration_test/listing_storyboard.dart
cp "$helper/driver.dart.template" integration_test/listing_driver.dart
cp "$helper/language_witness.dart" integration_test/language_witness.dart
git apply --check packaging/apple/integration-test-dependencies.patch
git apply packaging/apple/integration-test-dependencies.patch
before=$(shasum -a 256 pubspec.lock)
flutter pub get --enforce-lockfile
[[ "$before" == "$(shasum -a 256 pubspec.lock)" ]]
flutter analyze --no-pub integration_test/listing_storyboard.dart integration_test/listing_driver.dart integration_test/language_witness.dart
common=(--debug --no-pub --build-name=0.1.0 --build-number="$BUILD" --target=integration_test/listing_storyboard.dart --dart-define=OCF_APPLE_PRODUCTION=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true --dart-define=OCF_LISTING_CAPTURE=true --dart-define="OCF_APP_VERSION=0.1.0-alpha.$BUILD" --dart-define="OCF_APP_BUILD=$BUILD")
if [[ "$platform" == ios ]]; then
  IFS=$'\t' read -r type runtime name < <(python3 "$helper/capture.py" --select-simulator "$SLOT")
  udid=$(xcrun simctl create "OCF listing review $GITHUB_RUN_ID $SLOT" "$type" "$runtime")
  [[ "$udid" =~ ^[0-9A-Fa-f-]{36}$ ]]
  trap 'xcrun simctl shutdown "$udid" || true; xcrun simctl delete "$udid" || true' EXIT
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b
  cellular=(--cellularMode active --cellularBars 4)
  [[ "$SLOT" != ipad-13 ]] || cellular=(--cellularMode notSupported)
  xcrun simctl status_bar "$udid" override --time '9:41' --dataNetwork wifi --wifiMode active --wifiBars 3 "\${cellular[@]}" --batteryState discharging --batteryLevel 100
  flutter build ios --simulator --no-codesign "${common[@]}"
  binary="$work/build/ios/iphonesimulator/Runner.app"
  test ! -e "$binary/embedded.mobileprovision"
  assets="$binary/Frameworks/App.framework/flutter_assets"
else
  # The host is an ephemeral runner. Refuse any existing OCF data/profile.
  test ! -e "$HOME/Library/Containers/org.ocfproject.ocf"
  test ! -e "$HOME/Library/Application Support/org.ocfproject.ocf"
  udid=macos; name="Hosted Mac $(uname -m)"; runtime="macOS $(sw_vers -productVersion)"
  swiftc "$helper/display.swift" -o "$RUNNER_TEMP/ocf-listing-display"
  "$RUNNER_TEMP/ocf-listing-display" "$RUNNER_TEMP/ocf-listing-display.ready" > "$RUNNER_TEMP/ocf-listing-display.log" 2>&1 &
  display_pid=$!
  trap 'kill "$display_pid" 2>/dev/null || true; wait "$display_pid" 2>/dev/null || true' EXIT
  for attempt in {1..30}; do
    [[ ! -s "$RUNNER_TEMP/ocf-listing-display.ready" ]] || break
    kill -0 "$display_pid"
    sleep 1
  done
  test -s "$RUNNER_TEMP/ocf-listing-display.ready"
  cat "$RUNNER_TEMP/ocf-listing-display.ready"
  swiftc "$helper/window.swift" -o "$RUNNER_TEMP/ocf-listing-window"
  flutter build macos "${common[@]}"
  binary="$work/build/macos/Build/Products/Debug/OCF.app"
  assets="$binary/Contents/Frameworks/App.framework/Versions/A/Resources/flutter_assets"
  [[ -d "$assets" ]] || assets="$binary/Contents/Frameworks/App.framework/Resources/flutter_assets"
fi
python3 packaging/regular-locale-payload.py --channel "$channel" --app-revision "$SOURCE" --version-name "0.1.0-alpha.$BUILD" --version-code "$BUILD" verify-apple-tree "$assets"
python3 "$helper/capture.py" --slot "$SLOT" --source "$SOURCE" --control "$GITHUB_SHA" --build "$BUILD" \
  --device "$udid" --device-name "$name" --runtime "$runtime" --application "$binary" --output "$result" --window-helper "$RUNNER_TEMP/ocf-listing-window" -- \
  flutter drive --debug --no-pub --keep-app-running -d "$udid" --driver=integration_test/listing_driver.dart \
  --target=integration_test/listing_storyboard.dart --use-application-binary="$binary"
