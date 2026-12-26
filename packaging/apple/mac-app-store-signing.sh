#!/usr/bin/env bash
# Gated native Mac App Store route, never Developer ID/notarytool.
set +x
set -euo pipefail
umask 077
die() { printf 'Mac App Store preparation: %s\n' "$1" >&2; exit 1; }
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS &&
   "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app &&
   "${GITHUB_REF:-}" == refs/heads/main && "${GITHUB_REF_PROTECTED:-}" == true ]] ||
  die 'Canonical protected main hosted runner required.'
root="${RUNNER_TEMP:?}/ocf-mac-app-store"
keychain="$root/ocf-mac-store.keychain-db"
work="$RUNNER_TEMP/ocf-apple-production-mac-store-source"
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
helper=packaging/apple/mac-app-store-release.py
[[ ! -L "$root" && ! -L "$work" && ! -L "$profiles" ]] || die 'Unexpected state directory symlink.'
gate() {
  python3 packaging/apple/production-readiness.py macos
  python3 packaging/apple/mac-app-store-readiness.py
  python3 packaging/apple/release.py config
  [[ "${OCF_MAC_STORE_SIGNING_ENABLED:-}" == true &&
     "$(git rev-parse HEAD)" == "$OCF_REVIEWED_SHA" ]] || die 'Signing not enabled or source not reviewed.'
}
case "${1:-}" in
  provision)
    gate
    [[ -n "${OCF_APPLE_P12_BASE64:-}" && -n "${OCF_APPLE_P12_PASSWORD:-}" &&
       -n "${OCF_MAC_PROFILE_BASE64:-}" && -n "${OCF_MAC_INSTALLER_P12_BASE64:-}" &&
       -n "${OCF_MAC_INSTALLER_P12_PASSWORD:-}" ]] || die 'Required Mac store signing material missing.'
    mkdir "$root"
    printf '%s' "$OCF_APPLE_P12_BASE64" | base64 -D > "$root/distribution.p12"
    printf '%s' "$OCF_MAC_INSTALLER_P12_BASE64" | base64 -D > "$root/installer.p12"
    printf '%s' "$OCF_MAC_PROFILE_BASE64" | base64 -D > "$root/input.provisionprofile"
    security cms -D -i "$root/input.provisionprofile" > "$root/expected-profile.plist" 2> "$root/profile.log" ||
      die 'Could not decode Mac Store profile.'
    uuid=$(python3 "$helper" profile "$root/expected-profile.plist")
    mkdir -p "$profiles"
    profile="$profiles/$uuid.provisionprofile"
    [[ ! -e "$profile" && ! -L "$profile" ]] || die 'Profile already exists; refusing overwrite.'
    printf '%s\n' "$uuid" > "$root/installed-profile-uuid"
    cp "$root/input.provisionprofile" "$profile"
    password=$(openssl rand -hex 32)
    {
      security create-keychain -p "$password" "$keychain" &&
      security set-keychain-settings -lut 3600 "$keychain" &&
      security unlock-keychain -p "$password" "$keychain" &&
      security import "$root/distribution.p12" -P "$OCF_APPLE_P12_PASSWORD" -T /usr/bin/codesign -t cert -f pkcs12 -k "$keychain" &&
      security import "$root/installer.p12" -P "$OCF_MAC_INSTALLER_P12_PASSWORD" -T /usr/bin/productbuild -t cert -f pkcs12 -k "$keychain" &&
      security set-key-partition-list -S apple-tool:,apple: -k "$password" "$keychain" &&
      security list-keychains -d user -s "$keychain" &&
      security find-identity -v -p basic "$keychain" > "$root/identities"
    } > "$root/keychain.log" 2>&1 || die 'Private Mac store keychain provisioning failed.'
    python3 "$helper" identities "$root/identities" "$OCF_APPLE_TEAM_ID" > "$root/verified-identities"
    installer=$(sed -n '2p' "$root/verified-identities")
    security find-certificate -c "$installer" -p "$keychain" > "$root/installer-cert.pem" 2> "$root/installer-cert.log" ||
      die 'Could not identify installer certificate.'
    [[ "$(grep -c '^-----BEGIN CERTIFICATE-----$' "$root/installer-cert.pem")" == 1 ]] ||
      die 'Expected one installer certificate.'
    openssl x509 -in "$root/installer-cert.pem" -outform DER | shasum -a 256 | cut -d ' ' -f1 > "$root/installer-cert-sha256"
    rm -f -- "$root/distribution.p12" "$root/installer.p12" "$root/input.provisionprofile"
    ;;
  build)
    gate
    [[ -s "$root/verified-identities" && -s "$root/installed-profile-uuid" ]] || die 'No provisioned identities.'
    app_sha=$(sed -n '1p' "$root/verified-identities")
    installer=$(sed -n '2p' "$root/verified-identities")
    uuid=$(cat "$root/installed-profile-uuid")
    mkdir "$work"
    git archive "$OCF_REVIEWED_SHA" | tar -xf - -C "$work"
    python3 packaging/apple/prepare-production.py "$work" "$RUNNER_TEMP/ocf-apple-public-stage" apple-macos-production "$OCF_REVIEWED_SHA" "$OCF_APPLE_BUILD_NUMBER"
    python3 "$helper" project "$work" "$OCF_APPLE_TEAM_ID" "$app_sha" "$uuid"
    cd "$work"
    before=$(shasum -a 256 pubspec.lock)
    flutter pub get --enforce-lockfile > "$root/pub.log" 2>&1 || die 'Locked dependency resolution failed.'
    [[ "$before" == "$(shasum -a 256 pubspec.lock)" ]] || die 'Locked dependencies changed.'
    flutter build macos --release --config-only --no-pub \
      --build-name "$OCF_APPLE_VERSION" --build-number "$OCF_APPLE_BUILD_NUMBER" \
      --dart-define=OCF_APPLE_PRODUCTION=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true \
      --dart-define="OCF_APP_VERSION=0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" \
      --dart-define="OCF_APP_BUILD=$OCF_APPLE_BUILD_NUMBER" > "$root/flutter.log" 2>&1 ||
      die 'Flutter release configuration failed.'
    xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
      -destination 'generic/platform=macOS' -archivePath "$root/OCF.xcarchive" archive \
      ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO > "$root/archive.log" 2>&1 ||
      die 'Mac App Store archive failed. Private logs withheld.'
    app="$root/OCF.xcarchive/Products/Applications/OCF.app"
    [[ -d "$app" && ! -L "$app" ]] || die 'Expected one production app in archive.'
    exe=$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$app/Contents/Info.plist")
    [[ "$exe" == OCF ]] || die 'Unexpected production executable.'
    for binary in "$app/Contents/MacOS/$exe" "$app/Contents/Frameworks/App.framework/App" "$app/Contents/Frameworks/FlutterMacOS.framework/FlutterMacOS"; do
      [[ -f "$binary" ]] || die 'Missing native binary.'
      archs=$(xcrun lipo -archs "$binary")
      [[ "$archs" == 'x86_64 arm64' || "$archs" == 'arm64 x86_64' ]] || die 'Universal ARM64/x86_64 binary required.'
      for arch in arm64 x86_64; do
        xcrun vtool -arch "$arch" -show-build "$binary" > "$root/platform.log"
        grep -Eq '^[[:space:]]*platform MACOS[[:space:]]*$' "$root/platform.log" || die 'Unexpected binary platform.'
      done
    done
    for arch in arm64 x86_64; do
      xcrun nm -arch "$arch" -gU "$app/Contents/MacOS/$exe" > "$root/symbols-$arch.log"
      for symbol in engine_new play_recording file_duration track_elapsed take_whole_track_receipt \
        play_timeline_effects_v6 play_timeline_effects_v7 play_timeline_effects_v8 \
        render_timeline_flac_v6 render_timeline_flac_v7 render_timeline_flac_v8 \
        take_whole_timeline_receipt record_start record_finish labs_visual_enable labs_visual_read; do
        grep -Eq " _ocf_${symbol}$" "$root/symbols-$arch.log" || die 'Missing native audio export.'
      done
    done
    assets="$app/Contents/Frameworks/App.framework/Versions/A/Resources/flutter_assets"
    python3 packaging/regular-locale-payload.py --channel apple-macos-production \
      --app-revision "$OCF_REVIEWED_SHA" --version-name "0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" \
      --version-code "$OCF_APPLE_BUILD_NUMBER" verify-apple-tree "$assets" ||
      die 'Production locale payload failed.'
    cmp "$assets/CHANGELOG.md" "$RUNNER_TEMP/ocf-apple-public-stage/notes/bundled-changelog.md"
    python3 packaging/apple/verify-standard-apple-package.py privacy "$work/macos/Runner/PrivacyInfo.xcprivacy" "$app/Contents/Resources/PrivacyInfo.xcprivacy"
    plutil -lint "$app/Contents/Resources/PrivacyInfo.xcprivacy" > "$root/privacy.log" 2>&1
    python3 packaging/apple/verify-standard-apple-package.py standard-info "$app/Contents/Info.plist"
    python3 packaging/apple/verify-standard-apple-package.py category "$work/macos/Runner/Info.plist" "$app/Contents/Info.plist"
    cp "$app/Contents/Info.plist" "$root/info.plist"
    {
      codesign --verify --deep --strict "$app" &&
      codesign -dv --verbose=4 "$app" > "$root/signature.log" 2>&1 &&
      codesign -d --entitlements :- "$app" > "$root/entitlements.plist" &&
      codesign -d --extract-certificates="$root/signing-leaf" "$app" &&
      cmp "$app/Contents/embedded.provisionprofile" "$profiles/$uuid.provisionprofile" &&
      security cms -D -i "$app/Contents/embedded.provisionprofile" > "$root/embedded-profile.plist"
    } > "$root/verify.log" 2>&1 || die 'App signature, embedded profile or inspection failed.'
    python3 "$helper" inspect "$root" "$work/macos/Runner/Release.entitlements"
    # Apple's Packaging Mac software guidance: a single app, Mac App Store
    # Installer Distribution identity. The archive app is already signed.
    productbuild --component "$app" /Applications --sign "$installer" --keychain "$keychain" \
      "$root/verified.pkg" > "$root/productbuild.log" 2>&1 || die 'Mac App Store package creation failed.'
    pkgutil --check-signature "$root/verified.pkg" > "$root/package-signature.log" 2>&1 ||
      die 'Installer package signature validation failed.'
    python3 "$helper" package-signature "$root/package-signature.log" "$installer" "$(cat "$root/installer-cert-sha256")"
    pkgutil --expand-full "$root/verified.pkg" "$root/expanded" > "$root/package-expand.log" 2>&1 ||
      die 'Could not inspect exact package payload.'
    packaged=$(python3 "$helper" package-tree "$app" "$root/expanded")
    codesign --verify --deep --strict "$packaged" > "$root/packaged-signature.log" 2>&1 ||
      die 'Packaged app signature verification failed.'
    shasum -a 256 "$root/verified.pkg" | cut -d ' ' -f1 > "$root/verified.sha256"
    printf 'Verified Mac App Store package SHA-256: %s (private runner only; no upload/distribution yet)\n' \
      "$(cat "$root/verified.sha256")" >> "${GITHUB_STEP_SUMMARY:?}"
    ;;
  upload)
    gate
    [[ "${OCF_MAC_STORE_UPLOAD_REQUESTED:-}" == true && "${OCF_MAC_STORE_UPLOAD_ENABLED:-}" == true ]] ||
      die 'Both explicit upload gates are required.'
    [[ -s "$root/verified.pkg" && -s "$root/verified.sha256" &&
       "$(shasum -a 256 "$root/verified.pkg" | cut -d ' ' -f1)" == "$(cat "$root/verified.sha256")" ]] ||
       die 'No exact verified Mac package.'
    [[ "${OCF_APPLE_API_KEY_ID:-}" =~ ^[A-Z0-9]{10}$ &&
       "${OCF_APPLE_API_ISSUER:-}" =~ ^[A-Fa-f0-9]{8}(-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}$ &&
       "${OCF_APPLE_API_P8:-}" == *'BEGIN PRIVATE KEY'* ]] || die 'Missing existing Developer-role upload credentials.'
    keydir="$HOME/.appstoreconnect/private_keys"
    [[ ! -L "$HOME/.appstoreconnect" && ! -L "$keydir" ]] || die 'Unexpected upload key directory symlink.'
    mkdir -p "$keydir"
    key="$keydir/AuthKey_$OCF_APPLE_API_KEY_ID.p8"
    [[ ! -e "$key" && ! -L "$key" ]] || die 'Upload key path already in use.'
    trap 'rm -f -- "$key"' EXIT
    printf '%s\n' "$OCF_APPLE_API_P8" > "$key"
    unset OCF_APPLE_API_P8
    cd "$root"
    xcrun altool --validate-app --type macos -f "$root/verified.pkg" \
      --apiKey "$OCF_APPLE_API_KEY_ID" --apiIssuer "$OCF_APPLE_API_ISSUER" > "$root/apple-validation.log" 2>&1 ||
      die 'Apple validation/authentication not confirmed. No upload attempted.'
    xcrun altool --upload-app --type macos -f "$root/verified.pkg" \
      --apiKey "$OCF_APPLE_API_KEY_ID" --apiIssuer "$OCF_APPLE_API_ISSUER" > "$root/apple-upload.log" 2>&1 ||
      die 'Upload not confirmed. Check App Store Connect before retrying the build number.'
    echo 'Apple accepted Mac package upload command. Processing, review, TestFlight and installs are not verified.' >> "${GITHUB_STEP_SUMMARY:?}"
    ;;
  cleanup)
    if [[ -f "$root/installed-profile-uuid" ]]; then
      uuid=$(cat "$root/installed-profile-uuid")
      [[ "$uuid" =~ ^[0-9A-Fa-f-]{36}$ ]] && rm -f -- "$profiles/$uuid.provisionprofile"
    fi
    if [[ -e "$keychain" ]]; then security delete-keychain "$keychain" >/dev/null 2>&1 || :; fi
    rm -rf -- "$root" "$work"
    ;;
  *) die 'Expected provision, build, upload or cleanup.' ;;
esac
