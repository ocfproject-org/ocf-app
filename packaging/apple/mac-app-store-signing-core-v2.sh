#!/usr/bin/env bash
# Fresh-candidate-only production build path. The consumed .295 core remains
# byte-identical, including its historical proof and delivery admission.
source packaging/apple/mac-app-store-signing-core.sh
control=$(pwd)
work="$root/public-product"
helper="$control/packaging/apple/mac-store-proof-native-verifier.py"
[[ "${OCF_APPLE_BUILD_NUMBER:-}" =~ ^[1-9][0-9]{2,3}$ && "$OCF_APPLE_BUILD_NUMBER" -gt 295 ]] ||
  die 'Fresh Mac package core requires a higher exact admitted build.'
mac_store_build() {
    # Signing material remains in the private original root; public source
    # and build outputs use a readable creation mask inside that root.
    [[ -s "$root/verified-identities" && -s "$root/installed-profile-uuid" ]] || die 'No provisioned identities.'
    app_sha=$(sed -n '1p' "$root/verified-identities")
    installer=$(sed -n '2p' "$root/verified-identities")
    uuid=$(cat "$root/installed-profile-uuid")
    mkdir "$work"
    (
    umask 022
    git archive "$OCF_REVIEWED_SHA" | tar -xf - -C "$work"
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 && "$OCF_APPLE_VERSION" == 1.0 ]]; then
      python3 "$work/packaging/apple/prepare-production.py" "$work" "$RUNNER_TEMP/ocf-apple-public-stage" apple-macos-production "$OCF_REVIEWED_SHA" "$OCF_APPLE_BUILD_NUMBER"
      python3 "$control/packaging/apple/public-store-native-marketing.py" "$work" macos
    else
      python3 packaging/apple/prepare-production.py "$work" "$RUNNER_TEMP/ocf-apple-public-stage" apple-macos-production "$OCF_REVIEWED_SHA" "$OCF_APPLE_BUILD_NUMBER"
    fi
    notes_sha=$(shasum -a 256 "$RUNNER_TEMP/ocf-apple-public-stage/notes/bundled-changelog.md" | cut -d ' ' -f1)
    python3 "$work/packaging/stage-localized-release-notes.py" stage "$work" "0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" "$notes_sha"
    feature_args=()
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 && "$OCF_APPLE_VERSION" == 1.0 ]]; then
      feature_lines=$(python3 "$control/packaging/apple/production-feature-plumbing.py" stage macos-store "$work" "$root/production-features-macos.json")
      while IFS= read -r flag; do [[ -n "$flag" ]] && feature_args+=("$flag"); done <<< "$feature_lines"
    fi
    python3 "$helper" project "$work" "$OCF_APPLE_TEAM_ID" "$app_sha" "$uuid"
    python3 "$control/packaging/apple/mac-store-payload-permissions.py" normalize-source "$work" "$root"
    cd "$work"
    before=$(shasum -a 256 pubspec.lock)
    flutter pub get --enforce-lockfile > "$root/pub.log" 2>&1 || die 'Locked dependency resolution failed.'
    [[ "$before" == "$(shasum -a 256 pubspec.lock)" ]] || die 'Locked dependencies changed.'
    flutter build macos --release --config-only --no-pub \
      --build-name "$OCF_APPLE_VERSION" --build-number "$OCF_APPLE_BUILD_NUMBER" \
      --dart-define=OCF_APPLE_PRODUCTION=true --dart-define=OCF_REGULAR_LOCALE_PAYLOAD=true \
      --dart-define="OCF_APP_VERSION=0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" \
      --dart-define="OCF_APP_BUILD=$OCF_APPLE_BUILD_NUMBER" ${feature_args[@]+"${feature_args[@]}"} > "$root/flutter.log" 2>&1 ||
      die 'Flutter release configuration failed.'
    python3 "$control/packaging/apple/mac-store-payload-permissions.py" normalize-source "$work" "$root"
    xcodebuild -workspace macos/Runner.xcworkspace -scheme Runner -configuration Release \
      -destination 'generic/platform=macOS' -archivePath "$root/OCF.xcarchive" archive \
      ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO > "$root/archive.log" 2>&1 ||
      die 'Mac App Store archive failed. Private logs withheld.'
    )
    cd "$work"
    app="$root/OCF.xcarchive/Products/Applications/OCF.app"
    [[ -d "$app" && ! -L "$app" ]] || die 'Expected one production app in archive.'
    python3 "$control/packaging/apple/mac-store-payload-permissions.py" verify-app "$app"
    exe=$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$app/Contents/Info.plist")
    [[ "$exe" == OCF ]] || die 'Unexpected production executable.'
    bash packaging/apple/mac-app-store-runtime-check.sh "$work" "$app" ||
      die 'Universal Mac runtime ABI, native localized permissions or exact privacy resources failed.'
    assets="$app/Contents/Frameworks/App.framework/Versions/A/Resources/flutter_assets"
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 && "$OCF_APPLE_VERSION" == 1.0 ]]; then
      python3 "$control/packaging/apple/production-feature-plumbing.py" verify macos-store "$work" "$root/production-features-macos.json" --flutter-assets "$assets" --app "$app"
    fi
    python3 packaging/regular-locale-payload.py --channel apple-macos-production \
      --app-revision "$OCF_REVIEWED_SHA" --version-name "0.1.0-alpha.$OCF_APPLE_BUILD_NUMBER" \
      --version-code "$OCF_APPLE_BUILD_NUMBER" verify-apple-tree "$assets" ||
      die 'Production locale payload failed.'
    cmp "$assets/CHANGELOG.md" "$RUNNER_TEMP/ocf-apple-public-stage/notes/bundled-changelog.md"
    for locale in es fr pt-BR zh-Hans; do
      cmp "$assets/assets/help/release-notes-$locale.json" "$work/assets/help/release-notes-$locale.json"
    done
    [[ -f "$app/Contents/Resources/PrivacyInfo.xcprivacy" ]] || die 'Privacy manifest not packaged.'
    plutil -lint "$app/Contents/Resources/PrivacyInfo.xcprivacy" > "$root/privacy.log" 2>&1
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
    (umask 022; productbuild --component "$app" /Applications --sign "$installer" --keychain "$keychain" \
      "$root/verified.pkg") > "$root/productbuild.log" 2>&1 || die 'Mac App Store package creation failed.'
    pkgutil --check-signature "$root/verified.pkg" > "$root/package-signature.log" 2>&1 ||
      die 'Installer package signature validation failed.'
    python3 "$helper" package-signature "$root/package-signature.log" "$installer" "$(cat "$root/installer-cert-sha256")"
    (umask 022; pkgutil --expand-full "$root/verified.pkg" "$root/expanded") > "$root/package-expand.log" 2>&1 ||
      die 'Could not inspect exact package payload.'
    packaged=$(python3 "$helper" package-tree "$app" "$root/expanded")
    python3 "$control/packaging/apple/mac-store-payload-permissions.py" verify-bom "$packaged" "$root/expanded"
    codesign --verify --deep --strict "$packaged" > "$root/packaged-signature.log" 2>&1 ||
      die 'Packaged app signature verification failed.'
    shasum -a 256 "$root/verified.pkg" | cut -d ' ' -f1 > "$root/verified.sha256"
    if [[ "${OCF_APPLE_PUBLIC_STORE_VERSION:-}" == 1.0 && "$OCF_APPLE_VERSION" == 1.0 ]]; then
      sources_state=$(python3 -c 'import json,sys; r=json.load(open(sys.argv[1])); assert type(r["sources"]) is bool; print("required" if r["sources"] else "held")' "$root/production-features-macos.json")
      case "$sources_state" in
        required)
          # Same signed candidate, no second app archive, SDK build or re-sign.
          bash "$work/packaging/apple/signed-mac-sources-ui/prove.sh" "$packaged" "$root/verified.pkg" "$root/production-features-macos.json" > "$root/signed-sources-runtime.json" ||
            die 'Actual signed Mac device-only bookmark UI qualification pending; retain package identity, no upload attempted.'
          ;;
        held) ;;
        *) die 'Invalid exact Sources feature receipt.' ;;
      esac
    fi
    printf 'Verified Mac App Store package SHA-256: %s (private runner only; no upload/distribution yet)\n' \
      "$(cat "$root/verified.sha256")" >> "${GITHUB_STEP_SUMMARY:?}"
}
