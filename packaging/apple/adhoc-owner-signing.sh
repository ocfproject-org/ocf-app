#!/usr/bin/env bash
# Dedicated one-device private signer. No App Store upload capability.
set +x
set -euo pipefail
umask 077

die() { printf 'Apple release: %s\n' "$1" >&2; exit 1; }
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS &&
    "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app &&
    "${GITHUB_REF:-}" == refs/heads/main && "${GITHUB_REF_PROTECTED:-}" == true ]] ||
  die 'Run this only on protected main in the canonical hosted repository.'
root="${RUNNER_TEMP:?}/ocf-apple-adhoc-owner"
keychain="$root/ocf-apple.keychain-db"
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
control="$(pwd -P)"
helper="$control/packaging/apple/adhoc-owner-release.py"
admission="$control/packaging/apple/adhoc-owner-admission.py"
[[ ! -L "$root" && ! -L "$profiles" ]] || die 'Unexpected state directory symlink.'

case "${1:-}" in
  provision)
    python3 "$admission"
    [[ -n "${OCF_APPLE_P12_BASE64:-}" && -n "${OCF_APPLE_P12_PASSWORD:-}" &&
        -n "${OCF_APPLE_PROFILE_BASE64:-}" ]] ||
      die 'Required Apple Distribution certificate/password/profile secrets are missing.'
    [[ "${OCF_ADHOC_PROFILE_SHA256:-}" =~ ^[0-9a-f]{64}$ &&
        "${OCF_ADHOC_DEVICE_SHA256:-}" =~ ^[0-9a-f]{64}$ &&
        "${OCF_ADHOC_CERT_SHA256:-}" =~ ^[0-9a-f]{64}$ &&
        -n "${OCF_ADHOC_RECIPIENT_PUBLIC_KEY_BASE64:-}" ]] || die 'Private owner bindings are missing.'
    mkdir "$root"
    printf '%s\n' "$OCF_ADHOC_PROFILE_SHA256" "$OCF_ADHOC_DEVICE_SHA256" "$OCF_ADHOC_CERT_SHA256" > "$root/profile-pins"
    printf '%s' "$OCF_ADHOC_RECIPIENT_PUBLIC_KEY_BASE64" | base64 -D > "$root/recipient.pem"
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
    python3 "$admission"
    work="${RUNNER_TEMP:?}/ocf-apple-production-source"
    [[ -d "$work" && ! -L "$work" && ! -e "$work/.git" ]] || die 'Missing staged production archive.'
    cd "$work"
    python3 "$helper" prepare "$root"
    plutil -lint ios/Runner.xcodeproj/project.pbxproj > "$root/project.log" 2>&1 ||
      die 'Xcode Release configuration did not validate.'
    [[ ! -e build/ios/ipa ]] || die 'An old IPA output directory already exists.'
    flutter build ipa --release --no-pub --build-name "$OCF_APPLE_VERSION" \
      --build-number "$OCF_APPLE_BUILD_NUMBER" \
      --dart-define=OCF_APPLE_PRODUCTION=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true \
      --dart-define="OCF_APP_VERSION=0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" \
      --dart-define="OCF_APP_BUILD=$OCF_APPLE_BUILD_NUMBER" --export-options-plist "$root/ExportOptions.plist" \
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
    # The packaged privacy manifest must be the audited exact source manifest.
    python3 -c 'import plistlib,sys; assert plistlib.load(open(sys.argv[1], "rb")) == plistlib.load(open(sys.argv[2], "rb"))' "$app/PrivacyInfo.xcprivacy" "$work/ios/Runner/PrivacyInfo.xcprivacy" ||
      die 'Packaged privacy manifest differs from reviewed source.'
    plutil -lint "$app/PrivacyInfo.xcprivacy" > "$root/privacy.log" 2>&1 || die 'Malformed packaged privacy manifest.'
    python3 "$control/packaging/apple/verify-native-localized-permissions.py" "$work" "$app" ios || die 'Exact native localized microphone permission resource mismatch.'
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
    python3 "$control/packaging/apple/verify-runtime-native-exports.py" "$work" "$app/$exe" "$root/runtime-exports.log" ||
      die 'Ordinary Apple runtime audio ABI or unadmitted visual feature contract failed.'
    {
      codesign --verify --deep --strict "$app" &&
      codesign -d --entitlements :- "$app" > "$root/signed-entitlements.plist" &&
      codesign -d --extract-certificates="$root/signing-leaf" "$app" &&
      security cms -D -i "$app/embedded.mobileprovision" > "$root/embedded-profile.plist"
    } > "$root/inspect.log" 2>&1 || die 'Could not verify IPA signature and inspect its signing artifacts.'
    cp "$app/embedded.mobileprovision" "$root/embedded.mobileprovision"
    python3 "$helper" inspect "$root" > "$root/verified-sha256"
    "$RUNNER_TEMP/ocf-adhoc-python/bin/python" "$control/packaging/apple/adhoc-owner-transfer.py" encrypt "$root/recipient.pem" "$root/verified.ipa" "$root/owner-ipa.enc" --verified-sha "$root/verified-sha256" --workflow "$GITHUB_SHA" --run "$GITHUB_RUN_ID"
    test -s "$root/owner-ipa.enc"
    rm -f -- "$root/verified.ipa"

    printf 'Verified and owner-encrypted device IPA: version %s, build %s; SHA-256 %s\n' \
      "$OCF_APPLE_VERSION" "$OCF_APPLE_BUILD_NUMBER" "$(cat "$root/verified-sha256")" >> "$GITHUB_STEP_SUMMARY"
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
  *) die 'Expected provision, build or cleanup.' ;;
esac
