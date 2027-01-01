#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Exact credential-free Apple TV SDK source build and actual device/sim link.
# No store signing, application key, remote folder login or media transfer.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
[[ $# == 2 ]] || { echo 'Usage: build.sh SOURCE_SHA EMPTY_OUTPUT' >&2; exit 2; }
source_sha="$1"; out="$2"
[[ "$source_sha" =~ ^[a-f0-9]{40}$ ]] && test "$(git -C "$root" rev-parse HEAD)" = "$source_sha"
test -z "$(git -C "$root" status --porcelain)"
test "$(uname -s)" = Darwin && test "$(uname -m)" = arm64
test "$(xcodebuild -version | head -1)" = 'Xcode 26.5'
test "$(xcodebuild -version | tail -1)" = 'Build version 17F42'
if [[ -e "$out" ]]; then test -d "$out" && test -z "$(ls -A "$out")"; else mkdir -p "$out"; fi
out="$(cd "$out" && pwd)"
case "$out/" in "$root/"*) echo 'Output must be outside checkout' >&2; exit 1;;esac
evidence="$out/evidence";mkdir "$evidence"
# Shared implementation must be present; no substitutes or stale SDK binaries.
for path in native/audio_sources/apple/include/SourceTransport.h native/audio_sources/apple/SourceTransport.mm native/audio_sources/apple/AppleSourceBookmarkStore.swift native/audio_sources/mega_folder_session.cpp; do test -f "$root/$path"; done
grep -q 'prepareDownload' "$root/native/audio_sources/apple/include/SourceTransport.h"
printf '%s\n' "$source_sha" > "$evidence/source.txt"
export GIT_TERMINAL_PROMPT=0 VCPKG_DISABLE_METRICS=1 VCPKG_BINARY_SOURCES=clear
sdk_sha=c9b4bb1648595a27a566f0854694332bca58dd78
vcpkg_sha=9e593bb18ea69cc5095e012465dcd675a822ed0d
stage=fetch
failure() {
  rc=$?;printf '%s %s\n' "$stage" "$rc" > "$evidence/terminal.txt"
  for file in "$evidence"/*-configure.txt "$evidence"/*-build.txt "$evidence"/bootstrap.txt; do if [[ -f "$file" ]]; then printf '\n--- %s ---\n' "$(basename "$file")"; tail -80 "$file"; fi; done
  exit "$rc"
}
trap failure ERR
checkout() {
  local path="$1" url="$2" sha="$3"
  git init -q "$path"; git -C "$path" remote add origin "$url"
  git -C "$path" fetch --no-tags --filter=blob:none origin "$sha"
  git -C "$path" checkout -q --detach "$sha"
  test "$(git -C "$path" rev-parse HEAD)" = "$sha"
}
checkout "$out/sdk" https://github.com/meganz/sdk.git "$sdk_sha"
checkout "$out/vcpkg" https://github.com/microsoft/vcpkg.git "$vcpkg_sha"
printf 'MEGA %s\nvcpkg %s\n' "$sdk_sha" "$vcpkg_sha" > "$evidence/dependencies.txt"
python3 "$here/patch-mega-tvos.py" "$out/sdk" > "$evidence/sdk-platform-patch.txt"
# Bootstrap the exact pinned package manager, never an iOS binary cache.
stage=bootstrap
"$out/vcpkg/bootstrap-vcpkg.sh" -disableMetrics > "$evidence/bootstrap.txt" 2>&1
for platform in appletvos appletvsimulator; do
  if [[ "$platform" == appletvos ]]; then triplet=arm64-tvos-ocf; expected=TVOS; suffix=; else triplet=arm64-tvos-simulator-ocf; expected=TVOSSIMULATOR; suffix=-simulator; fi
  build="$out/build-$platform";stage="$platform-configure"
  cmake -S "$here" -B "$build" -G 'Unix Makefiles' \
    -DOCF_ROOT="$root" -DSDK_ROOT="$out/sdk" -DVCPKG_ROOT="$out/vcpkg" \
    -DCMAKE_TOOLCHAIN_FILE="$out/vcpkg/scripts/buildsystems/vcpkg.cmake" \
    -DVCPKG_CHAINLOAD_TOOLCHAIN_FILE="$here/triplets/tvos-toolchain.cmake" \
    -DVCPKG_TARGET_TRIPLET="$triplet" -DVCPKG_HOST_TRIPLET=arm64-osx \
    -DVCPKG_INSTALLED_DIR="$out/installed-$platform" -DVCPKG_OSX_SYSROOT="$platform" \
    -DCMAKE_SYSTEM_NAME=tvOS -DCMAKE_OSX_SYSROOT="$platform" \
    -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
    > "$evidence/$platform-configure.txt" 2>&1
  stage="$platform-build"
  cmake --build "$build" --target ocf_tv_source_link_probe --parallel 4 > "$evidence/$platform-build.txt" 2>&1
  stage="$platform-platform-receipt"
  probe="$build/ocf_tv_source_link_probe";test -s "$probe"
  test "$(xcrun lipo -archs "$probe")" = arm64
  xcrun vtool -show-build "$probe" > "$evidence/$platform-load-commands.txt"
  grep -Ei "platform[[:space:]]+$expected([[:space:]]|$)" "$evidence/$platform-load-commands.txt"
  ! grep -Ei 'building for.+but linking|built for (IOS|IOS Simulator|macOS)' "$evidence/$platform-build.txt"
  xcrun nm -gU "$probe" > "$evidence/$platform-symbols.txt"
  grep -F 'OBJC_CLASS_$_OCFSourceTransport' "$evidence/$platform-symbols.txt"
  xcrun otool -L "$probe" > "$evidence/$platform-libraries.txt"
  python3 - "$evidence/$platform-libraries.txt" <<'PY'
from pathlib import Path
import sys
for line in Path(sys.argv[1]).read_text().splitlines()[1:]:
    lib=line.strip().split(' (compatibility version')[0]
    assert lib.startswith(('/usr/lib/','/System/Library/Frameworks/')), 'Unexpected dynamic SDK dependency'
PY
  # Typecheck actual shared private Keychain/backup code for the same TV SDK.
  stage="$platform-swift-store"
  xcrun --sdk "$platform" swiftc -typecheck -swift-version 5 \
    -target "arm64-apple-tvos17.0$suffix" -sdk "$(xcrun --sdk "$platform" --show-sdk-path)" \
    "$root/native/audio_sources/apple/AppleSourceBookmarkStore.swift" > "$evidence/$platform-swift-store.txt" 2>&1
  shasum -a 256 "$probe" > "$evidence/$platform-probe.sha256"
  printf 'PASS actual %s arm64 target compiled and linked shared SDK transport; no network folder/media execution\n' "$platform" | tee "$evidence/$platform-terminal.txt"
done
printf 'PASS both exact tvOS SDK device and simulator link proofs, TV private store typecheck\n' | tee "$evidence/terminal.txt"
