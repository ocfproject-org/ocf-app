#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Held hosted packaging only. Never accepts real signing or provider input.
set -euo pipefail
[[ $# == 2 && $1 =~ ^[0-9a-f]{40}$ && $2 =~ ^(play|armv7|arm64|x64)$ ]]
[[ ${GITHUB_ACTIONS:-} == true && ${GITHUB_EVENT_NAME:-} == pull_request && ${GITHUB_RUN_ATTEMPT:-} == 1 ]]
: "${RUNNER_TEMP:?}" "${ANDROID_HOME:?}" "${FLUTTER_SDK:?}" "${GRADLE_BIN:?}"
source=$1
mode=$2
root=$(git rev-parse --show-toplevel)
cd "$root"
test "$(git rev-parse HEAD)" = "$source"
test -z "$(git status --porcelain --untracked-files=no)"
case "${QA_SPLIT_SELECTION:-}:$mode" in
  android-splits:play|android-splits:armv7|android-splits:arm64|android-splits:x64|android-splits-play-arm64:play|android-splits-play-arm64:arm64|android-splits-play-only:play) ;;
  *) echo 'Held: invalid fixed Android split mode selection' >&2; exit 2 ;;
esac
python3 packaging/route-guided-native-proof.py --expect-platform "$QA_SPLIT_SELECTION" --expect-split-mode "$mode" --check-split-phase-proof build
# This rehearsal may not run from an activated release source.
python3 - <<'PY'
import json
from pathlib import Path
assert json.loads(Path('packaging/guided-android-release-policy.json').read_bytes())=={'schema':1,'activation':'held','qualification':None}
assert json.loads(Path('packaging/android-release-abi-policy.json').read_bytes())=={'schema':1,'activation':'held','qualification':{}}
PY
unset OCF_ANDROID_SIGNING_DIR OCF_ANDROID_DIRECT_GITHUB_INSTALL
umask 077
work="$RUNNER_TEMP/guided-artifacts"
evidence="$RUNNER_TEMP/guided-evidence"
mkdir "$work"
mkdir "$work/source"
stage="$work/renderer"
git archive "$source" | tar -xf - -C "$work/source"
export SOURCE_DATE_EPOCH=$(git show -s --format=%ct "$source")
cmp -- "$root/CHANGELOG.md" "$work/source/CHANGELOG.md"
test "$(sha256sum "$work/source/CHANGELOG.md" | cut -d' ' -f1)" = "$(git show "$source:CHANGELOG.md" | sha256sum | cut -d' ' -f1)"
version=0.1.0-alpha.990022
ordinal=990022
manifest="$work/manifest.xml"
locale="$work/no-locale"
if [[ $mode == play ]]; then
  : "${BUNDLETOOL_JAR:?}"
  printf 'a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29  %s\n' "$BUNDLETOOL_JAR" | sha256sum --check --status
  test "$(java -jar "$BUNDLETOOL_JAR" version)" = 1.18.3
  bash "$work/source/packaging/stage-android-projectm.sh" "$stage" armv7-arm64-x64 --fetch --measured-regular
  locale="$work/locale"
  bash packaging/stage-regular-locale-payload.sh "$source" play "$version" "$ordinal" "$locale"
  OCF_ANDROID_UNSIGNED_VERSION_NAME="$version" OCF_ANDROID_UNSIGNED_VERSION_CODE="$ordinal" \
    bash "$work/source/packaging/rehearse-play-aab.sh" "$work/source" --guided-qualification --include-armv7 \
      --experimental-visualizer-stage "$stage" --regular-locale-payload "$locale" --source-revision "$source"
  artifact="$work/source/build/app/outputs/bundle/release/app-release.aab"
  java -jar "$BUNDLETOOL_JAR" dump manifest "--bundle=$artifact" > "$manifest"
else
  bash "$work/source/packaging/stage-android-projectm.sh" "$stage" "$mode" --fetch --measured-regular
  bash "$work/source/packaging/build-android-eyes-open-preview.sh" "$work/source" "$stage" "$version" "$ordinal" "$mode" \
    --guided-qualification --experimental-visual-sources
  artifact="$work/source/build/app/outputs/flutter-apk/app-release.apk"
  "$ANDROID_HOME/cmdline-tools/latest/bin/apkanalyzer" manifest print "$artifact" > "$manifest"
fi
python3 packaging/guided-android-split-qa-receipt.py package "$source" "$mode" "$evidence" "$artifact" "$manifest" "$stage" "$locale" "$work/source"
if [[ $mode == play ]]; then
  digest=$(sha256sum "$artifact" | cut -d' ' -f1)
  # The existing verifier generates every device set with a fresh QA-only key,
  # validates each, rejects API23, and deletes its temporary signed APKs.
  bash "$work/source/packaging/check-play-bundle-splits.sh" "$artifact" "$ordinal" "$digest" --include-armv7 | tee "$work/static-splits.log"
  python3 packaging/guided-android-split-qa-receipt.py splits "$source" "$mode" "$evidence" "$artifact" "$work/static-splits.log"
fi
