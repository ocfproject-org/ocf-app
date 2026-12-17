#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Gate only the localized preview; this never changes the English bundle.
set -euo pipefail
root="$(cd -- "$(dirname -- "$0")/.." && pwd)"
if [ "$#" -ne 2 ]; then
  echo "Usage: $0 INPUT_DIR EMPTY_OUTPUT_DIR" >&2
  exit 2
fi
input="$(cd -- "$1" && pwd)"
output="$(cd -- "$2" && pwd)"
[ -z "$(ls -A -- "$output")" ] || exit 2
node "$root/tool/project_practice_affirmations.cjs" "$input/canonical.js" "$output/english.json"
cmp "$root/assets/practice/affirmations.json" "$output/english.json"
for locale in es pt-BR; do
  node "$root/tool/pack_practice_affirmations_locale.cjs" \
    "$input/canonical.js" "$output/english.json" "$input/$locale.json" "$locale" \
    "$output/packed-$locale.json"
  if node "$root/tool/pack_practice_affirmations_locale.cjs" \
    "$input/canonical.js" "$output/english.json" "$input/stale-$locale.json" "$locale" \
    "$output/stale-$locale.json" > "$output/stale-$locale.log" 2>&1; then
    echo "Pre-correction $locale draft unexpectedly passed." >&2
    exit 1
  fi
  grep -Eq 'do not (match the pinned preview revision|share the same canonical source snapshot)' "$output/stale-$locale.log"
  [ ! -e "$output/stale-$locale.json" ]
  echo "Verified corrected $locale input; rejected its real pre-correction draft."
done
