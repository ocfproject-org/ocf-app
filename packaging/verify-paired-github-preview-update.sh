#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Produce one inventory from two final signed APKs; never sign or publish.
set -euo pipefail
[[ $# == 5 ]] || {
  echo "Usage: $0 TAG ARM64_UNSIGNED ARM64_SIGNED X64_UNSIGNED X64_SIGNED" >&2
  exit 2
}
scripts=$(dirname "$0")
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
bash "$scripts/verify-signed-github-preview-update.sh" "$1" "$2" "$3" >"$stage/arm64.json"
bash "$scripts/verify-signed-github-preview-update.sh" "$1" "$4" "$5" >"$stage/x64.json"
python3 "$scripts/pair-android-update-receipts.py" "$1" "$stage/arm64.json" "$3" "$stage/x64.json" "$5"
