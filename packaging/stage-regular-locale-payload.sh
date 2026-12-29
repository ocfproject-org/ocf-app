#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Reproduce exact reviewed public locale data for one ordinary Android or desktop build.
set -euo pipefail
umask 077
[[ $# == 5 && $1 =~ ^[0-9a-f]{40}$ && $4 =~ ^[1-9][0-9]{0,8}$ ]] || {
  echo "Usage: $0 EXACT_SOURCE github-preview|play|fdroid|github-linux-deb|github-windows-preview|apple-ios-production|apple-macos-production VERSION_NAME VERSION_CODE NEW_OUTPUT_DIR" >&2
  exit 2
}
source_sha=$1 channel=$2 version=$3 code=$4
case "$channel" in github-preview|play|fdroid|github-linux-deb|github-windows-preview|apple-ios-production|apple-macos-production) ;; *) exit 2 ;; esac
python_bin=${OCF_LOCALE_PYTHON:-python3}
output_arg=$5
scratch_parent=${RUNNER_TEMP:-/tmp}
if command -v cygpath >/dev/null 2>&1; then
  output_arg=$(cygpath -u "$output_arg")
  scratch_parent=$(cygpath -u "$scratch_parent")
  if [[ "$python_bin" == *:* ]]; then python_bin=$(cygpath -u "$python_bin"); fi
