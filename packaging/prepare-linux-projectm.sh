#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Build the already-audited Linux renderer, never fetch a visualizer preset.
set -euo pipefail
prefix=$(realpath -e -- "${1:?usage: prepare-linux-projectm.sh EMPTY_PREFIX}")
[[ -d "$prefix" && -z "$(find "$prefix" -mindepth 1 -maxdepth 1 -print -quit)" ]]
renderer=4967dc003e5206d7df3ff447287f7609c47d2343
evaluator=e8c311e86f4d8c082e96e02b6a33525034eee6d4
git clone --depth 1 --branch v4.1.8 --no-checkout \
    https://github.com/projectM-visualizer/projectm.git "$prefix/src"
test "$(git -C "$prefix/src" rev-parse HEAD)" = "$renderer"
git -C "$prefix/src" checkout --detach "$renderer"
test "$(git -C "$prefix/src" rev-parse 'HEAD:vendor/projectm-eval')" = "$evaluator"
git -C "$prefix/src" submodule update --init --depth 1 -- vendor/projectm-eval
test "$(git -C "$prefix/src/vendor/projectm-eval" rev-parse HEAD)" = "$evaluator"
cmake -S "$prefix/src" -B "$prefix/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release -DENABLE_GLES=ON \
    -DENABLE_SYSTEM_PROJECTM_EVAL=OFF -DENABLE_PLAYLIST=OFF \
    -DENABLE_INSTALL=OFF -DBUILD_TESTING=OFF
cmake --build "$prefix/build" --parallel 2
test -f "$prefix/build/src/libprojectM/libprojectM-4.so.4.1.8"
