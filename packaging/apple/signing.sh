#!/usr/bin/env bash
# This helper acts only in the authorized, ephemeral GitHub runner checkout.
set +x
set -euo pipefail
umask 077

die() { printf 'Apple release: %s\n' "$1" >&2; exit 1; }
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS &&
    "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app &&
    "${GITHUB_REF:-}" == refs/heads/main && "${GITHUB_REF_PROTECTED:-}" == true ]] ||
  die 'Run this only on protected main in the canonical hosted repository.'
root="${RUNNER_TEMP:?}/ocf-apple-testflight"
keychain="$root/ocf-apple.keychain-db"
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
control=$(pwd)
helper="$control/packaging/apple/release.py"
reviewed_checkout() {
  if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 ]]; then
    python3 "$control/packaging/apple/public-store-source-admission.py"
  else
    [[ "$(git -C "$control" rev-parse HEAD)" == "$OCF_REVIEWED_SHA" ]]
  fi
}
[[ ! -L "$root" && ! -L "$profiles" ]] || die 'Unexpected state directory symlink.'

case "${1:-}" in
  provision)
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 ]]; then
      python3 "$control/packaging/apple/public-store-upload-reservation.py" verify IOS >/dev/null
    else
      python3 packaging/apple/production-readiness.py ios
    fi
    python3 "$helper" config
    reviewed_checkout || die 'Exact reviewed control/product source required.'
    [[ -n "${OCF_APPLE_P12_BASE64:-}" && -n "${OCF_APPLE_P12_PASSWORD:-}" &&
        -n "${OCF_APPLE_PROFILE_BASE64:-}" ]] ||
      die 'Required Apple Distribution certificate/password/profile secrets are missing.'
    mkdir "$root"
    printf '%s' "$OCF_APPLE_P12_BASE64" | base64 -D > "$root/distribution.p12"
    printf '%s' "$OCF_APPLE_PROFILE_BASE64" | base64 -D > "$root/input.mobileprovision"
    security cms -D -i "$root/input.mobileprovision" > "$root/expected-profile.plist" 2> "$root/profile.log" ||
      die 'Could not decode the configured provisioning profile.'
    uuid=$(python3 "$helper" profile "$root")
    mkdir -p "$profiles"
    profile="$profiles/$uuid.mobileprovision"
    [[ ! -e "$profile" && ! -L "$profile" ]] || die 'A provisioning profile with that UUID already exists.'
    printf '%s\n' "$uuid" > "$root/installed-profile-uuid"
    cp "$root/input.mobileprovision" "$profile"
    password=$(openssl rand -hex 32)
    {
      security create-keychain -p "$password" "$keychain" &&
      security set-keychain-settings -lut 3600 "$keychain" &&
      security unlock-keychain -p "$password" "$keychain" &&
      security import "$root/distribution.p12" -P "$OCF_APPLE_P12_PASSWORD" -T /usr/bin/codesign -t cert -f pkcs12 -k "$keychain" &&
      security set-key-partition-list -S apple-tool:,apple: -k "$password" "$keychain" &&
      security list-keychains -d user -s "$keychain" &&
      [[ "$(security find-identity -v -p codesigning "$keychain" | grep -c 'Apple Distribution:')" == 1 ]]
    } > "$root/keychain.log" 2>&1 || die 'Could not install exactly one valid Apple Distribution signing identity.'
    rm -f -- "$root/distribution.p12" "$root/input.mobileprovision"
    ;;
  build)
    [[ -f "$root/installed-profile-uuid" ]] || die 'No provisioned signing identity.'
    reviewed_checkout || die 'Checkout control or product identity changed.'
    work="${RUNNER_TEMP:?}/ocf-apple-production-source"
    [[ -d "$work" && ! -L "$work" && ! -e "$work/.git" ]] || die 'Missing staged production archive.'
    cd "$work"
    python3 "$helper" prepare "$root"
    plutil -lint ios/Runner.xcodeproj/project.pbxproj > "$root/project.log" 2>&1 ||
      die 'Xcode Release configuration did not validate.'
    [[ ! -e build/ios/ipa ]] || die 'An old IPA output directory already exists.'
    guided_args=()
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 ]]; then
      guided_defines=$(python3 "$control/packaging/apple/public-store-guided.py" defines ios-testflight "$work") ||
        die 'Exact reviewed guided Store stage differs.'
      while IFS= read -r arg; do [[ -z "$arg" ]] || guided_args+=("$arg"); done <<< "$guided_defines"
    fi
    flutter build ipa --release --no-pub --build-name "$OCF_APPLE_VERSION" \
      --build-number "$OCF_APPLE_BUILD_NUMBER" \
      --dart-define=OCF_APPLE_PRODUCTION=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true \
      --dart-define="OCF_APP_VERSION=0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" \
      --dart-define="OCF_APP_BUILD=$OCF_APPLE_BUILD_NUMBER" ${guided_args[@]+"${guided_args[@]}"} --export-options-plist "$root/ExportOptions.plist" \
      > "$root/flutter.log" 2>&1 ||
      die 'Flutter build/export failed. Private signing logs were withheld; inspect the signing setup and toolchain.'
    shopt -s nullglob
    ipas=(build/ios/ipa/*.ipa)
    [[ ${#ipas[@]} == 1 && -s "${ipas[0]}" ]] || die 'Expected one nonempty exported IPA.'
    cp "${ipas[0]}" "$root/verified.ipa"
    unzip -tq "$root/verified.ipa" > "$root/unzip.log" 2>&1 || die 'IPA archive test failed.'
    mkdir "$root/unpacked"
    ditto -x -k "$root/verified.ipa" "$root/unpacked" > "$root/ditto.log" 2>&1 ||
      die 'Could not expand the IPA.'
    apps=("$root"/unpacked/Payload/*.app)
    [[ ${#apps[@]} == 1 && -d "${apps[0]}" ]] || die 'Expected exactly one device app in the IPA.'
    app="${apps[0]}"
    assets="$app/Frameworks/App.framework/flutter_assets"
    python3 packaging/regular-locale-payload.py --channel apple-ios-production \
      --app-revision "$OCF_REVIEWED_SHA" --version-name "0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" \
      --version-code "$OCF_APPLE_BUILD_NUMBER" verify-apple-tree "$assets"
    cmp "$assets/CHANGELOG.md" "$RUNNER_TEMP/ocf-apple-public-stage/notes/bundled-changelog.md"
    for locale in es fr pt-BR zh-Hans; do
      cmp "$assets/assets/help/release-notes-$locale.json" "$work/assets/help/release-notes-$locale.json"
    done
    python3 -c 'import plistlib,sys; assert plistlib.load(open(sys.argv[1], "rb")) == plistlib.load(open(sys.argv[2], "rb"))' "$app/PrivacyInfo.xcprivacy" "$work/ios/Runner/PrivacyInfo.xcprivacy" ||
      die 'Packaged privacy manifest differs from reviewed source.'
    plutil -lint "$app/PrivacyInfo.xcprivacy" > "$root/privacy.log" 2>&1 || die 'Malformed packaged privacy manifest.'
    python3 packaging/apple/verify-native-localized-permissions.py "$work" "$app" ios || die 'Exact native localized microphone permission resource mismatch.'
    cp "$app/Info.plist" "$root/info.plist"
    exe=$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$root/info.plist")
    [[ "$exe" =~ ^[a-zA-Z0-9_.-]+$ && "$exe" != . && "$exe" != .. && -f "$app/$exe" ]] ||
      die 'Missing device executable.'
    [[ "$(xcrun lipo -archs "$app/$exe")" == arm64 ]] || die 'IPA executable is not arm64.'
    if ! xcrun vtool -show-build "$app/$exe" > "$root/binary.log" 2>&1 ||
        ! grep -Eq '^[[:space:]]*platform IOS[[:space:]]*$' "$root/binary.log"; then
      die 'IPA executable is not built for physical iOS.'
    fi
    for framework in App Flutter; do
      embedded="$app/Frameworks/$framework.framework/$framework"
      [[ -f "$embedded" && "$(xcrun lipo -archs "$embedded")" == arm64 ]] ||
        die 'Expected arm64 embedded Flutter frameworks.'
      if ! xcrun vtool -show-build "$embedded" > "$root/framework-$framework.log" 2>&1 ||
          ! grep -Eq '^[[:space:]]*platform IOS[[:space:]]*$' "$root/framework-$framework.log"; then
        die 'Embedded Flutter framework is not for physical iOS.'
      fi
    done
    xcrun dyld_info -exports "$app/$exe" > "$root/runtime-exports.log" 2>&1 ||
      die 'Could not inspect actual native runtime exports.'
    python3 packaging/apple/verify-runtime-native-exports.py "$work" "$app/$exe" "$root/runtime-exports.log" ||
      die 'Ordinary Apple runtime audio ABI or unadmitted visual feature contract failed.'
    {
      codesign --verify --deep --strict "$app" &&
      codesign -d --entitlements :- "$app" > "$root/signed-entitlements.plist" &&
      codesign -d --extract-certificates="$root/signing-leaf" "$app" &&
      security cms -D -i "$app/embedded.mobileprovision" > "$root/embedded-profile.plist"
    } > "$root/inspect.log" 2>&1 || die 'Could not verify IPA signature and inspect its signing artifacts.'
    python3 "$helper" inspect "$root" > "$root/verified-sha256"
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 ]]; then
      python3 "$control/packaging/apple/public-store-guided.py" verify ios-testflight "$work" --app "$app" --package "$root/verified.ipa" > "$root/guided-delivery.json" ||
        die 'Exact packaged guided Store content or compiled binding differs.'
    fi
    printf 'Verified device IPA: version %s, build %s; SHA-256 %s\n' \
      "$OCF_APPLE_VERSION" "$OCF_APPLE_BUILD_NUMBER" "$(cat "$root/verified-sha256")" >> "$GITHUB_STEP_SUMMARY"
    ;;
  upload)
    [[ "${OCF_APPLE_UPLOAD_REQUESTED:-}" == true && "${OCF_APPLE_UPLOAD_ENABLED:-}" == true ]] && reviewed_checkout ||
      die 'The exact reviewed commit and both upload gates are required.'
    python3 "$helper" config
    [[ -s "$root/verified.ipa" && -s "$root/verified-sha256" ]] || die 'No verified IPA to upload.'
    sha=$(shasum -a 256 "$root/verified.ipa")
    [[ "${sha%% *}" == "$(cat "$root/verified-sha256")" ]] || die 'IPA changed after verification.'
    [[ "${OCF_APPLE_API_KEY_ID:-}" =~ ^[A-Z0-9]{10}$ &&
        "${OCF_APPLE_API_ISSUER:-}" =~ ^[A-Fa-f0-9-]{36}$ &&
        "${OCF_APPLE_API_P8:-}" == *'BEGIN PRIVATE KEY'* ]] ||
      die 'Set the dedicated App Store Connect Developer team key, issuer and key material.'
    keydir="$HOME/.appstoreconnect/private_keys"
    mkdir -p "$keydir"
    key="$keydir/AuthKey_$OCF_APPLE_API_KEY_ID.p8"
    [[ ! -e "$key" && ! -L "$key" ]] || die 'The upload key path was unexpectedly in use.'
    trap 'rm -f -- "$key"' EXIT
    printf '%s\n' "$OCF_APPLE_API_P8" > "$key"
    unset OCF_APPLE_API_P8
    # Invoking from the clean private directory also avoids a repository
    # private_keys directory taking precedence in the credential search.
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 ]]; then
      prior=$(python3 "$control/packaging/apple/public-store-upload-reservation.py" verify IOS)
      python3 "$control/packaging/apple/public-store-build-asc.py" "$key" preflight IOS "$OCF_APPLE_BUILD_NUMBER" "$prior"
    fi
    cd "$root"
    # Pinned Xcode 26.5 altool 26.40.1 advertises the positional validation
    # form and --platform / kebab-case JSON options (observed on the TV proof).
    args=(--platform ios --apple-id 6852250373 --bundle-id "$OCF_APPLE_BUNDLE_ID"
      --bundle-version "$OCF_APPLE_BUILD_NUMBER" --bundle-short-version-string "$OCF_APPLE_VERSION"
      --api-key "$OCF_APPLE_API_KEY_ID" --api-issuer "$OCF_APPLE_API_ISSUER" --output-format json)
    rc=0
    printf 'APPLE_ALTOOL_VALIDATION_START platform=ios syntax=modern\n'
    xcrun altool --validate-app "$root/verified.ipa" "${args[@]}" > "$root/apple-validation.log" 2>&1 || rc=$?
    python3 "$control/packaging/apple/public-store-altool-result.py" IOS validation "$root/apple-validation.log" "$rc" "$(cat "$root/verified-sha256")" || :
    [[ "$rc" == 0 ]] ||
      die 'Apple rejected upload validation or authentication; no upload attempted.'
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 ]]; then
      # Validation itself may create the expected pending upload row. Do not
      # re-run the pre-validation absence predicate. Recheck immutable intent
      # and exact signed bytes before the one authorized send instead.
      python3 "$control/packaging/apple/public-store-upload-reservation.py" verify IOS >/dev/null
      [[ "$(shasum -a 256 "$root/verified.ipa" | cut -d ' ' -f1)" == "$(cat "$root/verified-sha256")" ]] || die 'IPA changed after provider validation.'
    fi
    rc=0
    printf 'APPLE_ALTOOL_UPLOAD_START platform=ios syntax=modern\n'
    xcrun altool --upload-app -f "$root/verified.ipa" "${args[@]}" > "$root/apple-upload.log" 2>&1 || rc=$?
    python3 "$control/packaging/apple/public-store-altool-result.py" IOS upload "$root/apple-upload.log" "$rc" "$(cat "$root/verified-sha256")" || :
    [[ "$rc" == 0 ]] ||
      die 'Upload outcome unknown; one-use public allocation remains consumed. Observe provider status; never retry this build.'
    echo 'Apple upload command accepted the IPA. Processing, tester availability and installation are not verified.' >> "$GITHUB_STEP_SUMMARY"
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 ]]; then
      eligible=$(python3 "$control/packaging/apple/public-store-build-asc.py" "$key" await-eligible IOS "$OCF_APPLE_BUILD_NUMBER")
      printf '%s\n' "$eligible"
      if [[ -n ${OCF_DELIVERY_QUEUE_INTENT_SHA256:-} ]]; then
        printf '%s\n' "$eligible" | python3 "$control/packaging/apple/public-store-queue-terminal.py" IOS "$root/verified.ipa" "$(cat "$root/verified-sha256")"
      fi
    fi
    ;;
  cleanup)
    if [[ -f "$root/installed-profile-uuid" ]]; then
      uuid=$(cat "$root/installed-profile-uuid")
      [[ "$uuid" =~ ^[0-9A-Fa-f-]{36}$ ]] && rm -f -- "$profiles/$uuid.mobileprovision"
    fi
    if [[ -e "$keychain" ]]; then
      security delete-keychain "$keychain" >/dev/null 2>&1 || :
    fi
    # The hosted runner is ephemeral; also delete signing material, IPA,
    # scratch, and raw tool logs even on failure.
    rm -rf -- "$root" "$RUNNER_TEMP/ocf-apple-production-source"
    ;;
  *) die 'Expected provision, build, upload or cleanup.' ;;
esac
