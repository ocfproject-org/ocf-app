#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
src="$root/android/app/src/main/kotlin/org/ocfproject/ocf/preview"
scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT

kotlinc "$src/OfficialDownloadLeases.kt" \
  "$root/tool/fixtures/android/OfficialDownloadLeasesTest.kt" \
  -include-runtime -d "$scratch/official-download-leases.jar"
java -jar "$scratch/official-download-leases.jar"
