#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Signing helper: active workflow permits private proof only. Upload template remains dormant.
set +x
set -euo pipefail
umask 077
control="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
helper="$control/packaging/apple/tvos-release-draft"
state="${RUNNER_TEMP:?}/ocf-tvos-private"
source="${RUNNER_TEMP:?}/ocf-tvos-product"
keychain="$state/tv.keychain-db"
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
fail() { echo 'TV distribution operation failed closed. Private tool logs withheld.' >&2; exit 1; }
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == macOS && "${RUNNER_ENVIRONMENT:-}" == github-hosted && "${GITHUB_REPOSITORY:-}" == ocfproject-org/ocf-app && "${GITHUB_REF:-}" == refs/heads/main && "${GITHUB_REF_PROTECTED:-}" == true && "${GITHUB_RUN_ATTEMPT:-}" == 1 ]] || fail
[[ ! -L "$state" && ! -L "$profiles" && ! -L "$source" ]] || fail
admit() { python3 "$helper/admission.py" admit; }
inspect_app() {
    local app="$1" evidence="$2" exe="$1/OCFTVDistribution"
    [[ -d "$app" && -f "$exe" && "$(xcrun lipo -archs "$exe")" == arm64 ]] || fail
    xcrun vtool -show-build "$exe" > "$evidence/platform.txt"
    grep -Eq '^[[:space:]]*platform TVOS[[:space:]]*$' "$evidence/platform.txt" || fail
    nm -u "$exe" > "$evidence/imports.txt"; nm -gU "$exe" > "$evidence/exports.txt"
    /usr/bin/assetutil --info "$app/Assets.car" > "$evidence/assets.json"
    {
      codesign --verify --deep --strict "$app" &&
      codesign -d --entitlements :- "$app" > "$evidence/entitlements.plist" &&
      codesign -d --extract-certificates="$evidence/signing-leaf" "$app" &&
      security cms -D -i "$app/embedded.mobileprovision" > "$evidence/embedded-profile.plist"
    } > "$evidence/inspect.log" 2>&1 || fail
}

