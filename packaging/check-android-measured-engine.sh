#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# A packaged measured-mode engine must export both native FFI entry points.
set -euo pipefail
[[ $# == 1 && -f $1 ]]
: "${ANDROID_HOME:?Set ANDROID_HOME to the prepared Android SDK}"
nm="$ANDROID_HOME/ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-nm"
symbols=$("$nm" --dynamic --defined-only "$1")
for name in ocf_labs_analysis_enable ocf_labs_analysis_spectrum; do
  grep -E "[[:space:]]T[[:space:]]$name$" <<<"$symbols"
done
