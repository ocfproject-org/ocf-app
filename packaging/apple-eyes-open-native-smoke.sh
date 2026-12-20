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
source "$root/packaging/apple/visualizer/build-projectm.sh"
ocf_build_private_macos_projectm "$root" "$tmp"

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

# Exercise the exact same native entry points used by the Swift app channel.
xcrun --sdk macosx clang++ -std=c++17 -O2 -Wall -Wextra -Werror \
  -DGL_SILENCE_DEPRECATION -I "$tmp/install/include" \
  "$root/native/tests/apple_projectm_app_worker_probe.cpp" \
  "$root/native/apple_cgl_projectm.cpp" "$root/native/apple_visual_frame.cpp" \
  -L "$tmp/install/lib" -Wl,-rpath,"$tmp/install/lib" -lprojectM-4 \
  -framework OpenGL -o "$tmp/app-worker"
pack="$tmp/.milkdrop-hosted-probe"
python3 "$root/packaging/apple/visualizer/stage-original-probe.py" "$pack"
env -u DYLD_LIBRARY_PATH -u DYLD_FALLBACK_LIBRARY_PATH -u DYLD_INSERT_LIBRARIES \
  "$tmp/app-worker" "$pack/Milkdrop-Original/3dRaGoNs & Unchained - Dragon Science.milk" \
  "$pack/textures" | tee "$tmp/app-worker.log"
grep -Fq 'serial thread handoff and close passed' "$tmp/app-worker.log"
grep -Fq 'MACOS ORIGINAL:' "$tmp/app-worker.log"