case "${1:-}" in
  source)
    admit
    [[ "$(uname -m)" == arm64 && "$(xcodebuild -version)" == $'Xcode 26.5\nBuild version 17F42' && "$(xcrun --sdk appletvos --show-sdk-version)" == 26.5 ]] || fail
    [[ ! -e "$state" && ! -e "$source" ]] || fail
    mkdir "$state"
    git -C "$control" worktree add --detach "$source" "$OCF_TVOS_SOURCE_SHA"
    test "$(git -C "$source" rev-parse HEAD)" = "$OCF_TVOS_SOURCE_SHA"
    test -z "$(git -C "$source" status --porcelain)"
    sdk=$(xcrun --sdk appletvos --show-sdk-path)
    cmake -S "$source/native" -B "$state/native" -G 'Unix Makefiles' -DCMAKE_SYSTEM_NAME=tvOS \
      -DCMAKE_OSX_SYSROOT="$sdk" -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 \
      -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY -DCMAKE_BUILD_TYPE=Release -DOCF_APPLE_STATIC_ENGINE=ON \
      -DOCF_LABS_VISUAL_AUDIO=OFF -DOCF_LABS_CONTINUOUS_ANALYSIS=OFF > "$state/configure.log" 2>&1 || fail
    cmake --build "$state/native" --target ocf_engine --parallel 4 > "$state/native.log" 2>&1 || fail
    ;;
  provision)
    admit
    [[ -d "$state" && ! -e "$keychain" && -n "${OCF_APPLE_P12_BASE64:-}" && -n "${OCF_APPLE_P12_PASSWORD:-}" && -n "${OCF_TVOS_PROFILE_BASE64:-}" ]] || fail
    printf '%s' "$OCF_APPLE_P12_BASE64" | base64 -D > "$state/distribution.p12"
    printf '%s' "$OCF_TVOS_PROFILE_BASE64" | base64 -D > "$state/input.mobileprovision"
    unset OCF_APPLE_P12_BASE64 OCF_TVOS_PROFILE_BASE64
    security cms -D -i "$state/input.mobileprovision" > "$state/input-profile.plist" 2> "$state/cms.log" || fail
    uuid=$(python3 "$helper/payload.py" profile "$state")
    [[ "$uuid" =~ ^[0-9A-Fa-f-]{36}$ ]] || fail
    mkdir -p "$profiles"; profile="$profiles/$uuid.mobileprovision"
    [[ ! -e "$profile" && ! -L "$profile" ]] || fail
    printf '%s\n' "$uuid" > "$state/installed-profile-uuid"
    cp "$state/input.mobileprovision" "$profile"
    password=$(openssl rand -hex 32)
    security list-keychains -d user > "$state/prior-keychains"
    {
      security create-keychain -p "$password" "$keychain" &&
      security set-keychain-settings -lut 3600 "$keychain" &&
      security unlock-keychain -p "$password" "$keychain" &&
      security import "$state/distribution.p12" -P "$OCF_APPLE_P12_PASSWORD" -T /usr/bin/codesign -t cert -f pkcs12 -k "$keychain" &&
      security set-key-partition-list -S apple-tool:,apple: -k "$password" "$keychain" &&
      security list-keychains -d user -s "$keychain" &&
      [[ "$(security find-identity -v -p codesigning "$keychain" | grep -c 'Apple Distribution:')" == 1 ]]
    } > "$state/keychain.log" 2>&1 || fail
    unset password OCF_APPLE_P12_PASSWORD
    rm -f "$state/distribution.p12" "$state/input.mobileprovision"
    ;;
  build)
    admit
    [[ -s "$state/installed-profile-uuid" && -f "$keychain" ]] || fail
    export OCF_TVOS_CONTROL_ROOT="$control" OCF_TVOS_SIGNED_CONTEXT=YES OCF_TVOS_PROFILE_UUID="$(cat "$state/installed-profile-uuid")" OCF_TVOS_KEYCHAIN="$keychain"
    export OCF_ENGINE_LIB="$state/native/libocf_engine.a" OCF_FLAC_LIB="$state/native/third_party/libflac/libocf_flac.a"
    [[ -f "$OCF_ENGINE_LIB" && -f "$OCF_FLAC_LIB" ]] || fail
    xcodebuild -project "$source/tvos/distribution/OCFTVSigned.xcodeproj" -scheme OCFTVSigned -configuration Release -sdk appletvos -destination 'generic/platform=tvOS' \
      -derivedDataPath "$state/derived" -archivePath "$state/TV.xcarchive" \
      "OCF_TVOS_CONTROL_ROOT=$control" OCF_TVOS_SIGNED_CONTEXT=YES "OCF_TVOS_PROFILE_UUID=$OCF_TVOS_PROFILE_UUID" "OCF_TVOS_KEYCHAIN=$keychain" \
      "OCF_TVOS_VERSION=$OCF_TVOS_VERSION" "OCF_TVOS_BUILD=$OCF_TVOS_BUILD" "OCF_TVOS_SOURCE_SHA=$OCF_TVOS_SOURCE_SHA" \
      "OCF_ENGINE_LIB=$OCF_ENGINE_LIB" "OCF_FLAC_LIB=$OCF_FLAC_LIB" archive > "$state/archive.log" 2>&1 || fail
    mkdir "$state/archive-evidence"
    app="$state/TV.xcarchive/Products/Applications/OCFTVDistribution.app"
    inspect_app "$app" "$state/archive-evidence"
    python3 "$helper/payload.py" archive "$state/archive-evidence" "$source" "$app"
    python3 "$helper/payload.py" export-options "$state"
    xcodebuild -exportArchive -archivePath "$state/TV.xcarchive" -exportPath "$state/export" -exportOptionsPlist "$state/ExportOptions.plist" > "$state/export.log" 2>&1 || fail
    shopt -s nullglob; ipas=("$state"/export/*.ipa); [[ ${#ipas[@]} == 1 && -s "${ipas[0]}" ]] || fail
    cp "${ipas[0]}" "$state/verified.ipa"
    unzip -tq "$state/verified.ipa" > "$state/unzip.log" 2>&1 || fail
    mkdir "$state/unpacked"; ditto -x -k "$state/verified.ipa" "$state/unpacked" > "$state/ditto.log" 2>&1 || fail
    apps=("$state"/unpacked/Payload/*.app); [[ ${#apps[@]} == 1 && -d "${apps[0]}" ]] || fail
    app="${apps[0]}"
    inspect_app "$app" "$state"
    python3 "$helper/payload.py" payload "$state" "$source" "$app"
    ;;
  witness)
    admit
    test "${OCF_TVOS_MODE:-}" = proof
    test -s "$state/signed-receipt.json" && test -s "$state/verified.ipa"
    dest="$RUNNER_TEMP/ocf-tvos-proof-public"; mkdir "$dest"; cp "$state/signed-receipt.json" "$dest/"
    ;;
  upload)
    admit; python3 "$helper/admission.py" reserved; test "$OCF_TVOS_MODE" = upload
    test -s "$state/signed-receipt.json" && test -s "$state/verified.ipa"
    verify_hash() { python3 - "$state" <<'PY'
import hashlib,json,sys
from pathlib import Path
r=Path(sys.argv[1]);assert hashlib.sha256((r/'verified.ipa').read_bytes()).hexdigest()==json.loads((r/'signed-receipt.json').read_text())['ipa_sha256']
PY
    }
    verify_hash
    [[ "${OCF_APPLE_API_KEY_ID:-}" =~ ^[A-Z0-9]{10}$ && "${OCF_APPLE_API_ISSUER:-}" =~ ^[0-9A-Fa-f-]{36}$ && "${OCF_APPLE_API_P8:-}" == *'BEGIN PRIVATE KEY'* ]] || fail
    dir="$HOME/.appstoreconnect/private_keys"; mkdir -p "$dir"; key="$dir/AuthKey_$OCF_APPLE_API_KEY_ID.p8"; [[ ! -e "$key" && ! -L "$key" ]] || fail
    trap 'rm -f -- "$key"' EXIT; printf '%s\n' "$OCF_APPLE_API_P8" > "$key"; unset OCF_APPLE_API_P8
    cd "$state"
    python3 "$helper/provider.py" "$key" preflight-reserved
    # --help may return usage status; inspect the actual installed public
    # help/man type declaration rather than guessing tvOS vs appletvos.
    if xcrun altool --help > "$state/altool-help.log" 2>&1; then help_rc=0; else help_rc=$?; fi
    if MANPAGER=cat man -P cat altool > "$state/altool-man.log" 2>&1; then :; else :; fi
    capability=$(python3 "$helper/altool-diagnostic.py" help "$state/altool-help.log" "$state/altool-man.log" "$help_rc") || fail
    read -r platform format <<< "$capability"
    [[ "$platform" == appletvos || "$platform" == tvos ]] || fail
    fmt=(); [[ "$format" != xml ]] || fmt=(--output-format xml)
    echo "TVOS_ALTOOL_VALIDATION_START platform=$platform"
    if xcrun altool --validate-app --type "$platform" -f "$state/verified.ipa" --apiKey "$OCF_APPLE_API_KEY_ID" --apiIssuer "$OCF_APPLE_API_ISSUER" "${fmt[@]}" > "$state/validation.log" 2>&1; then validation_rc=0; else validation_rc=$?; fi
    python3 "$helper/altool-diagnostic.py" result validation "$state/validation.log" "$validation_rc" || :
    [[ "$validation_rc" == 0 ]] || fail
    echo 'TVOS_ALTOOL_VALIDATION_ACCEPTED'
    # Validation may create the upload record itself. Re-reading pending history here can mistake our own attempt for a competing one. The immutable run-bound reservation and exact validated IPA still must match.
    python3 "$helper/admission.py" reserved; verify_hash
    echo "TVOS_ALTOOL_UPLOAD_START platform=$platform"
    if xcrun altool --upload-app --type "$platform" -f "$state/verified.ipa" --apiKey "$OCF_APPLE_API_KEY_ID" --apiIssuer "$OCF_APPLE_API_ISSUER" "${fmt[@]}" > "$state/upload.log" 2>&1; then upload_rc=0; else upload_rc=$?; fi
    python3 "$helper/altool-diagnostic.py" result upload "$state/upload.log" "$upload_rc" || :
    [[ "$upload_rc" == 0 ]] || fail
    echo 'TVOS_ALTOOL_UPLOAD_COMMAND_ACCEPTED'
    python3 "$helper/provider.py" "$key" reconcile
    ;;
  cleanup)
    if [[ -s "$state/installed-profile-uuid" ]]; then
      uuid=$(cat "$state/installed-profile-uuid"); [[ "$uuid" =~ ^[0-9A-Fa-f-]{36}$ ]] && rm -f "$profiles/$uuid.mobileprovision"
    fi
    failed=0
    if [[ -e "$keychain" ]]; then security delete-keychain "$keychain" >/dev/null 2>&1 || failed=1; fi
    if [[ -f "$state/prior-keychains" ]]; then
      python3 - "$state/prior-keychains" <<'PY_CLEANUP' || failed=1
from pathlib import Path
import shlex, subprocess, sys
paths=shlex.split(Path(sys.argv[1]).read_text())
if paths: subprocess.run(['security','list-keychains','-d','user','-s',*paths],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
PY_CLEANUP
    fi
    if [[ -d "$source" ]]; then git -C "$control" worktree remove --force "$source" || failed=1; fi
    rm -rf -- "$state" || failed=1
    [[ "$failed" == 0 ]] || fail
    ;;
  *) fail;;
esac
