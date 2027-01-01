#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# No network, signing, store credentials, or physical-device build.
set -euo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
test "${OCF_IOS_PROJECTM_PROOF:-}" = 1
test "${PLATFORM_NAME:?}" = iphonesimulator
source_root="${OCF_IOS_PROJECTM_SOURCE:?exact clean upstream checkout required}"
root="${SRCROOT:?}/../packaging/ios-projectm-proof"
test "$(git -C "$source_root" rev-parse HEAD)" = 4967dc003e5206d7df3ff447287f7609c47d2343
test "$(git -C "$source_root/vendor/projectm-eval" rev-parse HEAD)" = e8c311e86f4d8c082e96e02b6a33525034eee6d4
test -z "$(git -C "$source_root" status --porcelain)"
test -z "$(git -C "$source_root/vendor/projectm-eval" status --porcelain)"
command -v ninja >/dev/null
sdk=$(xcrun --sdk iphonesimulator --show-sdk-path)
architectures=""
read -ra targets <<<"${ARCHS:?}"
for arch in "${targets[@]}"; do
  case "$arch" in
    arm64|x86_64) architectures="${architectures:+$architectures;}$arch" ;;
    *) echo "Unexpected simulator arch: $arch" >&2; exit 1 ;;
  esac
done
test -n "$architectures"
stage=$(mktemp -d "${DERIVED_FILE_DIR:?}/ocf-projectm-stage.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
cp -R "$source_root" "$stage/source"
python3 "$root/prepare-pinned-source.py" "$stage/source"
git -C "$stage/source/vendor/projectm-eval" ls-files --error-unmatch projectm-eval/Scanner.c projectm-eval/Scanner.h projectm-eval/Compiler.c projectm-eval/Compiler.h
unset SDKROOT
cmake -S "$root" -B "$stage/build" -G Ninja \
  -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT="$sdk" \
  -DCMAKE_OSX_ARCHITECTURES="$architectures" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET="${IPHONEOS_DEPLOYMENT_TARGET:?}" \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_DISABLE_FIND_PACKAGE_FLEX=TRUE \
  -DCMAKE_DISABLE_FIND_PACKAGE_BISON=TRUE -DPROJECTM_SOURCE="$stage/source"
cmake --build "$stage/build" --target projectM --parallel 3
git -C "$stage/source/vendor/projectm-eval" diff --exit-code
framework=$(find "$stage/build" -type d -name projectM.framework -print)
test -d "$framework"
test -f "$framework/projectM"
otool -D "$framework/projectM"
otool -L "$framework/projectM"
otool -D "$framework/projectM" | grep -Fx '@rpath/projectM.framework/projectM'
# Query the actual Mach-O slices using the same syntax as the signed
# Apple package checks; -verify_arch treats following operands as arch names.
read -ra actual_targets <<<"$(xcrun lipo -archs "$framework/projectM")"
test "${#actual_targets[@]}" = "${#targets[@]}"
for arch in "${targets[@]}"; do
  matches=0
  for actual in "${actual_targets[@]}"; do
    if test "$actual" = "$arch"; then matches=$((matches+1)); fi
  done
  test "$matches" = 1
done
mkdir -p "$stage/output/frameworks" "$stage/output/include"
cp -R "$framework" "$stage/output/frameworks/projectM.framework"
cp -R "$stage/source/src/api/include/projectM-4" "$stage/output/include/"
cp "$stage/build/projectm/src/api/include/projectM-4/"*.h "$stage/output/include/projectM-4/"
test -f "$stage/output/include/projectM-4/projectM.h"
test -f "$stage/output/include/projectM-4/projectM_export.h"
printf '%s\n%s\n' '4967dc003e5206d7df3ff447287f7609c47d2343' 'e8c311e86f4d8c082e96e02b6a33525034eee6d4' > "$stage/output/.ocf-projectm-proof"
dest="${DERIVED_FILE_DIR}/ocf-projectm-proof"
if test -e "$dest"; then
  test -d "$dest" && test ! -L "$dest" && test -f "$dest/.ocf-projectm-proof"
  rm -rf -- "$dest"
fi
mv "$stage/output" "$dest"
# Embed only in disposable Simulator .app; never use this for device archive.
embed="${TARGET_BUILD_DIR:?}/${FRAMEWORKS_FOLDER_PATH:?}/projectM.framework"
mkdir -p "$(dirname "$embed")"
if test -e "$embed"; then
  test -d "$embed" && test ! -L "$embed"
  rm -rf -- "$embed"
fi
cp -R "$dest/frameworks/projectM.framework" "$embed"
shasum -a 256 "$dest/frameworks/projectM.framework/projectM" "$embed/projectM"
