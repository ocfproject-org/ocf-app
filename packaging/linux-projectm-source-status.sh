# SPDX-License-Identifier: Apache-2.0
# Source this from the renderer preparation and package checks.
ocf_projectm_clean_source() {
  local tree=$1 identity=$2 stage=$3
  if git -C "$tree" diff --exit-code HEAD --quiet; then
    printf 'OCF projectM source provenance (%s): %s clean.\n' "$stage" "$identity"
    return 0
  fi

  printf 'OCF projectM source provenance (%s): %s differs from its pinned HEAD.\n' "$stage" "$identity" >&2
  # Print relative names and mode summaries only, never changed file content
  # or global Git configuration paths. Each checkout is checked independently.
  git -C "$tree" -c core.quotePath=true diff --no-ext-diff --no-renames \
    --ignore-submodules=none --name-status HEAD -- >&2 || true
  git -C "$tree" -c core.quotePath=true diff --no-ext-diff --no-renames \
    --ignore-submodules=none --summary HEAD -- >&2 || true
  GIT_OPTIONAL_LOCKS=0 git -C "$tree" -c core.quotePath=true status \
    --porcelain=v1 --untracked-files=all --ignore-submodules=none >&2 || true
  printf 'OCF projectM Git settings: core.fileMode=%s core.autocrlf=%s\n' \
    "$(git -C "$tree" config --type=bool --get core.fileMode || printf unset)" \
    "$(git -C "$tree" config --get core.autocrlf || printf unset)" >&2
  return 1
}
