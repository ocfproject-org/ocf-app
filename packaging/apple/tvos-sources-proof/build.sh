#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Exact credential-free Apple TV SDK source build and actual device/sim link.
# No store signing, application key, remote folder login or media transfer.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "$here/../../.." && pwd)"
[[ $# == 3 || ($# == 4 && $4 == --distribution-device-inputs) ]] || { echo 'Usage: build.sh SOURCE_SHA EMPTY_OUTPUT GUIDED_PAYLOAD [--distribution-device-inputs]' >&2; exit 2; }
mode=${4:-qualification}
source_sha="$1"; out="$2"; payload="$(cd "$3" && pwd)"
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
python3 "$root/tvos/product/stage_guided_development_payload.py" --payload "$payload" --verify-only
export GIT_TERMINAL_PROMPT=0 VCPKG_DISABLE_METRICS=1 VCPKG_BINARY_SOURCES=clear
sdk_sha=c9b4bb1648595a27a566f0854694332bca58dd78
vcpkg_sha=9e593bb18ea69cc5095e012465dcd675a822ed0d
# Catch source grammar in the actual supported TV SDKs before spending
# runner time compiling the pinned third-party dependency graph.
stage=swift-parse
for platform in appletvos appletvsimulator; do
  sdkroot="$(xcrun --sdk "$platform" --show-sdk-path)"
  target=arm64-apple-tvos17.0
  if [[ "$platform" == appletvsimulator ]]; then target+=-simulator; fi
  for file in "$root"/tvos/product/*.swift "$root"/tvos/product/Tests/TVRemoteTests.swift; do
    if ! xcrun --sdk "$platform" swiftc -frontend -parse -swift-version 5 -sdk "$sdkroot" -target "$target" -D DEBUG -D OCF_TV_RECORDING_DEV -D OCF_TV_GUIDED_DEV -D OCF_TV_MEGA_DEV -D OCF_TV_GUIDED_TEST -D OCF_TV_MEGA_TEST "$file" >> "$evidence/$platform-swift-parse.txt" 2>&1; then
      tail -100 "$evidence/$platform-swift-parse.txt";exit 1
    fi
  done
done
stage=local-transfer-policy
clang++ -std=c++17 -O2 "$root/native/tv_transfer_policy.cpp" "$root/native/tests/tv_transfer_policy_test.cpp" -o "$out/tv-transfer-policy-test"
"$out/tv-transfer-policy-test" > "$evidence/local-transfer-policy.txt"
stage=fetch
failure() {
  rc=$?;printf '%s %s\n' "$stage" "$rc" > "$evidence/terminal.txt"
  for file in "$evidence"/*-configure.txt "$evidence"/*-build.txt "$evidence"/icu-host-*.txt "$evidence"/libtool-host-*.txt "$evidence"/bootstrap.txt; do if [[ -f "$file" ]]; then printf '\n--- %s ---\n' "$(basename "$file")"; tail -80 "$file"; fi; done
  # CMake's summary names the failing port but not its primary compiler output.
  # This credential-free stage retains bounded original vcpkg diagnostics.
  python3 "$here/capture-dependency-failure.py" "$out" "$evidence" || true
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
stage=icu-host-prerequisites
# The pinned ICU overlay and vcpkg-make/libsodium require these Homebrew
# packages. The latter explicitly accepts either libtoolize or glibtoolize.
# Resolve only missing supported host tools; no SDK or dependency pin changes.
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
missing=()
for package in autoconf automake autoconf-archive libtool; do
  if [[ -z "$(brew list --versions "$package" 2>/dev/null || true)" ]];then missing+=("$package");fi
done
if [[ ${#missing[@]} != 0 ]];then brew install "${missing[@]}" > "$evidence/icu-host-install.txt" 2>&1;fi
# Homebrew installs GNU libtool with a g prefix on macOS; do not prepend
# libexec/gnubin or shadow Apple's libtool, which creates the target archives.
gnu_libtool="$(brew --prefix libtool)"
archive_aclocal="$(brew --prefix autoconf-archive)/share/aclocal"
export PATH="$gnu_libtool/bin:$PATH"
export LIBTOOLIZE="$gnu_libtool/bin/glibtoolize"
export ACLOCAL_PATH="$archive_aclocal:$gnu_libtool/share/aclocal${ACLOCAL_PATH:+:$ACLOCAL_PATH}"
test -x "$LIBTOOLIZE"
test -x "$gnu_libtool/bin/glibtool"
test -r "$gnu_libtool/share/aclocal/libtool.m4"
test -r "$gnu_libtool/share/aclocal/ltdl.m4"
test -r "$gnu_libtool/include/ltdl.h"
test -r "$gnu_libtool/lib/libltdl.dylib" || test -r "$gnu_libtool/lib/libltdl.a"
{ brew list --versions autoconf automake autoconf-archive libtool; command -v autoreconf; command -v automake; command -v glibtoolize; autoreconf --version | head -1; automake --version | head -1; "$LIBTOOLIZE" --version | head -1; /usr/bin/make --version | head -1; perl -MIPC::Cmd -e 'print "Perl IPC::Cmd available\n"'; } > "$evidence/icu-host-tools.txt" 2>&1
# ICU 74.2 configure.ac requires AX_CHECK_COMPILE_FLAG, not just autoreconf.
# Confirm the installed formula and the default autoreconf/aclocal lookup
# using an owned host compiler probe before starting the expensive SDK build.
archive_macro="$archive_aclocal/ax_check_compile_flag.m4"
test -r "$archive_macro"
mkdir "$out/icu-host-probe"
cat > "$out/icu-host-probe/configure.ac" <<'HOST_PROBE'
AC_INIT([ocf-icu-host-prerequisites],[1])
AC_PROG_CC
m4_ifndef([AX_CHECK_COMPILE_FLAG], [AC_MSG_ERROR(['autoconf-archive' is missing])])
AX_CHECK_COMPILE_FLAG([-Wall], [], [AC_MSG_ERROR([host compiler flag check failed])])
AC_OUTPUT
HOST_PROBE
(cd "$out/icu-host-probe"; autoreconf -fi; ./configure) > "$evidence/icu-host-probe.txt" 2>&1
stage=libtool-host-prerequisites
# Reproduce the exact pinned helper's macro discovery, including both libtool
# and ltdl diagnostics. aclocal can return success even when it prints them.
mkdir "$out/vcpkg-aclocal-host-probe"
cp "$out/vcpkg/ports/vcpkg-make/configure.ac" "$out/vcpkg-aclocal-host-probe/configure.ac"
(cd "$out/vcpkg-aclocal-host-probe"; aclocal --dry-run) > "$evidence/libtool-host-aclocal.txt" 2>&1
if grep -Eq 'System package .* is missing\.' "$evidence/libtool-host-aclocal.txt"; then
  echo "Pinned vcpkg host macro discovery failed; see libtool-host-aclocal.txt" >&2
  false
fi
# Host-only, credential-free probe. Link the formula's ltdl with the host
# compiler and use GNU libtool to compile a real static convenience library.
# Do not export host include/link flags into the Apple target SDK build.
mkdir "$out/libtool-host-probe"
cat > "$out/libtool-host-probe/configure.ac" <<'HOST_PROBE'
AC_INIT([ocf-libtool-host-prerequisites],[1])
AM_INIT_AUTOMAKE([foreign])
AC_PROG_CC
LT_INIT([disable-shared])
AC_CHECK_HEADERS([ltdl.h], [], [AC_MSG_ERROR([host ltdl.h missing])])
AC_CHECK_LIB([ltdl], [lt_dlinit], [], [AC_MSG_ERROR([host libltdl missing])])
AC_CONFIG_FILES([Makefile])
AC_OUTPUT
HOST_PROBE
cat > "$out/libtool-host-probe/Makefile.am" <<'HOST_PROBE'
noinst_LTLIBRARIES = libocfhost.la
libocfhost_la_SOURCES = library.c
check_PROGRAMS = witness
witness_SOURCES = witness.c
witness_LDADD = libocfhost.la
TESTS = witness
HOST_PROBE
printf '%s\n' 'int ocf_host_witness(void) { return 42; }' > "$out/libtool-host-probe/library.c"
cat > "$out/libtool-host-probe/witness.c" <<'HOST_PROBE'
#include <ltdl.h>
int ocf_host_witness(void);
int main(void) {
    if (ocf_host_witness() != 42 || lt_dlinit() != 0) return 1;
    return lt_dlexit() != 0;
}
HOST_PROBE
(cd "$out/libtool-host-probe";
 autoreconf -fi;
 CPPFLAGS="-I$gnu_libtool/include" LDFLAGS="-L$gnu_libtool/lib" ./configure;
 /usr/bin/make check) > "$evidence/libtool-host-probe.txt" 2>&1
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
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY -DCMAKE_MAKE_PROGRAM=/usr/bin/make \
    > "$evidence/$platform-configure.txt" 2>&1
  stage="$platform-build"
  cmake --build "$build" --target ocf_tv_source_link_probe --parallel 4 > "$evidence/$platform-build.txt" 2>&1
  stage="$platform-platform-receipt"
  probe="$(cat "$build/ocf-tv-source-probe-path.txt")"
  # The actual device build produced this flat tvOS bundle layout. Require
  # exactly the generated target inside the owned build, not a fallback/glob.
  test "$probe" = "$build/ocf_tv_source_link_probe.app/ocf_tv_source_link_probe"
  test -f "$probe" && test ! -L "$probe" && test -s "$probe"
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
  # Same-platform verified static dependencies from the actual successful
  # link command, never an entire arbitrary SDK or an iOS binary archive.
  stage="$platform-product-link-inputs"
  link_command="$build/CMakeFiles/ocf_tv_source_link_probe.dir/link.txt"
  # Retain the actual credential-free linker invocation before collection so
  # any subsequent strict system/owned-library assertion has exact evidence.
  test -f "$link_command" && test ! -L "$link_command"
  cp "$link_command" "$evidence/$platform-link-command.txt"
  python3 "$here/collect-link-inputs.py" "$link_command" "$build" "$out" "$out/$platform-archives.txt" "$out/$platform-system-flags.txt"
  archives=();while IFS= read -r file; do archives+=("$file");done < "$out/$platform-archives.txt"
  aggregate="$out/libocftvsources-$platform.a"
  xcrun libtool -static -o "$aggregate" "${archives[@]}" > "$evidence/$platform-aggregate.txt" 2>&1
  test -s "$aggregate" && test "$(xcrun lipo -archs "$aggregate")" = arm64
  flags="$(cat "$out/$platform-system-flags.txt")"
  # Build the actual existing native engine and product with the same TV SDK.
  stage="$platform-engine";engine="$out/engine-$platform"
  cmake -S "$root/native" -B "$engine" -G 'Unix Makefiles' -DCMAKE_SYSTEM_NAME=tvOS -DCMAKE_OSX_SYSROOT="$(xcrun --sdk "$platform" --show-sdk-path)" -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY -DCMAKE_BUILD_TYPE=Release -DOCF_APPLE_STATIC_ENGINE=ON -DOCF_GUIDED_VISUAL_AUDIO=ON -DOCF_LABS_VISUAL_AUDIO=OFF -DOCF_LABS_CONTINUOUS_ANALYSIS=OFF > "$evidence/$platform-engine-configure.txt" 2>&1
  cmake --build "$engine" --target ocf_engine --parallel 4 > "$evidence/$platform-engine-build.txt" 2>&1
  if [[ "$mode" == --distribution-device-inputs ]]; then
    test "$platform" = appletvos
    printf 'PASS exact device static inputs only; NOT a native product qualification or signed receipt\n' > "$evidence/distribution-device-inputs.txt"
    exit 0
  fi
  stage="$platform-product";project="$root/tvos/product/OCFTVProduct.xcodeproj"
  product_args=( -project "$project" -scheme OCFTVProduct -configuration Debug -sdk "$platform" "CODE_SIGNING_ALLOWED=NO" "CODE_SIGNING_REQUIRED=NO" "ENABLE_DEBUG_DYLIB=NO" "OCF_ENGINE_LIB=$engine/libocf_engine.a" "OCF_FLAC_LIB=$engine/third_party/libflac/libocf_flac.a" "OCF_TV_SOURCE_LDFLAGS=$aggregate $flags -framework Network" "OTHER_LDFLAGS=-force_load $engine/libocf_engine.a $engine/third_party/libflac/libocf_flac.a -lc++ -framework CoreFoundation -framework CoreAudio -framework AudioToolbox -framework AVFoundation -framework SceneKit -framework Metal -framework MetalKit -framework JavaScriptCore -framework ImageIO $aggregate $flags -framework Network" "EXCLUDED_SOURCE_FILE_NAMES=" "SWIFT_ACTIVE_COMPILATION_CONDITIONS=DEBUG OCF_TV_RECORDING_DEV OCF_TV_GUIDED_DEV OCF_TV_MEGA_DEV OCF_TV_GUIDED_TEST OCF_TV_MEGA_TEST" "GCC_PREPROCESSOR_DEFINITIONS=OCF_GUIDED_VISUAL_AUDIO=1 OCF_TV_MEGA_DEV=1" "OTHER_SWIFT_FLAGS=-Xcc -DOCF_GUIDED_VISUAL_AUDIO=1 -Xcc -DOCF_TV_MEGA_DEV=1" )
  derived="$out/product-$platform"
  if [[ "$platform" == appletvos ]]; then
    xcodebuild "${product_args[@]}" -destination 'generic/platform=tvOS' -derivedDataPath "$derived" build > "$evidence/$platform-product-build.txt" 2>&1
  else
    xcrun simctl list -j runtimes > "$out/runtimes.json"
    xcrun simctl list -j devicetypes > "$out/devicetypes.json"
    read -r runtime type < <(python3 - "$out/runtimes.json" "$out/devicetypes.json" <<'PYCODE'
import json,pathlib,sys
r=[x for x in json.loads(pathlib.Path(sys.argv[1]).read_text())["runtimes"] if x["isAvailable"] and x["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.tvOS-")]
r.sort(key=lambda x:tuple(int(y) for y in x["version"].split(".")),reverse=True)
t=[x for x in json.loads(pathlib.Path(sys.argv[2]).read_text())["devicetypes"] if "Apple TV" in x["name"]]
p=[x for x in t if "1080p" in x["name"] and "3rd generation" in x["name"]];assert r and t
print(r[0]["identifier"],(p or t)[0]["identifier"])
PYCODE
    )
    simulator=$(xcrun simctl create "OCF TV Sources ${GITHUB_RUN_ID:-local}" "$type" "$runtime")
    trap 'xcrun simctl shutdown "$simulator" >/dev/null 2>&1 || true; xcrun simctl delete "$simulator" >/dev/null 2>&1 || true' EXIT
    xcrun simctl boot "$simulator";xcrun simctl bootstatus "$simulator" -b
    # Use Xcode's normal local simulator signing for both app and test runner.
    # The prior manually invented Keychain entitlement identity was rejected
    # at launch. No development team, provisioning profile, or Store key.
    xcodebuild "${product_args[@]}" CODE_SIGNING_ALLOWED=YES CODE_SIGNING_REQUIRED=YES CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= -destination "platform=tvOS Simulator,id=$simulator" -derivedDataPath "$derived" -parallel-testing-enabled NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES build-for-testing > "$evidence/$platform-product-build.txt" 2>&1
  fi
  app="$derived/Build/Products/Debug-$platform/OCFTVProduct.app";exe="$app/OCFTVProduct"
  test -s "$exe" && test ! -e "$app/embedded.mobileprovision"
  if [[ "$platform" == appletvos ]]; then
    test ! -e "$app/_CodeSignature"
  else
    codesign --verify --strict "$app" > "$evidence/simulator-xcode-signing.txt" 2>&1
    codesign --display --verbose=4 --entitlements - --xml "$app" > "$evidence/simulator-xcode-entitlements.plist" 2>> "$evidence/simulator-xcode-signing.txt"
    grep -Fx 'Signature=adhoc' "$evidence/simulator-xcode-signing.txt"
    # The payload stager intentionally refuses signed apps. Remove only the
    # verified ad-hoc signature from this exact disposable build product,
    # preserving the captured Xcode entitlements for its final local seal.
    codesign --remove-signature "$app"
    if [[ -d "$app/_CodeSignature" && ! -L "$app/_CodeSignature" ]]; then
      rm -rf -- "$app/_CodeSignature"
    fi
    test ! -e "$app/_CodeSignature" && test ! -e "$app/embedded.mobileprovision"
  fi
  python3 "$root/tvos/product/stage_guided_development_payload.py" --payload "$payload" --app "$app" > "$evidence/$platform-guided-stage.txt"
  if [[ -e "$app/OCFTVProduct.debug.dylib" || -e "$app/__preview.dylib" ]]; then echo "Unexpected split debug/preview app binary" | tee "$evidence/$platform-product-binary-error.txt" >&2; exit 1; fi
  xcrun vtool -show-build "$exe" > "$evidence/$platform-product-load-commands.txt"
  grep -Ei "platform[[:space:]]+$expected([[:space:]]|$)" "$evidence/$platform-product-load-commands.txt"
  bash "$root/packaging/apple/verify-tvos-guided-executable.sh" "$app" "$evidence/$platform-guided-exports.txt"
  xcrun nm -gU "$exe" > "$evidence/$platform-product-symbols.txt"
  grep -F 'OBJC_CLASS_$_OCFSourceTransport' "$evidence/$platform-product-symbols.txt"
  grep -F 'ocf_render_guided_visual_mix_flac_v1' "$evidence/$platform-product-symbols.txt"
  grep -F 'ocf_tv_transfer_review' "$evidence/$platform-product-symbols.txt"
  if [[ "$platform" == appletvsimulator ]]; then
    stage=simulator-storage-proof
    # The resource staging step changes the signed bundle, so reseal using
    # exactly the entitlements generated by Xcode. Do not invent a team or
    # claim Keychain access; the real fixture below must prove it.
    local_sign=(--force --sign - --timestamp=none)
    if [[ -s "$evidence/simulator-xcode-entitlements.plist" ]]; then
      local_sign+=(--entitlements "$evidence/simulator-xcode-entitlements.plist")
    fi
    codesign "${local_sign[@]}" "$app" > "$evidence/simulator-test-signing.txt" 2>&1
    codesign --verify --strict "$app" >> "$evidence/simulator-test-signing.txt" 2>&1
    codesign --display --verbose=4 --entitlements - --xml "$app" > "$evidence/simulator-test-entitlements.plist" 2>> "$evidence/simulator-test-signing.txt"
    grep -Fx 'Signature=adhoc' "$evidence/simulator-test-signing.txt"
    python3 - "$evidence/simulator-test-entitlements.plist" "$evidence/simulator-xcode-entitlements.plist" <<'PYCODE'
import pathlib,plistlib,sys
raw=[pathlib.Path(p).read_bytes() for p in sys.argv[1:]]
actual,expected=[plistlib.loads(x) if x else {} for x in raw]
assert actual==expected, 'Simulator Xcode signing entitlements changed during resource seal'
assert 'beta-reports-active' not in actual, 'Unexpected distribution identity in simulator'
PYCODE
    test ! -e "$app/embedded.mobileprovision"
    # Launch the exact resealed app before XCTest to distinguish launch
    # denial from a Keychain or navigation test failure. Retain only logs
    # about this disposable app; never collect real-user device logs.
    stage=simulator-local-launch
    capture_simulator_failure() {
      xcrun simctl spawn "$simulator" log show --last 5m --style compact --predicate 'process == "OCFTVProduct" OR eventMessage CONTAINS "org.ocfproject.ocf.tvos.development"' 2>&1 | tail -400 > "$evidence/simulator-launch-diagnostic.txt" || true
    }
    if ! xcrun simctl install "$simulator" "$app" > "$evidence/simulator-install.txt" 2>&1; then capture_simulator_failure; false; fi
    if ! xcrun simctl launch "$simulator" org.ocfproject.ocf.tvos.development > "$evidence/simulator-launch.txt" 2>&1; then capture_simulator_failure; false; fi
    if ! xcrun simctl terminate "$simulator" org.ocfproject.ocf.tvos.development; then capture_simulator_failure; false; fi
    stage=simulator-storage-proof
    # Fresh TV Simulator; exact app/test target, synthetic fixture only.
    run="$(python3 - "$derived/Build/Products" "$app" <<'PYCODE'
import pathlib,plistlib,sys
root,app=map(pathlib.Path,sys.argv[1:]);runs=list(root.glob('*.xctestrun'));assert len(runs)==1
v=plistlib.loads(runs[0].read_bytes());paths=[]
def walk(obj):
    if isinstance(obj,dict):
        for k,x in obj.items():
            if k in ('UITargetAppPath','TestHostPath') and isinstance(x,str):paths.append(x)
            else:walk(x)
    elif isinstance(obj,list):
        for x in obj:walk(x)
walk(v);assert any(pathlib.Path(x.replace('__TESTROOT__',str(root))).resolve()==app.resolve() for x in paths),paths
print(runs[0])
PYCODE
)"
    result="$out/simulator-storage-results.xcresult"
    if ! xcodebuild test-without-building -xctestrun "$run" -destination "platform=tvOS Simulator,id=$simulator" -resultBundlePath "$result" -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 -only-testing:OCFTVRemoteTests/TVRemoteTests/testSyntheticSourceBookmarkAndRecipeSurviveCacheEviction -only-testing:OCFTVRemoteTests/TVRemoteTests/testSyntheticCachedSourcesRemoteNavigationAndSave > "$evidence/simulator-storage-proof.txt" 2>&1; then capture_simulator_failure; false; fi
    # Xcode 26 test-without-building reports TEST EXECUTE SUCCEEDED.
    # Require its whole success line, then the independent xcresult totals.
    grep -Ex '\*\* TEST (EXECUTE )?SUCCEEDED \*\*' "$evidence/simulator-storage-proof.txt"
    xcrun xcresulttool get test-results summary --path "$result" > "$evidence/simulator-storage-summary.json"
    python3 - "$evidence/simulator-storage-summary.json" <<'PYCODE'
import json,sys
r=json.load(open(sys.argv[1]));assert r['passedTests']==2 and r['failedTests']==0 and r['skippedTests']==0
PYCODE
  fi
  shasum -a 256 "$probe" > "$evidence/$platform-probe.sha256"
  printf 'PASS actual %s arm64 target compiled and linked shared SDK transport; no network folder/media execution\n' "$platform" | tee "$evidence/$platform-terminal.txt"
done
printf 'PASS both exact tvOS SDK device and simulator link/product proofs, TV private store typecheck, synthetic eviction and ordinary cached Sources remote fixtures\n' | tee "$evidence/terminal.txt"
