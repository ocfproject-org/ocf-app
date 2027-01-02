#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Exact-source, release-only, credential-free unsigned device archive evidence.
# Never use this proof archive as a deliverable. No packaging/export/upload.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
[[ $# -eq 4 || $# -eq 6 ]] || { echo "Usage: $0 SOURCE_SHA VERSION BUILD EMPTY_OUTPUT [SAME_RUN_QUALIFIED_SDK GUIDED_PAYLOAD]" >&2; exit 2; }
source_sha="$1"; version="$2"; build_number="$3"; out="$4"
[[ "$source_sha" =~ ^[0-9a-f]{40}$ ]] || { echo 'Invalid proof source, version, build, or SDK value' >&2; exit 2; }
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Invalid proof source, version, build, or SDK value' >&2; exit 2; }
[[ "$build_number" =~ ^[1-9][0-9]{0,17}$ ]] || { echo 'Invalid proof source, version, build, or SDK value' >&2; exit 2; }
test "$(git -C "$root" rev-parse HEAD)" = "$source_sha"
test -z "$(git -C "$root" status --porcelain)"
test "$(uname -s)" = Darwin
test "$(uname -m)" = arm64
test "$(xcodebuild -version | head -1)" = 'Xcode 26.5'
test "$(xcodebuild -version | tail -1)" = 'Build version 17F42'
if [[ -e "$out" ]]; then
  test -d "$out" && test -z "$(ls -A "$out")"
else
  mkdir -p "$out"
fi
out="$(cd "$out" && pwd)"
case "$out/" in "$root/"*) echo 'Output must be outside the source checkout' >&2; exit 1 ;; esac
evidence="$out/evidence"; mkdir "$evidence"
report_failure() {
  for log in "$evidence"/configure.txt "$evidence"/native.txt "$evidence"/settings.txt "$evidence"/archive.txt "$evidence"/codesign.txt; do
    if [[ -f "$log" ]]; then printf '\n--- %s ---\n' "$(basename "$log")"; tail -60 "$log"; fi
  done
}
trap report_failure ERR
printf '%s\n' "$source_sha" > "$evidence/source.txt"
xcodebuild -version > "$evidence/xcode.txt"
python3 "$root/tvos/product/generate_resources.py" --check
python3 "$root/tvos/product/project_catalog.py" --check
python3 -m unittest discover -s "$root/packaging/apple/tests" -p test_tvos_distribution.py -v
sdk="$(xcrun --sdk appletvos --show-sdk-path)"
sdk_version="$(xcrun --sdk appletvos --show-sdk-version)"
[[ "$sdk_version" =~ ^26\.[0-9]+$ ]] || { echo 'Invalid proof source, version, build, or SDK value' >&2; exit 2; }
printf '%s\n' "$sdk_version" > "$evidence/sdk-version.txt"
if [[ $# == 6 ]]; then
  # Reuse only the exact successful same-run native Sources SDK proof. The
  # credential-free PR job has just built both targets and run actual tests;
  # there is no duplicate device SDK build or separate signing flow.
  sdk_inputs="$(cd "$5" && pwd)"; guided_payload="$(cd "$6" && pwd)"
  test "$(cat "$sdk_inputs/evidence/source.txt")" = "$source_sha"
  grep -F 'PASS both exact tvOS SDK device and simulator link/product proofs' "$sdk_inputs/evidence/terminal.txt"
  grep -F 'PASS actual appletvos arm64 target compiled and linked shared SDK transport' "$sdk_inputs/evidence/appletvos-terminal.txt"
  python3 "$root/tvos/product/stage_guided_development_payload.py" --payload "$guided_payload" --verify-only
else
  inputs="$out/ordinary-inputs"
  bash "$root/packaging/apple/tvos-ordinary-distribution-inputs.sh" device "$source_sha" "$inputs"
  sdk_inputs="$inputs/sdk"; guided_payload="$inputs/GuidedNative"
fi
native="$sdk_inputs/engine-appletvos"
source_lib="$sdk_inputs/libocftvsources-appletvos.a"
source_flags="$(cat "$sdk_inputs/appletvos-system-flags.txt")"
test -s "$native/libocf_engine.a" && test -s "$native/third_party/libflac/libocf_flac.a" && test -s "$source_lib"
test "$(xcrun lipo -archs "$source_lib")" = arm64
project="$root/tvos/distribution/OCFTVDistribution.xcodeproj"
archive="$out/OCFTVDistribution.xcarchive"
common=(
  -project "$project" -configuration Release -sdk appletvos
  "OCF_TVOS_NO_STORE_PROOF=YES"
  "OCF_TVOS_SOURCE_SHA=$source_sha"
  "OCF_TVOS_VERSION=$version"
  "OCF_TVOS_BUILD=$build_number"
  "OCF_ENGINE_LIB=$native/libocf_engine.a"
  "OCF_FLAC_LIB=$native/third_party/libflac/libocf_flac.a"
  "OCF_TV_SOURCE_LIB=$source_lib"
  "OCF_TV_SOURCE_SYSTEM_FLAGS=$source_flags"
  "OCF_TV_GUIDED_PAYLOAD=$guided_payload"
)
xcodebuild -project "$project" -list -json > "$evidence/project-inventory.json" 2>&1
# A scheme with no build-for-running entry has no RunAction destination.
# Read the actual Release target settings without asking Xcode to resolve a
# RunAction; the subsequent device archive still uses the dedicated scheme.
xcodebuild "${common[@]}" -target OCFTVDistribution -showBuildSettings > "$evidence/settings.txt" 2>&1
grep -Eq 'PRODUCT_BUNDLE_IDENTIFIER = org\.ocfproject\.ocf$' "$evidence/settings.txt"
grep -Eq 'CODE_SIGNING_ALLOWED = NO$' "$evidence/settings.txt"
grep -Eq 'CODE_SIGNING_REQUIRED = NO$' "$evidence/settings.txt"
grep -Eq 'STRIP_INSTALLED_PRODUCT = NO$' "$evidence/settings.txt"
grep -Eq 'DEAD_CODE_STRIPPING = YES$' "$evidence/settings.txt"
grep -F "MARKETING_VERSION = $version" "$evidence/settings.txt"
grep -F "CURRENT_PROJECT_VERSION = $build_number" "$evidence/settings.txt"
xcodebuild "${common[@]}" -scheme OCFTVDistribution -destination 'generic/platform=tvOS' \
  -derivedDataPath "$out/derived" -archivePath "$archive" archive > "$evidence/archive.txt" 2>&1
app="$archive/Products/Applications/OCFTVDistribution.app"
exe="$app/OCFTVDistribution"
test -s "$exe"
test -s "$app/Assets.car"
test -d "$archive"
test ! -e "$app/_CodeSignature"
test ! -e "$app/embedded.mobileprovision"
# A linker ad-hoc signature is allowed only if there is no signing identity
# or team. This does not turn the archive into a signed deliverable.
if codesign -dv --verbose=4 "$app" > "$evidence/codesign.txt" 2>&1; then
  ! grep -E '^Authority=' "$evidence/codesign.txt"
  grep -Fx 'TeamIdentifier=not set' "$evidence/codesign.txt"
  grep -Fx 'Signature=adhoc' "$evidence/codesign.txt"
else
  grep -F 'code object is not signed at all' "$evidence/codesign.txt"
fi
xcrun vtool -show-build "$exe" > "$evidence/platform.txt"
grep -Ei 'platform[[:space:]]+TVOS([[:space:]]|$)' "$evidence/platform.txt"
test "$(xcrun lipo -archs "$exe")" = arm64
nm -u "$exe" > "$evidence/imports.txt"
nm -gU "$exe" > "$evidence/exports.txt"
nm -a "$exe" | grep -E "MegaApi|OCFSourceTransport" > "$evidence/sources-symbols.txt"
if [[ -x /usr/bin/assetutil ]]; then
  /usr/bin/assetutil --info "$app/Assets.car" > "$evidence/assets.json"
else
  xcrun assetutil --info "$app/Assets.car" > "$evidence/assets.json"
fi
python3 "$root/packaging/apple/tvos-distribution-verify.py" \
  "$root" "$archive" "$source_sha" "$version" "$build_number" "$evidence"
echo OCF_TVOS_UNSIGNED_DEVICE_ARCHIVE_PROOF_PASS
