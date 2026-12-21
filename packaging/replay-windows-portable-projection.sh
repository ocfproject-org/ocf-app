#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Exact #273 runtime + canonical projection, adapted from reviewed App #277.
# Does not use Linux-specific launcher, tracing, plan, receipts or packages.
set -euo pipefail
umask 077
[[ "$#" == 1 ]] || exit 2
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
work=$(realpath -e -- "$1")
if [[ ${work##*/} != ocf-win-replay.* || -n "$(ls -A -- "$work")" ]]; then
    echo "Use a new, empty ocf-win-replay.* QA directory." >&2
    exit 2
fi
export GIT_LFS_SKIP_SMUDGE=1 PYTHONDONTWRITEBYTECODE=1 PYTHONUTF8=1 PIP_NO_CACHE_DIR=1
# The canonical verifier requires a newly created direct child of its temp root.
# Bound the Python temp root to this one disposable projection instead of
# weakening that check or writing outside the checked QA workspace.
if [[ ${RUNNER_OS:-} = Windows ]]; then
    export TMPDIR="$(cygpath -w "$work")"
else
    export TMPDIR="$work"
fi
export TMP="$TMPDIR" TEMP="$TMPDIR"
stage=$(mktemp -d "$work/ocf-private-locale.XXXXXXXX")
trap 'exit 130' INT
trap 'exit 143' TERM
runtime=04a820e41a44fe41686d74bc1626c6f28627c18c
base=ed8075928a30f72289451d0f4186a82ea1b9e443
core=cd221c5d39d21a071419607753f546948287b13e
audio=ce595bfba06d16eb0e97ccfc4c93dfa56280d5fe
old_audio=7bac1134c912df59a55d55d80fb6aa475aea4d37
audit=1bd683830f91607349e674a1a6ec8ff71d6f8057
version=0.1.0-alpha.240
true_main=829e9ca00a898f56bb7781dfd5947aedf99ecf3e
host_python=$(command -v python3 || command -v python)
if [[ ${RUNNER_OS:-} = Windows ]]; then host_python=$(command -v python); fi
fetch_exact() {
    local repo=$1 dir=$2 revision=$3
    printf "Fetching exact %s %.12s\n" "$repo" "$revision"
    git -C "$dir" fetch --quiet --depth 1 --no-tags "https://github.com/ocfproject-org/$repo.git" "$revision"
    test "$(git -C "$dir" rev-parse --verify 'FETCH_HEAD^{commit}')" = "$revision"
}
mkdir -- "$work"/{appgit,basegit,auditgit,coregit,audiogit,oldaudiogit,app,core,audio,practice,out,deliver,ordinary,replay,packet}
for dir in appgit basegit auditgit coregit audiogit oldaudiogit; do git init -q "$work/$dir"; done
# Ancestry verification needs real parent objects (not shallow tip-only clones).
git -C "$work/appgit" fetch --quiet --depth 80 --no-tags https://github.com/ocfproject-org/ocf-app.git "$runtime"
test "$(git -C "$work/appgit" rev-parse --verify 'FETCH_HEAD^{commit}')" = "$runtime"
git -C "$work/appgit" merge-base --is-ancestor "$true_main" "$runtime"
fetch_exact ocf-app "$work/basegit" "$base"
fetch_exact ocf-app "$work/auditgit" "$audit"
fetch_exact open-consciousness-functions "$work/coregit" "$core"
fetch_exact open-consciousness-functions-audio "$work/audiogit" "$audio"
fetch_exact open-consciousness-functions-audio "$work/oldaudiogit" "$old_audio"
archive_exact() {
    # Git for Windows can apply core.autocrlf even to git archive. The
    # canonical contract is reviewed LF object bytes, not a host checkout.
    git -c core.autocrlf=false -c core.eol=lf -C "$1" archive "$2" | tar -x -C "$3"
}
archive_exact "$work/appgit" "$runtime" "$work/ordinary"
archive_exact "$work/basegit" "$base" "$work/app"
archive_exact "$work/coregit" "$core" "$work/core"
# Validate transport before calling a projector: never normalize unknown
# bytes to make a checksum pass.
git -C "$work/basegit" show "$base:assets/personal/en-US.json" |
    cmp - "$work/app/assets/personal/en-US.json"
run_projection() {
  local label=$1
  shift
  if ! "$@" >"$work/projection.log" 2>&1; then
    printf 'Projection failed: %s (content output suppressed)\n' "$label" >&2
    # Keep diagnostic output free of narration, captions, and asset payloads.
    # Recognized mechanical failure labels below are constant, and stack
    # summaries print only Python source basenames, function names and lines.
    "$host_python" -B - "$work/projection.log" >&2 <<'PYTHON'
from pathlib import Path
import re
import sys

tail = Path(sys.argv[1]).read_bytes()[-16384:].decode("utf-8", errors="replace")
frames = re.findall(r'  File "[^"]*?([A-Za-z0-9_.-]+[.]py)", line ([0-9]+), in ([A-Za-z_<>]+)', tail)
errors = re.findall(r"(?m)^([A-Za-z_][A-Za-z0-9_.]*(?:Error|Exception)):", tail)
for name, line, function in frames[-8:]:
    print(f"  {name}:{line} in {function}")
if errors:
    print("  projection failure type:", errors[-1])
for phrase in ("English SHA mismatch", "locale catalog problems", "No module named",
               "cannot import name", "No such file or directory", "WinError 206",
               "could not find", "exact stage asset"):
    if phrase in tail:
        print("  projection failure category:", phrase)
PYTHON
    return 1
  fi
  printf 'Verified: %s\n' "$label"
}
cd -- "$work/ordinary"
"$host_python" - "$base" "$core" "$audio" "$old_audio" <<'PY'
import json
from pathlib import Path
import sys
stage = json.loads(Path("tool/private-locale-registry.json").read_text())
audio = json.loads(Path("tool/practice_affirmation_preview_pin.json").read_text())
assert sys.argv[1:] == [stage["app_revision"], stage["core_revision"],
                        audio["revision"], audio["negativeControlRevision"]]
PY
"$host_python" -m venv "$work/core-venv"
if [[ ${RUNNER_OS:-} = Windows ]]; then
    export PATH="$work/core-venv/Scripts:$PATH"
    export PYTHONPATH="$(cygpath -w "$work/core/scripts")"
else
    export PATH="$work/core-venv/bin:$PATH"
    export PYTHONPATH="$work/core/scripts"
fi
project_python=$(command -v python)
run_projection 'exact Core projection dependencies' "$project_python" -m pip install "$work/core"
cp -- "$work/app/assets/practice/morning-cues.json" "$work/morning-cues.json"
run_projection '59 Personal Function assets per locale' "$project_python" tool/project-private-personal-receipts.py "$work"
run_projection 'Morning Cues' "$project_python" tool/project-private-morning-receipts.py "$work"
run_projection 'standalone Preparation' "$project_python" tool/project-private-preparation-receipts.py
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
# Four reviewed generated Dart/YAML text writes must produce LF, which is
# Python's default on the measurement host but not on Windows. Pin newline
# behavior in this scratch projector only; no lookup, validator or text is
# touched and all canonical outputs still must match the frozen digests.
"$project_python" -B - "$stage/tool/stage-private-locale-preview.py" <<'PYTHON'
from pathlib import Path
import sys

path = Path(sys.argv[1])
source = path.read_bytes()
targets = (
    b'(lib / "official_function_guide.dart").write_text(new_renderer',
    b'(lib / "official_page.dart").write_text(new_browse',
    b'(lib / "main.dart").write_text(new_main',
    b'(root / "pubspec.yaml").write_text(new_pubspec',
)
for target in targets:
    previous = target + b', encoding="utf-8")'
    assert source.count(previous) == 1, "staged text write anchor changed"
    source = source.replace(previous, target + b', encoding="utf-8", newline="\\n")')
path.write_bytes(source)
PYTHON
run_projection 'canonical private source checks with explicit LF output' "$project_python" "$stage/tool/stage-private-locale-preview.py" \
  --private-provisional "$stage" "$work/deliver" "$work/practice" "$work/out"
# Replay only the audited generated changes over the exact product export.
cp -a -- "$work/ordinary/." "$work/replay/"
for relative in pubspec.yaml lib/main.dart lib/official_page.dart lib/official_function_guide.dart; do
    if ! git -c core.autocrlf=false merge-file -p "$work/ordinary/$relative" "$work/app/$relative" "$stage/$relative" > "$work/replay/$relative"; then
        printf 'Exact canonical replay conflicted at %s; no rewritten source admitted.\n' "$relative" >&2
        exit 1
    fi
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
git -C "$work/auditgit" show "$audit:tool/audit_locale_surfaces.py" >"$work/ordinary/tool/app-locale-audit.py"
inventory_sha=$("$host_python" "$work/ordinary/tool/app-locale-audit.py" inventory | jq -er .inventory_sha256)
# Freeze the existing renderer's private notes against the exact runtime range.
# Do not reuse the Linux plan or let the bundler replace these reviewed bytes.
"$host_python" -X utf8 "$work/ordinary/packaging/render-github-prerelease-notes.py" \
  --repo "$work/appgit" --previous "$true_main" --source "$runtime" \
  --version "$version" --bundled --private --output "$work/replay/CHANGELOG.md"
# This inventory reports exact source, not installed acceptance.
"$host_python" -B "$root/packaging/freeze_windows_locale_plan.py" \
  --projection "$work/replay" --plan "$work/packet/locale-plan.json" \
  --runtime "$runtime" --audio "$audio" --inventory-sha256 "$inventory_sha" --version "$version"
