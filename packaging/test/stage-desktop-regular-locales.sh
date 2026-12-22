#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Reproduce exact reviewed desktop payloads in disposable scratch.
set -euo pipefail
umask 077
[[ $# == 2 && $1 =~ ^[0-9a-f]{40}$ ]] || exit 2
source_sha=$1
out=$2
[[ ! -e $out ]]
mkdir -p "$out"
out=$(realpath "$out")
root=$(git rev-parse --show-toplevel)
git -C "$root" cat-file -e "$source_sha^{commit}"
scratch=$(mktemp -d "${RUNNER_TEMP:-/tmp}/ocf-regular-locale.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
export PYTHONDONTWRITEBYTECODE=1 FLUTTER_SUPPRESS_ANALYTICS=true GIT_LFS_SKIP_SMUDGE=1
mkdir "$scratch"/{app,core,source,deliver,out,practice,projection,empty-signing}
readarray -t pins < <(python3 - "$root" <<'PY'
import json, pathlib, re, sys
p = json.loads((pathlib.Path(sys.argv[1]) / "packaging/regular-locale-pins.json").read_bytes())["provenance"]
for key in ("app_draft", "app_canonical", "core", "affirmations_audio", "historical_audio"):
    sha = p[key]
    assert re.fullmatch(r"[0-9a-f]{40}", sha)
    print(sha)
PY
)
[[ ${#pins[@]} == 5 ]]
# Fetch detached public commits only; no private repository, credential or mutable branch.
fetch_public() {
  local repo=$1 sha=$2 dest=$3
  git init -q "$dest"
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
git -C "$scratch/coregit" archive "${pins[2]}" | tar -xf - -C "$scratch/core"
git -C "$root" archive "$source_sha" | tar -xf - -C "$scratch/source"
proj="$scratch/projection/tool"
cp "$scratch/app/assets/practice/morning-cues.json" "$scratch/morning-cues.json"
export PYTHONPATH="$scratch/core/scripts"
python3 "$proj/project-private-personal-receipts.py" "$scratch"
python3 "$proj/project-private-morning-receipts.py" "$scratch"
python3 "$proj/project-private-preparation-receipts.py"
git -C "$scratch/audiogit" show "${pins[3]}:site/assets/js/affirmations-data.js" > "$scratch/affirmations.js"
inputs="$scratch/inputs"
mkdir -p "$inputs/assets/"{personal/provisional,practice,catalog/function-locales-draft,catalog/preparation-locales-draft}
for locale in es pt-BR; do
  git -C "$scratch/audiogit" show "${pins[3]}:docs/localization/affirmations-drafts/$locale.json" > "$scratch/affirmations.json"
  node "$proj/pack_practice_affirmations_locale.cjs" "$scratch/affirmations.js" "$scratch/app/assets/practice/affirmations.json" "$scratch/affirmations.json" "$locale" "$inputs/assets/practice/affirmations-$locale.json"
  cp "$scratch/deliver/$locale.json" "$inputs/assets/personal/provisional/$locale.json"
  cp "$scratch/out/morning-cues-$locale.json" "$inputs/assets/practice/morning-cues-$locale.json"
  cp "$scratch/projection/assets/catalog/preparation-locales-draft/$locale.json" "$inputs/assets/catalog/preparation-locales-draft/$locale.json"
  cp "$scratch/source/localization/browse-cue-drafts/browse-cues-$locale.json" "$inputs/assets/catalog/function-locales-draft/"
  for prefix in '' cue-prose- guide-supplement-; do
    cp "$scratch/source/assets/catalog/function-locales-draft/$prefix$locale.json" "$inputs/assets/catalog/function-locales-draft/"
  done
done
fetch_public open-consciousness-functions-audio "${pins[4]}" "$scratch/historygit"
git -C "$scratch/historygit" show "${pins[4]}:docs/localization/historical-human-plus-cues.json" > "$inputs/assets/practice/historical-morning-cues.json"
cmp "$scratch/source/localization/historical-morning-cues.json" "$inputs/assets/practice/historical-morning-cues.json"
work="$scratch/source"
gate="$work/packaging/regular-locale-payload.py"
version=0.1.0-alpha.48003
code=48003
for channel in github-linux-deb github-windows-preview; do
  python3 "$gate" --channel "$channel" --app-revision "$source_sha" --version-name "$version" --version-code "$code" stage --app-root "$work" --source-root "$inputs" --output "$out/$channel"
done