fi
root=$(git rev-parse --show-toplevel)
[[ $(git -C "$root" rev-parse HEAD) == "$source_sha" ]]
git -C "$root" diff --quiet; git -C "$root" diff --cached --quiet
test -z "$(git -C "$root" ls-files --others --exclude-standard)"
output_parent=$(realpath -e -- "$(dirname -- "$output_arg")")
output="$output_parent/$(basename -- "$5")"
[[ ! -e "$output" && ! -L "$output" && "$output" != "$root" && "$output" != "$root/"* ]]
# Reject an invalid channel/version/code before fetching any inputs.
PYTHONDONTWRITEBYTECODE=1 "$python_bin" - "$root" "$channel" "$source_sha" "$version" "$code" <<'PY'
from pathlib import Path
import runpy, sys
root, channel, revision, version, code = sys.argv[1:]
gate = runpy.run_path(str(Path(root) / "packaging/regular-locale-payload.py"))
gate["receipt"](gate["load_pins"](), channel, revision, version, int(code))
PY
scratch=$(mktemp -d "$scratch_parent/ocf-regular-locale.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
export PYTHONDONTWRITEBYTECODE=1 FLUTTER_SUPPRESS_ANALYTICS=true GIT_LFS_SKIP_SMUDGE=1 GIT_NO_REPLACE_OBJECTS=1
mkdir "$scratch"/{app,source,deliver,out,practice,projection,browse}
readarray -t pins < <("$python_bin" - "$root" <<'PY'
import json, pathlib, re, sys
p = json.loads((pathlib.Path(sys.argv[1]) / "packaging/regular-locale-pins.json").read_bytes())["provenance"]
for key in ("app_draft", "app_canonical", "core", "affirmations_audio", "historical_audio", "core_fr", "core_zh_hans", "audio_zh_hans"):
    sha = p[key]
    assert re.fullmatch(r"[0-9a-f]{40}", sha)
    # Native Windows Python text streams use CRLF; Bash readarray needs LF.
    sys.stdout.buffer.write((sha + "\n").encode("ascii"))
PY
)
[[ ${#pins[@]} == 8 ]]
# Fetch detached public commits only; no private repository, credential or mutable branch.
fetch_public() {
  local repo=$1 sha=$2 dest=$3
  git init -q "$dest"
  git -C "$dest" config core.autocrlf false
  git -C "$dest" -c credential.helper= -c core.askPass= -c http.extraHeader= fetch --no-tags --depth=1 "https://github.com/ocfproject-org/$repo.git" "$sha"
  [[ $(git -C "$dest" rev-parse FETCH_HEAD) == "$sha" ]]
}
export GIT_TERMINAL_PROMPT=0
fetch_public ocf-app "${pins[0]}" "$scratch/draftgit"
fetch_public ocf-app "${pins[1]}" "$scratch/canonicalgit"
fetch_public open-consciousness-functions "${pins[2]}" "$scratch/coregit"
fetch_public open-consciousness-functions-audio "${pins[3]}" "$scratch/audiogit"
git -C "$scratch/draftgit" archive "${pins[0]}" tool assets/catalog/preparation-locales-draft | tar -xf - -C "$scratch/projection"
git -C "$scratch/canonicalgit" archive "${pins[1]}" assets/personal/en-US.json assets/practice/affirmations.json assets/practice/morning-cues.json tool/project-personal-draft.py | tar -xf - -C "$scratch/app"
# The Browse projector verifies exact clean Core Git identity itself. Use
# one disposable detached worktree instead of an additional source archive;
# the same source tree serves all ordinary text projections below.
git -C "$scratch/coregit" worktree add --quiet --detach "$scratch/core" "${pins[2]}"
git -C "$root" -c core.autocrlf=false -c core.eol=lf archive "$source_sha" | tar -xf - -C "$scratch/source"
proj="$scratch/projection/tool"
cp "$scratch/app/assets/practice/morning-cues.json" "$scratch/morning-cues.json"
export PYTHONPATH="$scratch/core/scripts"
# Reproject every ordered Browse command from the same exact Core source
# before accepting the reviewed, app-owned bytes. The original producer
# name is retained only at its pinned source revision; no private build.
"$python_bin" "$proj/project-private-browse-cues.py" "$scratch/core" \
  "$scratch/source/assets/catalog/function-guides.json" "$scratch/browse"
# The pinned Browse producer writes text using the platform's default newline.
# Canonicalize only those generated JSON file line endings, then require the
# original reviewed byte hashes below. Do not alter cue text or guide identity.
"$python_bin" - "$scratch/browse" <<'PYTHON'
from pathlib import Path
import sys
root = Path(sys.argv[1])
for locale in ("es", "pt-BR"):
    path = root / f"browse-cues-{locale}.json"
    raw = path.read_bytes()
    path.write_bytes(raw.replace(b"\r\n", b"\n"))
PYTHON
"$python_bin" "$proj/project-private-personal-receipts.py" "$scratch"
"$python_bin" "$proj/project-private-morning-receipts.py" "$scratch"
"$python_bin" "$proj/project-private-preparation-receipts.py"
git -C "$scratch/audiogit" show "${pins[3]}:site/assets/js/affirmations-data.js" > "$scratch/affirmations.js"
inputs="$scratch/inputs"
mkdir -p "$inputs/assets/"{personal/provisional,practice,catalog/function-locales-draft,catalog/preparation-locales-draft}
for locale in es pt-BR; do
  git -C "$scratch/audiogit" show "${pins[3]}:docs/localization/affirmations-drafts/$locale.json" > "$scratch/affirmations.json"
  node "$proj/pack_practice_affirmations_locale.cjs" "$scratch/affirmations.js" "$scratch/app/assets/practice/affirmations.json" "$scratch/affirmations.json" "$locale" "$inputs/assets/practice/affirmations-$locale.json"
  cp "$scratch/deliver/$locale.json" "$inputs/assets/personal/provisional/$locale.json"
  cp "$scratch/out/morning-cues-$locale.json" "$inputs/assets/practice/morning-cues-$locale.json"
  cp "$scratch/projection/assets/catalog/preparation-locales-draft/$locale.json" "$inputs/assets/catalog/preparation-locales-draft/$locale.json"
  cmp "$scratch/source/localization/browse-cue-drafts/browse-cues-$locale.json" \
    "$scratch/browse/browse-cues-$locale.json"
  cp "$scratch/browse/browse-cues-$locale.json" "$inputs/assets/catalog/function-locales-draft/"
  for prefix in '' cue-prose- guide-supplement-; do
    cp "$scratch/source/assets/catalog/function-locales-draft/$prefix$locale.json" "$inputs/assets/catalog/function-locales-draft/"
  done
done
fetch_public open-consciousness-functions-audio "${pins[4]}" "$scratch/historygit"
git -C "$scratch/historygit" show "${pins[4]}:docs/localization/historical-human-plus-cues.json" > "$inputs/assets/practice/historical-morning-cues.json"
# Reproduce French text from its own exact public Core revision. The prior
# English, Spanish and Portuguese producer inputs remain unchanged.
fetch_public open-consciousness-functions "${pins[5]}" "$scratch/corefrgit"
mkdir "$scratch/french" "$scratch/french/deliver"
git -C "$scratch/corefrgit" worktree add --quiet --detach "$scratch/french/core" "${pins[5]}"
cp -R "$scratch/app" "$scratch/french/app"
frproject="$scratch/source/localization/french-regular-payload/projectors"
"$python_bin" "$frproject/verify-source.py" "$scratch/source" "$scratch/french/core" \
  "$scratch/affirmations.js" "$scratch/app/assets/practice/affirmations.json" "$scratch/french/affirmations-fr.json"
PYTHONPATH="$scratch/french/core/scripts" "$python_bin" "$frproject/project-personal.py" "$scratch/french"
PYTHONPATH="$scratch/french/core/scripts" "$python_bin" "$frproject/project-preparation.py" \
  --write --output-dir "$scratch/french/preparation"
cmp "$scratch/french/deliver/fr.json" "$scratch/source/localization/french-regular-payload/personal-fr.json"
cmp "$scratch/french/preparation/fr.json" "$scratch/source/assets/catalog/preparation-locales-draft/fr.json"
cmp "$scratch/french/affirmations-fr.json" "$scratch/source/localization/french-regular-payload/affirmations-fr.json"
for pair in 'personal-fr.json:personal/provisional/fr.json' 'affirmations-fr.json:practice/affirmations-fr.json' 'morning-cues-fr.json:practice/morning-cues-fr.json'; do
  cp "$scratch/source/localization/french-regular-payload/${pair%%:*}" "$inputs/assets/${pair#*:}"
done
cp "$scratch/source/assets/catalog/preparation-locales-draft/fr.json" "$inputs/assets/catalog/preparation-locales-draft/fr.json"
cp "$scratch/source/localization/browse-cue-drafts/browse-cues-fr.json" "$inputs/assets/catalog/function-locales-draft/"
for prefix in '' cue-prose- guide-supplement-; do
  cp "$scratch/source/assets/catalog/function-locales-draft/${prefix}fr.json" "$inputs/assets/catalog/function-locales-draft/"
done
# Retain original historical identity and all prior reading/translation content.
"$python_bin" - "$inputs/assets/practice/historical-morning-cues.json" "$scratch/source/localization/historical-morning-cues.json" <<'PY'
import json, pathlib, sys
old = json.loads(pathlib.Path(sys.argv[1]).read_bytes())
new = json.loads(pathlib.Path(sys.argv[2]).read_bytes())
assert set(old) == set(new)
assert set(old['rows']) == set(new['rows']) and len(old['rows']) == 65
assert {k:v for k,v in new['conventions'].items() if k != 'fr'} == old['conventions']
for key, row in new['rows'].items():
    assert set(row) == {'es', 'pt-BR', 'fr'} and {k:v for k,v in row.items() if k != 'fr'} == old['rows'][key]
    assert row['fr']['cue'].startswith('Active : ')
assert all(new[k] == v for k,v in old.items() if k not in ('rows','conventions'))
PY
cp "$scratch/source/localization/historical-morning-cues.json" "$inputs/assets/practice/historical-morning-cues.json"
# Actual merged Chinese Core and Audio source, separate from prior locale inputs.
fetch_public open-consciousness-functions "${pins[6]}" "$scratch/corezhgit"
fetch_public open-consciousness-functions-audio "${pins[7]}" "$scratch/audiozhgit"
git -C "$scratch/corezhgit" worktree add --quiet --detach "$scratch/corezh" "${pins[6]}"
"$python_bin" "$scratch/source/localization/zh-hans-regular-payload/projectors/verify-and-project.py" \
  "$scratch/source" "$scratch/corezh" "$scratch/audiozhgit" "$inputs" "$scratch/zh-outputs"
cp -R "$scratch/zh-outputs/assets/." "$inputs/assets/"
work="$scratch/source"
gate="$work/packaging/regular-locale-payload.py"
"$python_bin" "$gate" --channel "$channel" --app-revision "$source_sha" \
    --version-name "$version" --version-code "$code" stage \
    --app-root "$work" --source-root "$inputs" --output "$output"
printf 'Verified pinned ordinary %s locale payload for %s (%s) at %s.\n' "$channel" "$version" "$code" "$source_sha"
