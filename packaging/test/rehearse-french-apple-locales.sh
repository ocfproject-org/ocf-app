#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
: "${PRODUCT:?}" "${RUNNER_TEMP:?}" "${CHANNEL:?}" "${VERSION:?}" "${BUILD:?}"
[[ $CHANNEL == apple-macos-preview || $CHANNEL == apple-ios-preview ]]
repo=$(git rev-parse --show-toplevel)
source_tmp=$(mktemp -d "$RUNNER_TEMP/ocf-apple-locale.XXXXXX")
sim=''
pid=''
fixture_checkout=''
cleanup() {
  if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  if [[ -n $sim ]]; then xcrun simctl terminate "$sim" org.ocfproject.ocfPreview 2>/dev/null || true; xcrun simctl shutdown "$sim" || true; fi
  if [[ -n $fixture_checkout ]]; then git -C "$repo" worktree remove --force "$fixture_checkout"; fi
  rm -rf -- "$source_tmp"
}
trap cleanup EXIT
mkdir "$source_tmp/source"
git -c core.autocrlf=false -c core.eol=lf archive "$PRODUCT" | tar -xf - -C "$source_tmp/source"
python3 "$repo/packaging/test/french-apple-startup-witness.py" "$source_tmp/source"
cd "$source_tmp/source"
payload="$RUNNER_TEMP/paired-apple/$CHANNEL"
python3 packaging/prepare-apple-regular-locale.py "$PWD" "$payload"
export OCF_REGULAR_LOCALE_FIXTURES="$payload"
flutter pub get --enforce-lockfile
if [[ $CHANNEL == apple-macos-preview ]]; then
  # The real reader tests independently verify the receipt revision against
  # git rev-parse HEAD. A source archive intentionally has no Git metadata;
  # run those tests in an exact detached checkout, leaving the native package
  # preparation / runtime witness in the disposable archive above.
  fixture_checkout="$source_tmp/fixture-checkout"
  git -C "$repo" worktree add --detach "$fixture_checkout" "$PRODUCT"
  (
    cd "$fixture_checkout"
    [[ $(git rev-parse HEAD) == "$PRODUCT" ]]
    flutter pub get --enforce-lockfile
    flutter test --no-pub --reporter expanded test/regular_locale_admission_test.dart
  )
else
  sim=$(xcrun simctl list devices available --json | python3 packaging/select-apple-simulator.py)
  xcrun simctl boot "$sim"
  xcrun simctl bootstatus "$sim" -b
fi
args=(--debug --no-pub --build-name=0.1.0 --build-number="$BUILD" --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true --dart-define=OCF_APPLE_LOCALE_PREVIEW=true --dart-define="OCF_APP_VERSION=$VERSION" --dart-define="OCF_APP_BUILD=$BUILD")
build_package() {
  local label=$1
  if [[ $CHANNEL == apple-macos-preview ]]; then
    flutter build macos "${args[@]}"
    shopt -s nullglob
    local apps=(build/macos/Build/Products/Debug/*.app)
    [[ ${#apps[@]} == 1 ]]
    built=${apps[0]}
  else
    flutter build ios --simulator --no-codesign "${args[@]}"
    built=build/ios/iphonesimulator/Runner.app
  fi
  test -d "$built"
  mkdir "$source_tmp/$label"
  ditto -c -k --sequesterRsrc --keepParent "$built" "$source_tmp/$label.zip"
  ditto -x -k "$source_tmp/$label.zip" "$source_tmp/$label"
  shopt -s nullglob
  local extracted=("$source_tmp/$label"/*.app)
  [[ ${#extracted[@]} == 1 ]]
  app=${extracted[0]}
  plist="$app/Info.plist"
  [[ $CHANNEL != apple-macos-preview ]] || plist="$app/Contents/Info.plist"
  plutil -lint "$plist"
  [[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$plist") == org.ocfproject.ocfPreview ]]
  [[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundlePackageType' "$plist") == APPL ]]
  [[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist") == 0.1.0 ]]
  [[ $(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$plist") == "$BUILD" ]]
  [[ $(find "$app" -type d -name flutter_assets | wc -l | tr -d ' ') == 1 ]]
  tree=$(find "$app" -type d -name flutter_assets)
  [[ -d $tree ]]
}
verify_tree() {
  python3 packaging/regular-locale-payload.py --channel "$CHANNEL" --app-revision "$PRODUCT" --version-name "$VERSION" --version-code "$BUILD" verify-apple-tree "$tree"
}
startup() {
  local expected=$1
  if [[ $CHANNEL == apple-macos-preview ]]; then
    local exe
    exe=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$plist")
    "$app/Contents/MacOS/$exe" > "$source_tmp/macos-$expected.log" 2>&1 &
    pid=$!
    for _ in {1..120}; do
      grep -q "OCF_APPLE_LOCALE_QA first-frame:$expected" "$source_tmp/macos-$expected.log" && break
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.5
    done
    grep -F "OCF_APPLE_LOCALE_QA first-frame:$expected" "$source_tmp/macos-$expected.log"
    kill -0 "$pid"
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
    pid=''
  else
    local id=org.ocfproject.ocfPreview container mark
    xcrun simctl install "$sim" "$app"
    container=$(xcrun simctl get_app_container "$sim" "$id" data)
    mark="$container/Library/Application Support/$id/.ocf-apple-locale-qa"
    rm -f "$mark"
    xcrun simctl launch "$sim" "$id"
    for _ in {1..120}; do
      [[ -f $mark ]] && break
      sleep 0.5
    done
    [[ $(cat "$mark") == "first-frame:$expected" ]]
    xcrun simctl terminate "$sim" "$id"
  fi
  echo "Actual $CHANNEL packaged startup first-frame:$expected"
}
build_package marked
verify_tree
startup device,english,spanish,brazilianPortuguese,french
# Build a second negative package normally, retaining the original Swift
# digest, so no code-signature tampering or signing-policy bypass is involved.
sleep 1
printf '{}\n' > assets/locale-package/receipt.json
build_package invalid
if verify_tree; then
  echo "Invalid receipt unexpectedly passed packaged data gate" >&2
  exit 1
fi
startup device,english
