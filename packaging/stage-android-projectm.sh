#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Stages only the linked feature libraries and third-party notices; no presets.
set -euo pipefail
[[ ( $# == 3 || $# == 4 ) && ( $2 == armv7 || $2 == arm64 || $2 == x64 || $2 == arm64-x64 || $2 == armv7-arm64-x64 ) ]] || {
  echo "Usage: $0 NEW_OUTPUT_DIR armv7|arm64|x64|arm64-x64|armv7-arm64-x64 PINNED_PROJECTM_CHECKOUT|--fetch [--measured-labs|--measured-regular]" >&2
  exit 2
}
analysis=OFF
if [[ $# == 4 ]]; then
  case "$4" in
    --measured-labs) [[ $2 == arm64 ]] ;;
    --measured-regular) ;;
    *) exit 2 ;;
  esac
  analysis=ON
fi
: "${ANDROID_HOME:?Set ANDROID_HOME to the prepared Android SDK}"
: "${SOURCE_DATE_EPOCH:?Set SOURCE_DATE_EPOCH to the source commit timestamp}"
[[ $SOURCE_DATE_EPOCH =~ ^[0-9]+$ ]]
jobs=${OCF_PROJECTM_JOBS:-3}
[[ $jobs =~ ^[1-8]$ ]]
ndk=$(realpath -e "$ANDROID_HOME/ndk/27.1.12297006")
cmake=$(realpath -e "$ANDROID_HOME/cmake/3.22.1/bin/cmake")
ninja=$(realpath -e "$ANDROID_HOME/cmake/3.22.1/bin/ninja")
grep -Eq '^Pkg\.Revision *= *27\.1\.12297006$' "$ndk/source.properties"
[[ $("$cmake" --version) == 'cmake version 3.22.1'* ]]
llvm="$ndk/toolchains/llvm/prebuilt/linux-x86_64"
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
out_parent=$(realpath -e -- "$(dirname -- "$1")")
out="$out_parent/$(basename -- "$1")"
[[ ! -e $out && ! -L $out ]]
work=$(mktemp -d "$out_parent/.projectm-stage.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
[[ $work != *[[:space:]]* && $repo != *[[:space:]]* ]]
pm_pin=4967dc003e5206d7df3ff447287f7609c47d2343
eval_pin=e8c311e86f4d8c082e96e02b6a33525034eee6d4
pm_url=https://github.com/projectM-visualizer/projectm
eval_url=https://github.com/projectM-visualizer/projectm-eval

if [[ $3 == --fetch ]]; then
  pm="$work/projectm"
  git init -q "$pm"
  git -C "$pm" -c protocol.version=2 fetch -q --depth=1 "$pm_url" "$pm_pin"
  git -C "$pm" checkout -q --detach FETCH_HEAD
  eval_source="$pm/vendor/projectm-eval"
  git init -q "$eval_source"
  git -C "$eval_source" -c protocol.version=2 fetch -q --depth=1 "$eval_url" "$eval_pin"
  git -C "$eval_source" checkout -q --detach FETCH_HEAD
else
  pm=$(realpath -e -- "$3")
fi
assert_pin() {
  local source=$1 sha=$2
  [[ $(git -C "$source" rev-parse HEAD) == "$sha" ]]
  [[ -z $(git -C "$source" status --porcelain=v1 --untracked-files=all --ignore-submodules=none) ]]
}
assert_pin "$pm" "$pm_pin"
assert_pin "$pm/vendor/projectm-eval" "$eval_pin"
# Compile from archived pinned trees, not untracked or ignored files that
# might exist in a locally supplied checkout.
pm_source="$work/source"
mkdir "$pm_source"
git -C "$pm" archive HEAD | tar -xf - -C "$pm_source"
mkdir -p "$pm_source/vendor/projectm-eval"
git -C "$pm/vendor/projectm-eval" archive HEAD | tar -xf - -C "$pm_source/vendor/projectm-eval"

stage="$work/output"
notices="$stage/assets/ocf-eyes-open-notices"
mkdir -p "$stage/libs" "$notices"
cp -- "$pm_source/LICENSE.txt" "$notices/projectm-lgpl-2.1.txt"
cp -- "$pm_source/COPYING" "$notices/projectm-notice.txt"
cp -- "$pm_source/vendor/projectm-eval/LICENSE.md" "$notices/projectm-eval-mit.txt"
cp -- "$pm_source/vendor/hlslparser/LICENSE" "$notices/hlslparser-license.txt"
cp -- "$ndk/NOTICE" "$notices/ndk-notices.txt"
cp -- "$ndk/NOTICE.toolchain" "$notices/ndk-toolchain-notices.txt"
cat > "$notices/README.txt" <<NOTICE
Eyes Open bundles the projectM renderer as a separate shared library.
projectM 4.1.8: $pm_url/tree/$pm_pin
projectM-eval: $eval_url/tree/$eval_pin
The corresponding pinned renderer source includes its vendored dependencies
and notices. OCF staging/rebuild recipe: packaging/stage-android-projectm.sh.
For exact OCF source and release evidence, use the matching public release tag.
Original MilkDrop presets and textures are not bundled with this package.
NOTICE

case "$2" in
  armv7) abis=(armeabi-v7a) ;;
  arm64) abis=(arm64-v8a) ;;
  x64) abis=(x86_64) ;;
  arm64-x64) abis=(arm64-v8a x86_64) ;;
  armv7-arm64-x64) abis=(armeabi-v7a arm64-v8a x86_64) ;;
