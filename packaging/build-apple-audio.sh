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
# Do not let Xcode's inherited simulator SDKROOT leak into a cross-target;
# the exact selected SDK and deployment target are passed explicitly.
unset SDKROOT
eyes_open_probe=OFF
eyes_open_projectm=""
if [[ $system == Darwin && ${OCF_MACOS_VISUAL_FRAME_PROBE:-NO} == YES ]]; then
  eyes_open_probe=ON
  eyes_open_projectm=${OCF_MACOS_PROJECTM_STAGE:-}
fi
cmake -S "${SRCROOT:?}/../native" -B "$build" -G "Unix Makefiles" \
  -DCMAKE_SYSTEM_NAME="$system" \
  -DCMAKE_OSX_SYSROOT="$sdk" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET="$minimum" \
  -DCMAKE_OSX_ARCHITECTURES="$architectures" \
  -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
  -DCMAKE_BUILD_TYPE=Release -DOCF_APPLE_STATIC_ENGINE=ON \
  -DOCF_MACOS_VISUAL_FRAME_PROBE="$eyes_open_probe" -DOCF_MACOS_PROJECTM_STAGE="$eyes_open_projectm"
cmake --build "$build" --target ocf_engine --parallel 4
