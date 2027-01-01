#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Called only from the disposable proof's Runner build phase.
set -euo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
test "${PLATFORM_NAME:?}" = macosx
test "${CODE_SIGNING_ALLOWED:?}" = NO
test -f "${SRCROOT:?}/../.ocf-mac-projectm-disposable"
root="$SRCROOT/../native/apple/projectm"
source_root="${OCF_MAC_PROJECTM_SOURCE:?clean pinned local source required}"
build="$(mktemp -d "${DERIVED_FILE_DIR:?}/mac-projectm-proof.XXXXXXXX")"
trap 'rm -rf -- "$build"' EXIT
read -ra targets <<<"${ARCHS:?}"
architectures=""
for arch in "${targets[@]}"; do
  case "$arch" in arm64|x86_64) architectures="${architectures:+$architectures;}$arch" ;;
    *) exit 1;; esac
done
test -n "$architectures"
sdk=$(xcrun --sdk macosx --show-sdk-path)
unset SDKROOT
cmake -S "$root" -B "$build" -DOCF_MAC_PROJECTM_PROOF=ON -DPROJECTM_SOURCE="$source_root" \
  -DCMAKE_OSX_SYSROOT="$sdk" -DCMAKE_OSX_ARCHITECTURES="$architectures" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET="${MACOSX_DEPLOYMENT_TARGET:?}" -DCMAKE_BUILD_TYPE=Release
cmake --build "$build" --parallel 2 --target projectM ocf_mac_projectm_native_smoke ocf_apple_frame_contract_test
ctest --test-dir "$build" --output-on-failure
library=$(find "$build" -type f -name libprojectM-4.dylib -print)
test -f "$library"
otool -D "$library" | grep -Fx '@rpath/libprojectM-4.dylib'
read -ra actual <<<"$(xcrun lipo -archs "$library")"
test "${#actual[@]}" = "${#targets[@]}"
for arch in "${targets[@]}"; do
  printf '%s\n' "${actual[@]}" | grep -Fx "$arch"
done
dest="$DERIVED_FILE_DIR/ocf-mac-projectm"
mkdir -p "$dest/include" "$dest/notices"
cp "$library" "$dest/libprojectM-4.dylib"
cp -R "$build/projectm-source/src/api/include/projectM-4" "$dest/include/"
cp "$build/projectm/src/api/include/projectM-4/"*.h "$dest/include/projectM-4/"
cp "$build/projectm-source/LICENSE.txt" "$dest/notices/projectm-lgpl-2.1.txt"
cp "$build/projectm-source/COPYING" "$dest/notices/projectm-notice.txt"
cp "$build/projectm-source/vendor/projectm-eval/LICENSE.md" "$dest/notices/projectm-eval-mit.txt"
cp "$root/prepare_pinned_source.py" "$dest/notices/OCF-source-patch.py"
cp "$build/projectm-source/OCF_PROJECTM_PATCH_SOURCE" "$dest/notices/OCF-source-pins.txt"
embed="${TARGET_BUILD_DIR:?}/${FRAMEWORKS_FOLDER_PATH:?}"
resources="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH:?}/OCF-ProjectM-Notices"
mkdir -p "$embed" "$resources"
cp "$dest/libprojectM-4.dylib" "$embed/"
cp "$dest/notices/"* "$resources/"
shasum -a 256 "$dest/libprojectM-4.dylib" "$embed/libprojectM-4.dylib"
