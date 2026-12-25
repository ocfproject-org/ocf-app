#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Source-only actual ordinary Personal route, never a real microphone/output.
set -euo pipefail
umask 077
[[ $# == 1 && $(uname -s) == Linux ]]
root=$(git rev-parse --show-toplevel)
cd "$root"
source=$(git rev-parse HEAD)
git diff --quiet
git diff --cached --quiet
test -z "$(git ls-files --others --exclude-standard)"
payload=$(realpath -e -- "$1")
[[ -d "$payload" && "$payload" != "$root" && "$payload" != "$root/"* ]]
test -f "$payload/assets/locale-package/receipt.json"
scratch=$(mktemp -d /tmp/ocf-ordinary-personal.XXXXXXXX)
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/data" "$scratch/config" "$scratch/runtime"
export XDG_DATA_HOME="$scratch/data" XDG_CONFIG_HOME="$scratch/config" XDG_RUNTIME_DIR="$scratch/runtime"
export OCF_REGULAR_LOCALE_FIXTURES="$payload" OCF_ORDINARY_PERSONAL_ASSEMBLY=1 OCF_ROUTE_SOURCE="$source"
export FLUTTER_SUPPRESS_ANALYTICS=true
cmake -S native -B "$scratch/native" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS=-DOCF_TEST_PACED_NULL_AUDIO
cmake --build "$scratch/native" --target ocf_engine --parallel 2
export LD_LIBRARY_PATH="$scratch/native"
"${OCF_FLUTTER:-flutter}" test --no-pub --concurrency=1 --reporter expanded test/ordinary_personal_native_assembly_route_test.dart
