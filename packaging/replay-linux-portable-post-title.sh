#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Fixed exact #273/App + three canonical locale source pins. Hosted QA only.
set -euo pipefail
umask 077
[[ "$#" == 1 ]] || exit 2
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted &&
   ${GITHUB_REPOSITORY:-} == ocfproject-org/ocf-app &&
   ${GITHUB_EVENT_NAME:-} == pull_request &&
   ${GITHUB_HEAD_REF:-} == qa/linux-portable-post-title-rehearsal &&
   ${GITHUB_BASE_REF:-} == build/linux-portable-locale-launcher ]]
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
work=$(realpath -e -- "$1")
[[ $work == "${RUNNER_TEMP:?}"/ocf-portable-replay.* && -z "$(ls -A -- "$work")" ]]
export TMPDIR=/tmp GIT_LFS_SKIP_SMUDGE=1 PYTHONDONTWRITEBYTECODE=1
stage=$(mktemp -d /tmp/ocf-private-locale.XXXXXXXX)
trap 'rm -rf -- "$stage"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
runtime=328cb95d48cec20ff4501b7e4db325f546269698
base=ed8075928a30f72289451d0f4186a82ea1b9e443
core=cd221c5d39d21a071419607753f546948287b13e
audio=ce595bfba06d16eb0e97ccfc4c93dfa56280d5fe
old_audio=7bac1134c912df59a55d55d80fb6aa475aea4d37
audit=1bd683830f91607349e674a1a6ec8ff71d6f8057
version=0.1.0-alpha.240
fetch_exact() {
    local repo=$1 dir=$2 revision=$3
    printf "Fetching exact %s %.12s\n" "$repo" "$revision"
    git -C "$dir" fetch --quiet --depth 1 --no-tags "https://github.com/ocfproject-org/$repo.git" "$revision"
    test "$(git -C "$dir" rev-parse --verify 'FETCH_HEAD^{commit}')" = "$revision"
}
mkdir -- "$work"/{appgit,basegit,auditgit,coregit,audiogit,oldaudiogit,app,core,audio,practice,out,deliver,ordinary,replay,packet}
for dir in appgit basegit auditgit coregit audiogit oldaudiogit; do git init -q "$work/$dir"; done
fetch_exact ocf-app "$work/appgit" "$runtime"
fetch_exact ocf-app "$work/basegit" "$base"
fetch_exact ocf-app "$work/auditgit" "$audit"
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
# Trace fixed validation phases only; never print app content or exceptions.
python3 - "$work/replay/lib/private_locale_preview_gate.dart" <<'PYTHON'
from pathlib import Path
import sys
gate = Path(sys.argv[1])
source = gate.read_text()
steps = {
    "    final english = await assets.loadString": "english-personal",
    "    final practiceEnglish = await assets.loadString": "english-affirmations",
    "    final canonicalPractice = await loadPracticeCatalog": "canonical-affirmations",
    "    final canonicalGuide = await assets.loadString": "canonical-guide",
    "    final timing = PersonalFunctionCatalog.decode": "canonical-function-timing",
    "      await loadPrivateMorningCues": "localized-morning",
    "      final practiceText = await assets.loadString": "localized-affirmations",
    "      final projectedPractice = await loadPracticeCatalog": "localized-affirmations-ids",
    "      final provisional = await loader.load": "localized-function-timing",
    "      if (provisional.unavailable.isNotEmpty": "localized-function-parity",
}
trace = "if (const bool.fromEnvironment('OCF_HOSTED_PORTABLE_LOCALE_TRACE'))"
for fragment, phase in steps.items():
    assert source.count(fragment) == 1, phase
    indent = len(fragment) - len(fragment.lstrip())
    line = ' ' * indent + trace + " print('Portable Linux catalog phase: " + phase + "');\n"
    source = source.replace(fragment, line + fragment, 1)
gate.write_text(source)
PYTHON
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
python3 - "$work/replay/lib/private_locale_registry.dart" "$base" "$runtime" <<'PY'
from pathlib import Path
import sys
out = Path(sys.argv[1])
data = out.read_text()
content = f"const privateAppRevision = '{sys.argv[2]}';"
runtime = f"const portableRuntimeSourceRevision = '{sys.argv[3]}';"
assert data.count(content) == 1 and "portableRuntimeSourceRevision" not in data
# Keep the independently pinned Morning Cue content lineage untouched.
# Add the runtime binding only after an exact Git export and clean replay.
out.write_text(data.replace(content, content + "\n" + runtime))
PY
git -C "$work/auditgit" show "$audit:tool/audit_locale_surfaces.py" >"$work/ordinary/tool/app-locale-audit.py"
inventory_sha=$(python3 "$work/ordinary/tool/app-locale-audit.py" inventory | jq -er .inventory_sha256)
# This inventory describes the exact ordinary #273 baseline, not installed coverage.
PYTHONPATH="$root/packaging" python3 - "$root/packaging/freeze-linux-portable-locale.py" \
  "$work/replay" "$work/pinned-stage.tar.gz" <<'PYTHON'
from pathlib import Path
import runpy
import sys
runpy.run_path(sys.argv[1])["pack"](Path(sys.argv[2]), Path(sys.argv[3]))
PYTHON
# The host treats the archive as same-run output from the reviewed hard-coded
# source pipeline. These digests give byte identity, not independent approval.
digest=$(sha256sum "$work/pinned-stage.tar.gz" | cut -d' ' -f1)
# The pinned Audio commit is also the source of the in-scope website catalog;
# website deployment/version is out of scope for this Linux-only rehearsal.
python3 "$root/packaging/freeze-linux-portable-locale.py" --repository "$work/appgit" \
  --input "$work/pinned-stage.tar.gz" --input-sha256 "$digest" --runtime-sha "$runtime" \
  --inventory-sha256 "$inventory_sha" --audio-sha "$audio" --website-sha "$audio" \
  --version "$version" --output "$work/packet"
git -C "$work/appgit" checkout -q --detach "$runtime"
archive_sha=$(sha256sum "$work/packet/staged-source.tar.gz" | cut -d' ' -f1)
plan_sha=$(sha256sum "$work/packet/locale-plan.json" | cut -d' ' -f1)
bash "$root/packaging/rehearse-linux-portable-locale.sh" "$runtime" \
     "$work/packet/staged-source.tar.gz" "$archive_sha" "$work/packet/locale-plan.json" \
     "$plan_sha" "$work/appgit"
