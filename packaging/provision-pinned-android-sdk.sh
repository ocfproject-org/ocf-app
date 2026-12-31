#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Retry only the observed disposable SDK archive transport failure. Never
# change a pinned package, accept an invalid archive, or retry compilation.
set -euo pipefail
[[ $# == 2 && -x "$1" && -d "$2" ]]
sdkmanager=$1
sdk=$2
log=$(mktemp)
trap 'rm -f -- "$log"' EXIT
for attempt in 1 2 3; do
  if "$sdkmanager" --sdk_root="$sdk" --install 'platforms;android-36' 'build-tools;36.0.0' 'ndk;27.1.12297006' 'cmake;3.22.1' >"$log" 2>&1; then
    cat "$log"
    # An SDK-manager success must still resolve all exact pinned inputs.
    grep -Eq '^AndroidVersion\.ApiLevel[[:space:]]*=[[:space:]]*36[[:space:]]*$' "$sdk/platforms/android-36/source.properties"
    grep -Eq '^Pkg\.Revision[[:space:]]*=[[:space:]]*36\.0\.0[[:space:]]*$' "$sdk/build-tools/36.0.0/source.properties"
    grep -Eq '^Pkg\.Revision[[:space:]]*=[[:space:]]*27\.1\.12297006[[:space:]]*$' "$sdk/ndk/27.1.12297006/source.properties"
    grep -Eq '^Pkg\.Revision[[:space:]]*=[[:space:]]*3\.22\.1[[:space:]]*$' "$sdk/cmake/3.22.1/source.properties"
    test -f "$sdk/platforms/android-36/android.jar"
    test -x "$sdk/build-tools/36.0.0/apksigner"
    test -x "$sdk/ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/clang"
    test -x "$sdk/cmake/3.22.1/bin/cmake"
    exit 0
  else
    result=$?
    cat "$log" >&2
    if [[ $attempt == 3 ]] || ! grep -Fq 'Error on ZipFile unknown archive' "$log"; then
      exit "$result"
    fi
    printf 'Pinned SDK package archive invalid on attempt %s; retry fresh SDK-manager request.\n' "$attempt" >&2
    sleep "$((attempt * 10))"
  fi
done
exit 1
