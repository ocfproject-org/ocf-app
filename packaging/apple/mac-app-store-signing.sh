#!/usr/bin/env bash
# Public/standard Store upload: exact immutable allocation before signing; App Review acceptance is separate.
set +x
set -euo pipefail
# All fresh standard 1.0 build numbers are above the consumed .295.
# Use the existing v2 permissions/category/BOM fix, not the old rejected core.
source packaging/apple/mac-app-store-signing-core-v2.sh
gate() {
  python3 packaging/apple/release.py config
  [[ "${OCF_MAC_STORE_SIGNING_ENABLED:-}" == true ]] || die 'Signing not enabled.'
  python3 packaging/apple/public-store-source-admission.py
  python3 packaging/apple/public-store-upload-reservation.py verify MAC_OS >/dev/null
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
    prior=$(python3 "$control/packaging/apple/public-store-upload-reservation.py" verify MAC_OS)
    python3 "$control/packaging/apple/public-store-build-asc.py" "$key" preflight MAC_OS "$OCF_APPLE_BUILD_NUMBER" "$prior"
    cd "$root"
    # Pinned Xcode 26.5 altool 26.40.1 advertises the positional validation
    # form and --platform / kebab-case JSON options (observed on the TV proof).
    args=(--platform macos --apple-id 6852250373 --bundle-id "$OCF_APPLE_BUNDLE_ID"
      --bundle-version "$OCF_APPLE_BUILD_NUMBER" --bundle-short-version-string "$OCF_APPLE_VERSION"
      --api-key "$OCF_APPLE_API_KEY_ID" --api-issuer "$OCF_APPLE_API_ISSUER" --output-format json)
    rc=0
    printf 'APPLE_ALTOOL_VALIDATION_START platform=macos syntax=modern\n'
    xcrun altool --validate-app "$root/verified.pkg" "${args[@]}" > "$root/apple-validation.log" 2>&1 || rc=$?
    python3 "$control/packaging/apple/public-store-altool-result.py" MAC_OS validation "$root/apple-validation.log" "$rc" "$(cat "$root/verified.sha256")" || :
    [[ "$rc" == 0 ]] ||
      die 'Apple validation/authentication not confirmed. No upload attempted.'
    # Validation may create the expected pending row. Re-read exact immutable
    # allocation and signed bytes, not the pre-validation absence predicate.
    python3 "$control/packaging/apple/public-store-upload-reservation.py" verify MAC_OS >/dev/null
    [[ "$(shasum -a 256 "$root/verified.pkg" | cut -d ' ' -f1)" == "$(cat "$root/verified.sha256")" ]] || die 'Package changed after provider validation.'
    rc=0
    printf 'APPLE_ALTOOL_UPLOAD_START platform=macos syntax=modern\n'
    xcrun altool --upload-app -f "$root/verified.pkg" "${args[@]}" > "$root/apple-upload.log" 2>&1 || rc=$?
    python3 "$control/packaging/apple/public-store-altool-result.py" MAC_OS upload "$root/apple-upload.log" "$rc" "$(cat "$root/verified.sha256")" || :
    [[ "$rc" == 0 ]] ||
      die 'Upload outcome unknown; immutable reservation consumed. Observe provider status without retry.'
    echo 'Apple accepted Mac package upload command. Processing, review, TestFlight and installs are not verified.' >> "${GITHUB_STEP_SUMMARY:?}"
    eligible=$(python3 "$control/packaging/apple/public-store-build-asc.py" "$key" await-eligible MAC_OS "$OCF_APPLE_BUILD_NUMBER")
    printf '%s\n' "$eligible"
    if [[ -n ${OCF_DELIVERY_QUEUE_INTENT_SHA256:-} ]]; then
      printf '%s\n' "$eligible" | python3 "$control/packaging/apple/public-store-queue-terminal.py" MAC_OS "$root/verified.pkg" "$(cat "$root/verified.sha256")"
    fi
    ;;
  cleanup)
    mac_store_cleanup
    ;;
  *) die 'Expected provision, build, upload or cleanup.' ;;
esac
