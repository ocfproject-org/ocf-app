#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Reproduce the reviewed data from public Git sources; build a disposable ordinary Android package.
set -euo pipefail
umask 077
[[ $# == 2 && $1 =~ ^[0-9a-f]{40}$ ]] || { echo "Usage: $0 EXACT_HEAD stage|preview-arm64|preview-x64|play" >&2; exit 2; }
source_sha=$1
mode=$2
case "$mode" in stage|preview-arm64|preview-x64|play) ;; *) exit 2 ;; esac
root=$(git rev-parse --show-toplevel)
[[ $(git -C "$root" rev-parse HEAD) == "$source_sha" && -z $(git -C "$root" status --porcelain) ]]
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
# Project and verify both actual ordinary channels before selecting a package.
version=0.1.0-alpha.990022
for channel in github-preview play; do
  code=992022
  [[ $channel != play ]] || code=990022
  python3 "$gate" --channel "$channel" --app-revision "$source_sha" --version-name "$version" --version-code "$code" stage --app-root "$work" --source-root "$inputs" --output "$scratch/$channel"
done
echo 'Both exact 17-asset payloads, 5 English resources and channel-bound receipts verified.'
if [[ $mode == stage ]]; then exit 0; fi
: "${FLUTTER_SDK:?Pinned Flutter SDK required}"
: "${ANDROID_HOME:?Android SDK required}"
: "${GRADLE_BIN:?Pinned Gradle required}"
[[ $(git -C "$FLUTTER_SDK" rev-parse HEAD) == ae9b586f34a8443573f82ef57c3bf914a908cbf7 ]]
[[ $("$GRADLE_BIN" --version) == *'Gradle 9.5.0'* ]]
channel=github-preview
code=992022
case "$mode" in
  preview-arm64) abi=arm64; platform=android-arm64 ;;
  preview-x64) abi=x64; platform=android-x64 ;;
  play) channel=play; code=990022; platform=android-arm64,android-x64 ;;
esac
python3 "$work/packaging/register-regular-locale-payload.py" "$work" "$scratch/$channel"
export OCF_REGULAR_LOCALE_FIXTURES="$scratch/$channel"
export OCF_ANDROID_SIGNING_DIR="$scratch/empty-signing"
unset OCF_LABS_NATIVE_LIBS OCF_PROJECTM_NOTICES OCF_ANDROID_DIRECT_GITHUB_INSTALL
export SOURCE_DATE_EPOCH=$(git -C "$root" show -s --format=%ct "$source_sha")
cd "$work"
lock=$(sha256sum pubspec.lock)
"$FLUTTER_SDK/bin/flutter" pub get --enforce-lockfile
[[ $(sha256sum pubspec.lock) == "$lock" ]]
"$FLUTTER_SDK/bin/flutter" test --no-pub --reporter expanded test/regular_locale_admission_test.dart
printf 'flutter.sdk=%s\nsdk.dir=%s\nflutter.buildMode=release\nflutter.versionName=%s\nflutter.versionCode=%s\n' "$FLUTTER_SDK" "$ANDROID_HOME" "$version" "$code" > android/local.properties
digest=$(sha256sum "$scratch/$channel/assets/locale-package/receipt.json" | cut -d' ' -f1)
encode() { printf '%s' "$1" | base64 -w0; }
defines=$(encode OCF_REGULAR_LOCALE_PAYLOAD=true)
flags=()
if [[ $channel == github-preview ]]; then
  bash "$work/packaging/stage-android-projectm.sh" "$scratch/renderer" "$abi" --fetch
  (cd "$scratch/renderer" && sha256sum --strict -c SHA256SUMS.txt)
  export OCF_LABS_NATIVE_LIBS="$scratch/renderer/libs" OCF_PROJECTM_NOTICES="$scratch/renderer/assets"
  defines+=",$(encode OCF_MAIN_PROJECTM_ANDROID=true),$(encode OCF_LABS_ORIGINAL_MOTION=true)"
  flags=(-Pocf-preview-unsigned=true -Pocf-main-projectm=true -Pocf-github-preview-installer=true)
  task=:app:assembleRelease
