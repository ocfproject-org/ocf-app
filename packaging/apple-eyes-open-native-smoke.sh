#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Explicit no-publish probe; use a genuine Apple host or existing macOS runner.
set -euo pipefail

if [[ $(uname -s) != Darwin ]]; then
  printf '%s\n' 'Requires a macOS host and Xcode command-line tools.' >&2
  exit 2
fi
if [[ $# != 0 ]]; then
  printf '%s\n' 'Usage: apple-eyes-open-native-smoke.sh' >&2
  exit 2
fi
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
tmp=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ocf-cgl-smoke.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
patch="$tmp/projectm-fbo.diff"
base64 -D -i "$root/packaging/apple/visualizer/projectm-4.1.8-explicit-fbo.diff.b64" > "$patch"
test "$(shasum -a 256 "$patch" | cut -d' ' -f1)" = \
  7eb0302ea70a08f6ae8f3293f71307b16a79780a59f658384dec077d7723ce35

git -c advice.detachedHead=false clone -q --branch v4.1.8 --depth=1 \
  --recurse-submodules --shallow-submodules \
  https://github.com/projectM-visualizer/projectm "$tmp/projectm"
test "$(git -C "$tmp/projectm" rev-parse HEAD)" = 4967dc003e5206d7df3ff447287f7609c47d2343
test "$(git -C "$tmp/projectm/vendor/projectm-eval" rev-parse HEAD)" = e8c311e86f4d8c082e96e02b6a33525034eee6d4
git -C "$tmp/projectm" apply --check "$patch"
git -C "$tmp/projectm" apply "$patch"
cmake -S "$tmp/projectm" -B "$tmp/build" -DCMAKE_BUILD_TYPE=Release \
  -DENABLE_GLES=OFF -DENABLE_PLAYLIST=OFF -DENABLE_SYSTEM_PROJECTM_EVAL=OFF \
  -DBUILD_SHARED_LIBS=ON -DENABLE_INSTALL=ON -DCMAKE_INSTALL_PREFIX="$tmp/install" \
  -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_NAME_DIR=@rpath
cmake --build "$tmp/build" --parallel 4
cmake --install "$tmp/build"

xcrun --sdk macosx clang++ -std=c++17 -O2 -Wall -Wextra -Werror \
  -DGL_SILENCE_DEPRECATION -I "$tmp/install/include" \
  "$root/native/tests/apple_projectm_cgl_probe.cpp" "$root/native/apple_visual_frame.cpp" \
  -L "$tmp/install/lib" -Wl,-rpath,"$tmp/install/lib" -lprojectM-4 \
  -framework OpenGL -o "$tmp/probe"
otool -L "$tmp/probe" | tee "$tmp/probe-links.txt"
grep -Eq '^[[:space:]]+@rpath/libprojectM-4([.][0-9]+)*[.]dylib[[:space:]]' "$tmp/probe-links.txt"
# The exact private dylib is the only projectM resolution path; the native
# runtime also checks the version and explicit-FBO symbol before producing pixels.
env -u DYLD_LIBRARY_PATH -u DYLD_FALLBACK_LIBRARY_PATH -u DYLD_INSERT_LIBRARIES \
  "$tmp/probe" | tee "$tmp/probe.log"
grep -Eq '^CGL PROJECTM FBO: (4[0-8])/48 colored frames, ([3-4][0-9]) distinct hashes, no GL errors$' "$tmp/probe.log"
