#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Run the exact product's existing public stage on its own detached checkout.
# The protected current control checkout is not the released product.
set -euo pipefail
[[ $# == 4 && "$1" == "$OCF_REVIEWED_SHA" && "$2" == "$OCF_APPLE_BUILD_NUMBER" &&
   ( "$3" == apple-ios-production || "$3" == apple-macos-production ) ]]
python3 packaging/apple/public-store-source-admission.py
control=$(pwd)
product=$(mktemp -d "${RUNNER_TEMP:?}/ocf-public-store-product.XXXXXXXX")
rmdir "$product"
git worktree add --detach "$product" "$1"
trap 'git -C "$control" worktree remove --force -- "$product"' EXIT
(
  cd "$product"
  bash packaging/apple/stage-production.sh "$1" "$2" "$3" "$4"
)