esac
export SOURCE_DATE_EPOCH
for abi in "${abis[@]}"; do
  triple=aarch64-linux-android
  machine=AArch64
  if [[ $abi == x86_64 ]]; then
    triple=x86_64-linux-android
    machine='Advanced Micro Devices X86-64'
  elif [[ $abi == armeabi-v7a ]]; then
    triple=arm-linux-androideabi
    machine=ARM
  fi
  build="$work/build-$abi"
  # Relative source paths are not needed in the distributed Release lib.
  map_flags="-ffile-prefix-map=$work=/ocf-build -ffile-prefix-map=$repo=/ocf-app"
  "$cmake" -G Ninja -S "$repo/native" -B "$build" -DCMAKE_MAKE_PROGRAM="$ninja" \
    -DCMAKE_TOOLCHAIN_FILE="$ndk/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$abi" -DANDROID_PLATFORM=android-24 -DANDROID_STL=c++_shared \
    -DANDROID_SUPPORT_FLEXIBLE_PAGE_SIZES=ON -DCMAKE_BUILD_TYPE=Release \
    "-DCMAKE_C_FLAGS=$map_flags" "-DCMAKE_CXX_FLAGS=$map_flags" \
    -DOCF_LABS_VISUAL_AUDIO=ON -DOCF_LABS_CONTINUOUS_ANALYSIS="$analysis" -DOCF_LABS_PROJECTM_SOURCE="$pm_source" \
    -DENABLE_SYSTEM_PROJECTM_EVAL=OFF -DENABLE_DEBUG_POSTFIX=OFF \
    '-DCMAKE_SHARED_LINKER_FLAGS=-Wl,-z,max-page-size=16384 -Wl,-z,common-page-size=16384'
  "$cmake" --build "$build" --parallel "$jobs" --target ocf_engine ocf_labs_projectm
  target="$stage/libs/$abi"
  mkdir "$target"
  cp -- "$build/libocf_engine.so" "$build/libocf_labs_projectm.so" \
    "$build/labs-projectm/src/libprojectM/libprojectM-4.so" \
    "$llvm/sysroot/usr/lib/$triple/libc++_shared.so" "$target/"
  for library in "$target/"*.so; do
    name=${library##*/}
    "$llvm/bin/llvm-readelf" -hW "$library" | grep -Eq "Machine:[[:space:]]+$machine$"
    # Android's 16 KiB userspace is arm64 (with x86_64 test emulation).
    # The pinned NDK's ARMv7 libc++ runtime is a 4 KiB prebuilt. Keep the
    # 16 KiB gate for every built library and every 64-bit ABI.
    allow_armv7_runtime_4k=0
    if [[ $abi == armeabi-v7a && $name == libc++_shared.so ]]; then
      cmp -s "$library" "$llvm/sysroot/usr/lib/$triple/libc++_shared.so"
      allow_armv7_runtime_4k=1
    fi
    "$llvm/bin/llvm-readelf" -lW "$library" |
      awk -v armv7_runtime="$allow_armv7_runtime_4k" '$1=="LOAD" {n++; if ($NF !~ /^0x(4000|8000|10000|20000|40000|80000|100000|200000)$/ && !(armv7_runtime && $NF ~ /^0x(1000|2000)$/)) bad=1} END {exit (!n || bad)}'
    "$llvm/bin/llvm-readelf" -dW "$library" | grep -F "Library soname: [$name]" >/dev/null
  done
  "$llvm/bin/llvm-readelf" -dW "$target/libocf_labs_projectm.so" |
    grep -F 'Shared library: [libprojectM-4.so]' >/dev/null
  "$llvm/bin/llvm-readelf" --dyn-syms -W "$target/libocf_engine.so" |
    grep -E ' ocf_labs_visual_(enable|read)$' > "$work/engine-exports"
  grep -q 'ocf_labs_visual_enable' "$work/engine-exports"
  grep -q 'ocf_labs_visual_read' "$work/engine-exports"
  if [[ $analysis == ON ]]; then
    bash "$repo/packaging/check-android-measured-engine.sh" "$target/libocf_engine.so"
  fi
done
(cd "$stage" && find libs assets -type f -print0 | LC_ALL=C sort -z |
  xargs -0 sha256sum) > "$stage/SHA256SUMS.txt"
mv -T -- "$stage" "$out"
