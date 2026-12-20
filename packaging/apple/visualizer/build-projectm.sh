#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Source only from a no-publish probe whose caller owns the temporary directory.
ocf_build_private_macos_projectm() {
  local root=$1 tmp=$2 target=${3:-} patch
  local cmake_target=()
  if [[ -n $target ]]; then
    cmake_target=(-DCMAKE_OSX_DEPLOYMENT_TARGET="$target")
  fi
  patch="$tmp/projectm-fbo.diff"
  base64 -D -i "$root/packaging/apple/visualizer/projectm-4.1.8-explicit-fbo.diff.b64" > "$patch"
  test "$(shasum -a 256 "$patch" | cut -d' ' -f1)" = \
    9770939a75e4e70e725b8e1525b910963699d49831d6d997785ef8e61ea9d5db
  git -c advice.detachedHead=false clone -q --branch v4.1.8 --depth=1 \
    --recurse-submodules --shallow-submodules \
    https://github.com/projectM-visualizer/projectm "$tmp/projectm"
  test "$(git -C "$tmp/projectm" rev-parse HEAD)" = 4967dc003e5206d7df3ff447287f7609c47d2343
  test "$(git -C "$tmp/projectm/vendor/projectm-eval" rev-parse HEAD)" = e8c311e86f4d8c082e96e02b6a33525034eee6d4
  git -C "$tmp/projectm" apply --check "$patch"
  git -C "$tmp/projectm" apply "$patch"
  cmake -S "$tmp/projectm" -B "$tmp/build" -DCMAKE_BUILD_TYPE=Release ${cmake_target[@]+"${cmake_target[@]}"} \
    -DENABLE_GLES=OFF -DENABLE_PLAYLIST=OFF -DENABLE_SYSTEM_PROJECTM_EVAL=OFF \
    -DBUILD_SHARED_LIBS=ON -DENABLE_INSTALL=ON -DCMAKE_INSTALL_PREFIX="$tmp/install" \
    -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_INSTALL_NAME_DIR=@rpath
  cmake --build "$tmp/build" --parallel 4
  cmake --install "$tmp/build"
}
