#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Fixed exact #273/App + three canonical locale source pins. Hosted Apple QA only; same pinned projection as Linux #277.
set -euo pipefail
umask 077
[[ "$#" == 1 ]] || exit 2
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted &&
   ${GITHUB_REPOSITORY:-} == ocfproject-org/ocf-app &&
   ${GITHUB_EVENT_NAME:-} == pull_request &&
   ( ( ${GITHUB_HEAD_REF:-} == qa/apple-portable-post-title-rehearsal &&
       ${GITHUB_BASE_REF:-} == fix/locale-default-named-timeline ) ||
     ( ${GITHUB_HEAD_REF:-} == qa/apple-hosted-localized-catalog &&
       ${GITHUB_BASE_REF:-} == qa/apple-portable-post-title-rehearsal ) ||
     ( ${GITHUB_HEAD_REF:-} == qa/apple-hosted-my-morning &&
       ${GITHUB_BASE_REF:-} == qa/apple-hosted-localized-catalog ) ) ]]
work=$(cd -- "$1" && pwd -P)
[[ $work == "$(cd -- "${RUNNER_TEMP:?}" && pwd -P)"/ocf-apple-replay.* && -z "$(ls -A -- "$work")" ]]
export TMPDIR=/tmp GIT_LFS_SKIP_SMUDGE=1 PYTHONDONTWRITEBYTECODE=1
stage=$(mktemp -d /tmp/ocf-private-locale.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
runtime=328cb95d48cec20ff4501b7e4db325f546269698
if [[ ${GITHUB_HEAD_REF:-} == qa/apple-hosted-my-morning ]]; then
  runtime=516e3f1727639a64471f12208b2ec1e08eb31039
fi
base=ed8075928a30f72289451d0f4186a82ea1b9e443
core=cd221c5d39d21a071419607753f546948287b13e
audio=ce595bfba06d16eb0e97ccfc4c93dfa56280d5fe
old_audio=7bac1134c912df59a55d55d80fb6aa475aea4d37
fetch_exact() {
    local repo=$1 dir=$2 revision=$3
    printf "Fetching exact %s %.12s\n" "$repo" "$revision"
    git -C "$dir" fetch --quiet --depth 1 --no-tags "https://github.com/ocfproject-org/$repo.git" "$revision"
    test "$(git -C "$dir" rev-parse --verify 'FETCH_HEAD^{commit}')" = "$revision"
}
mkdir -- "$work"/{appgit,basegit,coregit,audiogit,oldaudiogit,app,core,audio,practice,out,deliver,ordinary,replay}
for dir in appgit basegit coregit audiogit oldaudiogit; do git init -q "$work/$dir"; done
fetch_exact ocf-app "$work/appgit" "$runtime"
fetch_exact ocf-app "$work/basegit" "$base"
fetch_exact open-consciousness-functions "$work/coregit" "$core"
fetch_exact open-consciousness-functions-audio "$work/audiogit" "$audio"
fetch_exact open-consciousness-functions-audio "$work/oldaudiogit" "$old_audio"
git -C "$work/appgit" archive "$runtime" | tar -x -C "$work/ordinary"
git -C "$work/basegit" archive "$base" | tar -x -C "$work/app"
git -C "$work/coregit" archive "$core" | tar -x -C "$work/core"
run_projection() {
  local label=$1
  shift
  if ! "$@" >"$work/projection.log" 2>&1; then
    printf 'Projection failed: %s (content output suppressed)\n' "$label" >&2
    return 1
  fi
  printf 'Verified: %s\n' "$label"
}
cd -- "$work/ordinary"
python3 - "$base" "$core" "$audio" "$old_audio" <<'PY'
import json
from pathlib import Path
import sys
stage = json.loads(Path("tool/private-locale-registry.json").read_text())
audio = json.loads(Path("tool/practice_affirmation_preview_pin.json").read_text())
assert sys.argv[1:] == [stage["app_revision"], stage["core_revision"],
                        audio["revision"], audio["negativeControlRevision"]]
PY
python3 -m venv "$work/core-venv"
export PATH="$work/core-venv/bin:$PATH"
export PYTHONPATH="$work/core/scripts"
run_projection 'exact Core projection dependencies' python3 -m pip install "$work/core"
cp -- "$work/app/assets/practice/morning-cues.json" "$work/morning-cues.json"
run_projection '59 Personal Function assets per locale' python3 tool/project-private-personal-receipts.py "$work"
run_projection 'Morning Cues' python3 tool/project-private-morning-receipts.py "$work"
run_projection 'standalone Preparation' python3 tool/project-private-preparation-receipts.py
git -C "$work/audiogit" show "$audio:site/assets/js/affirmations-data.js" >"$work/audio/canonical.js"
for locale in es pt-BR; do
  path="docs/localization/affirmations-drafts/$locale.json"
  git -C "$work/audiogit" show "$audio:$path" >"$work/audio/$locale.json"
  git -C "$work/oldaudiogit" show "$old_audio:$path" >"$work/audio/stale-$locale.json"
done
cp -a -- "$work/app/." "$stage/"
cp -a -- assets/catalog/preparation-locales-draft "$stage/assets/catalog/"
mkdir -p -- "$stage/localization"
cp -a -- localization/browse-cue-drafts "$stage/localization/"
for file in tool/{stage-private-locale-preview.py,private-locale-registry.json,private_*.dart.in}; do
  cp -- "$file" "$stage/tool/"
done
run_projection '783 affirmations and stale negatives per locale' bash "$stage/tool/verify_practice_affirmation_preview.sh" "$work/audio" "$work/practice"
run_projection 'unmodified canonical private source checks' python3 "$stage/tool/stage-private-locale-preview.py" \
  --private-provisional "$stage" "$work/deliver" "$work/practice" "$work/out"
# Replay only the audited generated changes over the exact product export.
cp -a -- "$work/ordinary/." "$work/replay/"
for relative in pubspec.yaml lib/main.dart lib/official_page.dart lib/official_function_guide.dart; do
    git merge-file -p "$work/ordinary/$relative" "$work/app/$relative" "$stage/$relative" > "$work/replay/$relative"
done
for relative in lib/private_{function_transcript,guide_preview,locale_preview_gate,locale_registry,morning_cues}.dart; do
    [[ ! -e "$work/replay/$relative" ]]
    cp -- "$stage/$relative" "$work/replay/$relative"
done
for locale in es pt-BR; do
  for relative in "assets/personal/provisional/$locale.json" \
    "assets/practice/affirmations-$locale.json" "assets/practice/morning-cues-$locale.json" \
    "assets/catalog/preparation-locales-draft/$locale.json" \
    "assets/catalog/function-locales-draft/browse-cues-$locale.json"; do
    mkdir -p -- "$(dirname -- "$work/replay/$relative")"
    if [[ -e "$work/replay/$relative" ]]; then cmp -- "$stage/$relative" "$work/replay/$relative"
    else cp -- "$stage/$relative" "$work/replay/$relative"; fi
  done
done
# These are exact ordinary #273 inputs, never writable outputs of staging.
for relative in pubspec.lock lib/timeline.dart lib/timeline_page.dart \
    assets/personal/en-US.json assets/practice/affirmations.json; do
  cmp -- "$work/ordinary/$relative" "$work/replay/$relative"
done
cmp -- "$work/ordinary/assets/practice/morning-cues.json" "$work/replay/assets/practice/morning-cues.json"
printf 'Verified: exact runtime %s Timeline, lockfile, and canonical English inputs\n' "$runtime"
