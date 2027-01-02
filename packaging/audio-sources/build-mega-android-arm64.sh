#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Source-pinned, unsigned SDK build; no user credentials or audio.
set -euo pipefail
script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
stage=$(realpath -m -- "${1:?Set destination stage}")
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
cmake --preset mega-android -S "$w/sdk" -B "$w/build" -DVCPKG_ROOT="$VCPKG_ROOT" -DCMAKE_BUILD_TYPE=Release -DCMAKE_MAKE_PROGRAM=/usr/bin/make -DANDROID_PLATFORM=28 -DANDROID_ABI=arm64-v8a -DENABLE_SYNC=ON -DENABLE_CHAT=ON -DUSE_LIBUV=ON -DENABLE_MEDIA_FILE_METADATA=OFF -DMEGA_USE_WSUPLOAD=OFF "-DCMAKE_C_FLAGS=$prefix" "-DCMAKE_CXX_FLAGS=$prefix"
# Keep the reproducible C locale; the pinned SDK generates UTF-8 Java sources.
JDK_JAVAC_OPTIONS='-encoding UTF-8' cmake --build "$w/build" --parallel 6 --target SDKJavaBindings
# Generated Java wrappers must be the exact corresponding native ABI.
for wrapper in "$script_dir"/../../android/audio-sources/sdk-artifacts/generated/nz/mega/sdk/*.java; do
  cmp -- "$wrapper" "$w/build/bindings/java/nz/mega/sdk/${wrapper##*/}"
done
mkdir -p "$stage/libs/arm64-v8a"
cp "$w/build/bindings/java/libmega.so" "$stage/libs/arm64-v8a/libmega.so"
"$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip" --strip-unneeded "$stage/libs/arm64-v8a/libmega.so"
python3 "$script_dir/verify-mega-android-arm64.py" "$stage" --write
