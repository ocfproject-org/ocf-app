#!/usr/bin/env bash
# Called by the Apple Xcode targets. No network access, downloads or signing.
set -euo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
command -v cmake >/dev/null || { echo 'error: Apple native audio requires CMake 3.18 or newer on PATH.' >&2; exit 1; }
case "${PLATFORM_NAME:?}" in
  macosx)
    system=Darwin
    minimum=${MACOSX_DEPLOYMENT_TARGET:?}
    ;;
  iphoneos|iphonesimulator)
    system=iOS
    minimum=${IPHONEOS_DEPLOYMENT_TARGET:?}
    ;;
  *) echo "error: Unsupported Apple audio platform: $PLATFORM_NAME" >&2; exit 1 ;;
esac
architectures=""
read -ra targets <<<"${ARCHS:?}"
for arch in "${targets[@]}"; do
  case "$arch" in
    arm64|x86_64) architectures="${architectures:+$architectures;}$arch" ;;
    *) echo "error: Unsupported Apple audio architecture: $arch" >&2; exit 1 ;;
  esac
done
test -n "$architectures"
sdk=$(xcrun --sdk "$PLATFORM_NAME" --show-sdk-path)
build="${DERIVED_FILE_DIR:?}/ocf-native"
case "${OCF_ENABLE_PORTABLE_OGG:-0}" in
  0) selected_ogg=OFF ;;
  1) selected_ogg=ON ;;
  *) echo 'error: invalid OCF_ENABLE_PORTABLE_OGG.' >&2; exit 1 ;;
esac
# Do not let Xcode's inherited simulator SDKROOT leak into a cross-target;
# the exact selected SDK and deployment target are passed explicitly.
unset SDKROOT
cmake -S "${SRCROOT:?}/../native" -B "$build" -G "Unix Makefiles" \
  -DCMAKE_SYSTEM_NAME="$system" \
  -DCMAKE_OSX_SYSROOT="$sdk" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET="$minimum" \
  -DCMAKE_OSX_ARCHITECTURES="$architectures" \
  -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
  -DCMAKE_BUILD_TYPE=Release -DOCF_APPLE_STATIC_ENGINE=ON -DOCF_SELECTED_OGG_CODECS="$selected_ogg"
cmake --build "$build" --target ocf_engine --parallel 4

# Xcode receives one engine archive regardless of qualification state.
if [[ "$selected_ogg" == ON ]]; then
  xcrun libtool -static -o "$build/libocf_engine_xcode.a.tmp" \
    "$build/libocf_engine.a" \
    "$build/third_party/selected_ogg/libocf_selected_ogg.a" \
    "$build/third_party/selected_ogg/opus/libopus.a"
else
  cp "$build/libocf_engine.a" "$build/libocf_engine_xcode.a.tmp"
fi
mv -f "$build/libocf_engine_xcode.a.tmp" "$build/libocf_engine_xcode.a"
