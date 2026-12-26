#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
# Same independently approved CLI version/binary hash used for Apple receipts.
target=$(mktemp -d "$RUNNER_TEMP/ocf-play-gh.XXXXXXXX")
archive="$target/gh.tar.gz"
curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
  https://github.com/cli/cli/releases/download/v2.106.1/gh_2.106.1_linux_amd64.tar.gz -o "$archive"
printf '1bbab1a7006c882dcfb729ea48dd592958b0a681b38da26692018f941955266d  %s\n' "$archive" | sha256sum --check --status
tar -xOf "$archive" gh_2.106.1_linux_amd64/bin/gh > "$target/gh"
printf 'd7c84653fee9e492ca7da25ba8619635e9d7b6d6d7ce3f1f0e0dea67bb61675c  %s\n' "$target/gh" | sha256sum --check --status
chmod 700 "$target/gh"
rm -f -- "$archive"
"$target/gh" --version | grep -F 'gh version 2.106.1'
"$target/gh" attestation verify --help | grep -F -- '--deny-self-hosted-runners'
printf '%s\n' "$target" >> "$GITHUB_PATH"
