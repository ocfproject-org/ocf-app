#!/usr/bin/env bash
# Gated Developer ID Application preparation. No App Store credentials here.
set +x
set -euo pipefail
umask 077
die() { printf 'macOS production: %s\n' "$1" >&2; exit 1; }
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS &&
   "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app &&
   "${GITHUB_REF:-}" == refs/heads/main && "${GITHUB_REF_PROTECTED:-}" == true ]] ||
  die 'Canonical protected main hosted runner required.'
root="${RUNNER_TEMP:?}/ocf-apple-notarization"
keychain="$root/ocf-developer-id.keychain-db"
work="$RUNNER_TEMP/ocf-apple-production-macos-source"
[[ ! -L "$root" && ! -L "$work" ]] || die 'Unexpected symlink.'
case "${1:-}" in
  provision)
    python3 packaging/apple/production-readiness.py macos
    python3 packaging/apple/release.py config
    [[ "$(git rev-parse HEAD)" == "$OCF_REVIEWED_SHA" ]] || die 'Source not reviewed.'
    [[ -n "${OCF_DEVELOPER_ID_P12_BASE64:-}" && -n "${OCF_DEVELOPER_ID_P12_PASSWORD:-}" ]] ||
      die 'Developer ID Application certificate and password are required.'
    mkdir "$root"
    printf '%s' "$OCF_DEVELOPER_ID_P12_BASE64" | base64 -D > "$root/developer-id.p12"
    password=$(openssl rand -hex 32)
    {
      security create-keychain -p "$password" "$keychain" &&
      security set-keychain-settings -lut 3600 "$keychain" &&
      security unlock-keychain -p "$password" "$keychain" &&
      security import "$root/developer-id.p12" -P "$OCF_DEVELOPER_ID_P12_PASSWORD" -T /usr/bin/codesign -t cert -f pkcs12 -k "$keychain" &&
      security set-key-partition-list -S apple-tool:,apple: -k "$password" "$keychain" &&
      security list-keychains -d user -s "$keychain" &&
      security find-identity -v -p codesigning "$keychain" > "$root/identities"
    } > "$root/keychain.log" 2>&1 || die 'Developer ID keychain provisioning failed.'
    rm -f "$root/developer-id.p12"
    # Select exactly one Developer ID Application identity, from the reviewed
    # team. Never accept an Installer, Apple Distribution or ad hoc identity.
    python3 packaging/apple/macos-release.py identity "$root/identities" "$OCF_APPLE_TEAM_ID" > "$root/cert-sha1"
    ;;
  build)
    python3 packaging/apple/production-readiness.py macos
    [[ -s "$root/cert-sha1" && "$(git rev-parse HEAD)" == "$OCF_REVIEWED_SHA" ]] || die 'No verified signing identity/source.'
    cert=$(cat "$root/cert-sha1")
    [[ "$cert" =~ ^[A-F0-9]{40}$ ]] || die 'Unexpected identity fingerprint.'
    mkdir "$work"
    git archive "$OCF_REVIEWED_SHA" | tar -xf - -C "$work"
    python3 packaging/apple/prepare-production.py "$work" "$RUNNER_TEMP/ocf-apple-public-stage" apple-macos-production "$OCF_REVIEWED_SHA" "$OCF_APPLE_BUILD_NUMBER"
    python3 packaging/apple/macos-release.py project "$work" "$OCF_APPLE_TEAM_ID" "$cert"
    cd "$work"
    before=$(shasum -a 256 pubspec.lock)
    flutter pub get --enforce-lockfile > "$root/pub.log" 2>&1
    [[ "$before" == "$(shasum -a 256 pubspec.lock)" ]] || die 'Locked dependencies changed.'
    flutter build macos --release --config-only --no-pub \
      --build-name "$OCF_APPLE_VERSION" --build-number "$OCF_APPLE_BUILD_NUMBER" \
      --dart-define=OCF_APPLE_PRODUCTION=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true \
      --dart-define="OCF_APP_VERSION=0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" \
      --dart-define="OCF_APP_BUILD=$OCF_APPLE_BUILD_NUMBER" > "$root/flutter.log" 2>&1 ||
      die 'Flutter configuration failed.'
    xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
      -destination 'generic/platform=macOS' -archivePath "$root/OCF.xcarchive" archive \
      ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO > "$root/archive.log" 2>&1 ||
      die 'Mac archive failed.'
    xcodebuild -exportArchive -archivePath "$root/OCF.xcarchive" -exportPath "$root/export" \
      -exportOptionsPlist "$work/DeveloperIDExport.plist" > "$root/export.log" 2>&1 ||
      die 'Developer ID export failed.'
    shopt -s nullglob
    apps=("$root"/export/*.app)
    [[ ${#apps[@]} == 1 && -d "${apps[0]}" ]] || die 'Expected one exported Mac app.'
    app="${apps[0]}"
    [[ "$app" == "$root/export/OCF.app" ]] || die 'Unexpected production application name.'
    exe=$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$app/Contents/Info.plist")
    [[ "$exe" == OCF ]] || die 'Unexpected executable name.'
    for binary in "$app/Contents/MacOS/$exe" "$app/Contents/Frameworks/App.framework/App" "$app/Contents/Frameworks/FlutterMacOS.framework/FlutterMacOS"; do
      [[ -f "$binary" ]]
      archs=$(xcrun lipo -archs "$binary")
      [[ "$archs" == 'x86_64 arm64' || "$archs" == 'arm64 x86_64' ]] || die 'Universal binary required.'
      xcrun vtool -show-build "$binary" > "$root/platform.log"
      grep -Eq '^[[:space:]]*platform MACOS[[:space:]]*$' "$root/platform.log"
    done
    assets="$app/Contents/Frameworks/App.framework/Versions/A/Resources/flutter_assets"
    python3 packaging/regular-locale-payload.py --channel apple-macos-production \
      --app-revision "$OCF_REVIEWED_SHA" --version-name "0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" \
      --version-code "$OCF_APPLE_BUILD_NUMBER" verify-apple-tree "$assets"
    cmp "$assets/CHANGELOG.md" "$RUNNER_TEMP/ocf-apple-public-stage/notes/bundled-changelog.md"
    python3 packaging/apple/verify-standard-apple-package.py privacy "$work/macos/Runner/PrivacyInfo.xcprivacy" "$app/Contents/Resources/PrivacyInfo.xcprivacy"
    python3 packaging/apple/verify-standard-apple-package.py standard-info "$app/Contents/Info.plist"
    codesign --verify --deep --strict "$app" > "$root/verify.log" 2>&1
    codesign -dv --verbose=4 "$app" > "$root/signature.log" 2>&1
    codesign -d --entitlements :- "$app" > "$root/entitlements.plist" 2> "$root/entitlements.log"
    python3 packaging/apple/macos-release.py inspect "$root" "$OCF_APPLE_TEAM_ID" "$OCF_APPLE_BUILD_NUMBER" "$work/macos/Runner/Release.entitlements"
    for arch in arm64 x86_64; do
      xcrun nm -arch "$arch" -gU "$app/Contents/MacOS/$exe" > "$root/symbols-$arch.log"
      for symbol in engine_new play_recording file_duration track_elapsed take_whole_track_receipt \
      play_timeline_effects_v6 play_timeline_effects_v7 play_timeline_effects_v8 \
      render_timeline_flac_v6 render_timeline_flac_v7 render_timeline_flac_v8 \
      take_whole_timeline_receipt record_start record_finish labs_visual_enable labs_visual_read; do
        grep -Eq " _ocf_${symbol}$" "$root/symbols-$arch.log" || die 'Missing native audio export.'
      done
    done
    ditto -c -k --sequesterRsrc --keepParent "$app" "$root/verified.zip"
    shasum -a 256 "$root/verified.zip" | cut -d ' ' -f1 > "$root/verified.sha256"
    echo 'Developer ID candidate verified only; not notarized or distributed.' >> "$GITHUB_STEP_SUMMARY"
    ;;
  notarize)
    python3 packaging/apple/production-readiness.py macos
    [[ "${OCF_NOTARIZATION_REQUESTED:-}" == true && "${OCF_NOTARIZATION_ENABLED:-}" == true &&
      "$(git rev-parse HEAD)" == "$OCF_REVIEWED_SHA" ]] || die 'Both notarization gates and exact source are required.'
    [[ -s "$root/verified.zip" && -s "$root/verified.sha256" &&
      "$(shasum -a 256 "$root/verified.zip" | cut -d ' ' -f1)" == "$(cat "$root/verified.sha256")" ]] ||
      die 'No exact verified candidate archive.'
    [[ -n "${OCF_NOTARY_APPLE_ID:-}" && -n "${OCF_NOTARY_APP_PASSWORD:-}" ]] || die 'Notarization credentials are missing.'
    xcrun notarytool submit "$root/verified.zip" --apple-id "$OCF_NOTARY_APPLE_ID" \
      --password "$OCF_NOTARY_APP_PASSWORD" --team-id "$OCF_APPLE_TEAM_ID" --wait --output-format json \
      > "$root/notary.json" 2> "$root/notary.log" || die 'Notarization submission or wait not confirmed.'
    python3 packaging/apple/macos-release.py accepted "$root/notary.json"
    app="$root/export/OCF.app"
    xcrun stapler staple "$app" > "$root/staple.log" 2>&1
    xcrun stapler validate "$app" > "$root/staple-validate.log" 2>&1
    spctl --assess --type execute "$app" > "$root/gatekeeper.log" 2>&1
    codesign --verify --deep --strict "$app" > "$root/notarized-verify.log" 2>&1
    ditto -c -k --sequesterRsrc --keepParent "$app" "$root/notarized.zip"
    printf 'Notarized, stapled and Gatekeeper-verified candidate SHA-256: %s (private runner only; no distribution)\n' \
      "$(shasum -a 256 "$root/notarized.zip" | cut -d ' ' -f1)" >> "$GITHUB_STEP_SUMMARY"
    ;;
  cleanup)
    if [[ -e "$keychain" ]]; then security delete-keychain "$keychain" >/dev/null 2>&1 || :; fi
    rm -rf -- "$root" "$work"
    ;;
  *) die 'Expected provision, build, notarize or cleanup.' ;;
esac
