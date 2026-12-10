#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Credential-free with respect to Play; never signs or uploads an artifact.
set -euo pipefail
[[ $# == 2 ]] || { echo "Usage: $0 UNSIGNED_AAB APPROVED_SOURCE_SHA" >&2; exit 2; }
file=$1
sha=$2
[[ "$sha" =~ ^[a-f0-9]{40}$ && -f "$file" && ! -L "$file" && "$file" == *.aab ]] || {
  echo "Expected a regular AAB and independently approved full source SHA." >&2; exit 2;
}
file=$(realpath -- "$file")
repo=ocfproject-org/ocf-app
verifier="${HOME:?}/.local/opt/ocf-m1/attestation/gh-2.106.1"
verifier_sha=d7c84653fee9e492ca7da25ba8619635e9d7b6d6d7ce3f1f0e0dea67bb61675c
[[ -x "$verifier" && -f "$verifier" && ! -L "$verifier" ]] &&
  printf '%s  %s\n' "$verifier_sha" "$verifier" | sha256sum --check --status || {
  echo "Verified OCF-specific GitHub CLI is missing or has changed." >&2; exit 3;
}
# Hard-coded trust boundary; callers must not supply an arbitrary repo/ref/workflow.
"$verifier" attestation verify "$file" --repo "$repo" \
  --signer-workflow "$repo/.github/workflows/play-build-rehearsal.yml" \
  --signer-digest "$sha" --source-digest "$sha" --source-ref refs/heads/main \
  --deny-self-hosted-runners
