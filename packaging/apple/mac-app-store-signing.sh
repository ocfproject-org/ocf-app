#!/usr/bin/env bash
# Public/standard Store route: existing hard gates remain unconditional.
set +x
set -euo pipefail
source packaging/apple/mac-app-store-signing-core.sh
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
    mac_store_provision
    ;;
  build)
    gate
    mac_store_build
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
    mac_store_cleanup
    ;;
  *) die 'Expected provision, build, upload or cleanup.' ;;
esac