else
  defines+=",$(encode OCF_STORE_BUILD=true)"
  flags=(-Pocf-store-unsigned=true)
  # Stop before AGP's signReleaseBundle finalization task.
  task=:app:packageReleaseBundle
fi
gradle=("$GRADLE_BIN" --no-daemon --no-build-cache --console=plain "${flags[@]}" -Pdisable-abi-filtering=true "-Ptarget-platform=$platform" "-Pdart-defines=$defines" "-Pocf-regular-locale-channel=$channel" "-Pocf-regular-locale-receipt-sha256=$digest" "-Pocf-regular-locale-app-revision=$source_sha" "$task")
cd android
"${gradle[@]}" --dry-run > "$scratch/tasks"
python3 "$work/packaging/check-regular-gradle-plan.py" "$channel" "$scratch/tasks"
bash "$work/packaging/retry-gradle-maven-429.sh" "${gradle[@]}"
cd "$work"
# Gradle also generates dependency BuildConfig.java files. Select only our
# actual application namespace, and make missing/ambiguous evidence explicit.
mapfile -t configs < <(find build/app -type f -name BuildConfig.java -exec grep -lFx 'package org.ocfproject.ocf.preview;' {} +)
if [[ ${#configs[@]} != 1 ]]; then
  printf 'Expected one generated app BuildConfig, found %s\n' "${#configs[@]}" >&2
  find build/app -type f -name BuildConfig.java >&2
  exit 1
fi
config=${configs[0]}
for marker in "OCF_REGULAR_LOCALE_CHANNEL = \"$channel\";" \
  "OCF_REGULAR_LOCALE_RECEIPT_SHA256 = \"$digest\";" \
  "OCF_REGULAR_LOCALE_APP_REVISION = \"$source_sha\";"; do
  if ! grep -F "$marker" "$config"; then
    printf 'Missing expected marker in %s: %s\n' "$config" "$marker" >&2
    grep -F 'OCF_REGULAR_LOCALE_' "$config" >&2 || true
    exit 1
  fi
done
if [[ $channel == github-preview ]]; then
  archive=build/app/outputs/flutter-apk/app-release.apk
  format=apk
  bash packaging/check-android-eyes-open-apk.sh "$archive" "$scratch/renderer" "$version" "$code" "$abi" github-preview
else
  mapfile -t bundles < <(find build/app -type f -name '*.aab' -print)
  if [[ ${#bundles[@]} != 1 || ${bundles[0]-} != build/app/intermediates/intermediary_bundle/release/* ]]; then
    printf 'Expected exclusively the unsigned intermediary Play bundle, found:\n%s\n' "${bundles[@]}" >&2
    exit 1
  fi
  archive=${bundles[0]}
  printf 'Validating pre-finalization Play-format archive: %s\n' "$archive"
  format=aab
  python3 packaging/check-regular-play-archive.py "$archive"
  # Inspect the actual packaged AAB manifest using the existing build dependency.
  bundletool_cp=$(find "${GRADLE_USER_HOME:-$HOME/.gradle}/caches/modules-2/files-2.1" -type f -name "*.jar" -print | sort | paste -sd: -)
  java -cp "$bundletool_cp" com.android.tools.build.bundletool.BundleToolMain dump manifest "--bundle=$archive" > "$scratch/play-manifest.xml"
  python3 packaging/check-android-installer-manifest.py --channel play "$scratch/play-manifest.xml"
  python3 - "$scratch/play-manifest.xml" "$version" "$code" <<'PY'
import sys, xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
a = "{http://schemas.android.com/apk/res/android}"
assert root.get(a + "versionName") == sys.argv[2]
assert root.get(a + "versionCode") == sys.argv[3]
PY
fi
python3 "$gate" --channel "$channel" --app-revision "$source_sha" --version-name "$version" --version-code "$code" verify --archive-format "$format" "$archive"
echo 'Unsigned package and embedded locale bytes verified; final signed/installed runtime not claimed. Temporary package will be deleted.'
