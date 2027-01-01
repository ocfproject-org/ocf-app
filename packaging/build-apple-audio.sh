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
visual=OFF
analysis=OFF
# Exact candidate marker must match its Dart flags. Ordinary and device
# builds explicitly retain the existing renderer-free native audio ABI.
if [[ "${OCF_IOS_PROJECTM_PROOF:-}" == 1 ]]; then
  [[ "$PLATFORM_NAME" == iphonesimulator ]] || { echo "error: ProjectM proof is Simulator-only" >&2; exit 1; }
  python3 - "${DART_DEFINES:-}" <<'PY'
import base64, sys
decoded = [base64.b64decode(x, validate=True).decode() for x in sys.argv[1].split(",") if x]
required = ["OCF_IOS_PROJECTM_PROOF=true", "OCF_IOS_PROJECTM_ANALYSIS_PROOF=true",
            "OCF_LABS_ORIGINAL_MOTION=true", "OCF_EXPERIMENTAL_VISUAL_SOURCES=true"]
for name in required:
    assert decoded.count(name) == 1
    assert len([x for x in decoded if x.split("=")[0] == name.split("=")[0]]) == 1
assert "OCF_APPLE_PRODUCTION=true" not in decoded
PY
  visual=ON
  analysis=ON
elif [[ ",${DART_DEFINES:-}," == *,T0NGX0lPU19QUk9KRUNUTV9QUk9PRj10cnVl,* ||
        ",${DART_DEFINES:-}," == *,T0NGX0lPU19QUk9KRUNUTV9BTkFMWVNJU19QUk9PRj10cnVl,* ]]; then
  echo "error: iOS ProjectM Dart proof requires exact native Simulator settings" >&2
  exit 1
fi
# Do not let Xcode's inherited simulator SDKROOT leak into a cross-target;
# the exact selected SDK and deployment target are passed explicitly.
unset SDKROOT
cmake -S "${SRCROOT:?}/../native" -B "$build" -G "Unix Makefiles" \
  -DCMAKE_SYSTEM_NAME="$system" \
  -DCMAKE_OSX_SYSROOT="$sdk" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET="$minimum" \
  -DCMAKE_OSX_ARCHITECTURES="$architectures" \
  -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
  -DCMAKE_BUILD_TYPE=Release -DOCF_APPLE_STATIC_ENGINE=ON \
  -DOCF_LABS_VISUAL_AUDIO="$visual" -DOCF_LABS_CONTINUOUS_ANALYSIS="$analysis"
cmake --build "$build" --target ocf_engine --parallel 4
if [[ "$visual" == ON ]]; then
  bash "$SRCROOT/../packaging/build-ios-projectm-proof.sh"
fi
