#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Actual ordinary regular-locale routes against a separately staged pinned payload.
set -euo pipefail
umask 077
[[ $# == 1 ]] || {
  echo "Usage: $0 STAGED_REGULAR_LINUX_LOCALE_PAYLOAD" >&2
  exit 2
}
root=$(git rev-parse --show-toplevel)
cd "$root"
source_sha=$(git rev-parse HEAD)
git diff --quiet
git diff --cached --quiet
test -z "$(git ls-files --others --exclude-standard)"
payload=$(realpath -e -- "$1")
[[ -d "$payload" && "$payload" != "$root" && "$payload" != "$root/"* ]]
test -f "$payload/assets/locale-package/receipt.json"
scratch=$(mktemp -d /tmp/ocf-regular-locale-routes.XXXXXXXX)
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/data" "$scratch/config" "$scratch/runtime"
export XDG_DATA_HOME="$scratch/data"
export XDG_CONFIG_HOME="$scratch/config"
export XDG_RUNTIME_DIR="$scratch/runtime"
export OCF_REGULAR_LOCALE_FIXTURES="$payload"
export OCF_REGULAR_LOCALE_ROUTES=1
export OCF_ROUTE_SOURCE="$source_sha"
export OCF_TEST_NATIVE_LAYOUT=1
export FLUTTER_SUPPRESS_ANALYTICS=true
cmake -S native -B "$scratch/native" -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build "$scratch/native" --target ocf_engine --parallel 2
export LD_LIBRARY_PATH="$scratch/native"
"${OCF_FLUTTER:-flutter}" test --no-pub --concurrency=1 --reporter expanded test/regular_locale_routes_test.dart test/morning_locale_presentation_test.dart
