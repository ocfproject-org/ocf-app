#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Build a test package and evidence in the caller's private, disposable staging area.
set -euo pipefail
[[ $# == 4 ]] || { echo 'usage: rehearse-linux-prerelease.sh PREVIOUS_SHA SOURCE_SHA SHIPPED_ALPHA_FLOOR STAGING_DIR' >&2; exit 2; }
previous=$1 source=$2 floor=$3
[[ "$previous" =~ ^[0-9a-f]{40}$ && "$source" =~ ^[0-9a-f]{40}$ ]]
[[ "$floor" =~ ^[1-9][0-9]{0,8}$ ]] && (( floor >= 120 ))
out=$(realpath -e -- "$4")
[[ -d "$out" && -z "$(find "$out" -mindepth 1 -maxdepth 1 -print -quit)" ]]
cd "$(dirname "$0")/.."
test "$(git rev-parse HEAD)" = "$source"
git diff --exit-code; git diff --cached --exit-code
test -z "$(git ls-files --others --exclude-standard)"
export GIT_NO_REPLACE_OBJECTS=1
export SOURCE_DATE_EPOCH=$(git show -s --format=%ct "$source")
python3 - "$out/tags.json" <<'PY'
from pathlib import Path
import json
import re
import subprocess
import sys

tags = subprocess.check_output(
    ["git", "for-each-ref", "--format=%(refname:short)", "refs/tags/"],
    text=True,
).splitlines()
rows = []
for tag in tags:
    if re.fullmatch(r"v0\.1\.0-alpha\.[1-9][0-9]*", tag):
        sha = subprocess.check_output(["git", "rev-parse", "--verify", f"refs/tags/{tag}^{{commit}}"],
                                      text=True).strip()
        rows.append([tag, sha])
Path(sys.argv[1]).write_text(json.dumps(rows), encoding="utf-8")
PY
python3 packaging/plan-github-prerelease.py --train 0.1.0 --floor "$floor" \
    --source "$source" --tags-json "$out/tags.json" > "$out/plan.json"
version=$(python3 - "$out/plan.json" <<'PY'
import json
import sys
with open(sys.argv[1], encoding="utf-8") as handle:
    print(json.load(handle)["version"])
PY
)
[[ "$version" =~ ^0\.1\.0-alpha\.([1-9][0-9]*)$ ]]
linux_build=${BASH_REMATCH[1]}
python3 packaging/render-github-prerelease-notes.py --previous "$previous" \
    --source "$source" --version "$version" > "$out/release-notes.md"
python3 packaging/render-github-prerelease-notes.py --previous "$previous" \
    --source "$source" --version "$version" --bundled > "$out/bundled-changelog.md"
package="ocf-preview_${version}_linux_amd64.deb"
if [[ "${OCF_ORDINARY_DESKTOP_LOCALES:-0}" == 1 ]]; then
    [[ "${OCF_BUNDLED_SHA256:-}" =~ ^[a-f0-9]{64}$ ]]
    python3 packaging/with-ordinary-desktop-source.py --repo "$PWD" --scratch "$out" \
        --source "$source" --channel github-linux-deb --version "$version" --build "$linux_build" \
        --notes "$out/bundled-changelog.md" --notes-sha "$OCF_BUNDLED_SHA256" -- \
        bash packaging/build-linux-preview.sh "$out/$package" --staged-locale-source
else
    [[ "${OCF_ORDINARY_DESKTOP_LOCALES:-0}" == 0 ]]
    (
        # This checkout has been verified clean. Keep the overlay local to the build,
        # and restore the committed history even if Flutter fails.
        original=$(mktemp "$out/.original-changelog.XXXXXX")
        cp -p -- CHANGELOG.md "$original"
        trap 'mv -f -- "$original" CHANGELOG.md' EXIT
        trap 'exit 130' INT
        trap 'exit 143' TERM
        cp -- "$out/bundled-changelog.md" CHANGELOG.md
        OCF_LINUX_PREVIEW_VERSION="$version+$linux_build" \
            bash packaging/build-linux-preview.sh "$out/$package"
    )
fi
dpkg-deb --fsys-tarfile "$out/$package" | tar -xOf - \
    ./usr/lib/ocf-preview/data/flutter_assets/CHANGELOG.md | cmp - "$out/bundled-changelog.md"
expected=$(printf '%s~%s-1' "${version%%-*}" "${version#*-}")
test "$(dpkg-deb --field "$out/$package" Package)" = ocf-preview
test "$(dpkg-deb --field "$out/$package" Version)" = "$expected"
test "$(dpkg-deb --field "$out/$package" Architecture)" = amd64
(cd "$out"; sha256sum "$package") > "$out/SHA256SUMS.txt"
git diff --exit-code; git diff --cached --exit-code
printf 'Linux candidate metadata verified: %s %s amd64\n' "$source" "$expected"
