#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Build one verified SDK artifact set from exact source pins, without signing.
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
stage=$(realpath -m -- "${1:?Set destination stage}")
shift
[[ $# -ge 1 && $# -le 3 ]]
declare -A seen=()
for abi; do
  case "$abi" in arm64-v8a|x86_64|armeabi-v7a) ;; *) exit 2;; esac
  [[ ! ${seen[$abi]+yes} ]]; seen[$abi]=yes
done
abis=("$@")
: "${ANDROID_HOME:?Set Android SDK}"
ndk="$ANDROID_HOME/ndk/27.1.12297006"
test -f "$ndk/source.properties"
test ! -e "$stage"
w=$(mktemp -d /tmp/ocf-mega-sdk.XXXXXXXX)
trap 'rm -rf -- "$w"' EXIT
export VCPKG_DISABLE_METRICS=1 VCPKG_BINARY_SOURCES=clear TZ=UTC LC_ALL=C
export ANDROID_NDK_HOME="$ndk" NDK_ROOT="$ndk"
for spec in 'sdk https://github.com/meganz/sdk.git c9b4bb1648595a27a566f0854694332bca58dd78' 'vcpkg https://github.com/microsoft/vcpkg.git 9e593bb18ea69cc5095e012465dcd675a822ed0d'; do
  read -r name url revision <<< "$spec"
  git init -q "$w/$name"
  git -C "$w/$name" fetch --depth=1 "$url" "$revision"
  git -C "$w/$name" checkout --detach FETCH_HEAD
  test "$(git -C "$w/$name" rev-parse HEAD)" = "$revision"
done
export VCPKG_ROOT="$w/vcpkg"
"$VCPKG_ROOT/bootstrap-vcpkg.sh" -disableMetrics
export SOURCE_DATE_EPOCH=$(git -C "$w/sdk" show -s --format=%ct HEAD)
prefix="-ffile-prefix-map=$w=/ocf-sdk -fmacro-prefix-map=$w=/ocf-sdk"
for abi in "${abis[@]}"; do
  build="$w/build-$abi"
  cmake --preset mega-android -S "$w/sdk" -B "$build" -DVCPKG_ROOT="$VCPKG_ROOT" -DCMAKE_BUILD_TYPE=Release -DCMAKE_MAKE_PROGRAM=/usr/bin/make -DANDROID_PLATFORM=28 -DANDROID_ABI="$abi" -DENABLE_SYNC=ON -DENABLE_CHAT=ON -DUSE_LIBUV=ON -DENABLE_MEDIA_FILE_METADATA=OFF -DMEGA_USE_WSUPLOAD=OFF "-DCMAKE_C_FLAGS=$prefix" "-DCMAKE_CXX_FLAGS=$prefix"
  # Keep the reproducible C locale; the pinned SDK generates UTF-8 Java sources.
  JDK_JAVAC_OPTIONS='-encoding UTF-8' cmake --build "$build" --parallel 6 --target SDKJavaBindings
  for wrapper in "$script_dir"/../../android/audio-sources/sdk-artifacts/generated/nz/mega/sdk/*.java; do
    cmp -- "$wrapper" "$build/bindings/java/nz/mega/sdk/${wrapper##*/}"
  done
  mkdir -p "$stage/libs/$abi"
  cp "$build/bindings/java/libmega.so" "$stage/libs/$abi/libmega.so"
  "$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip" --strip-unneeded "$stage/libs/$abi/libmega.so"
  # No duplicate compiler output for completed ABIs; the vcpkg cache remains
  # for subsequent artifact builds and is discarded when the set completes.
  rm -rf -- "$build"
done
python3 "$script_dir/verify-mega-android.py" "$stage" --abis "${abis[@]}" --write
