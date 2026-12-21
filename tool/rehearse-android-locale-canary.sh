#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Exact source, compile or unsigned ARM64 rehearsal. Never sign, install or upload.
set -euo pipefail
umask 077
export TMPDIR=/tmp FLUTTER_SUPPRESS_ANALYTICS=true PYTHONDONTWRITEBYTECODE=1
mode=${8-}
if [[ $mode == --release-input ]]; then
  [[ $# == 13 && $9 == /* && ${11} == /* && ! -e ${11} && ! -L ${11} && ${12} == /* ]]
  release_notes="$9" release_digest="${10}" release_output="${11}"
  mode=--unsigned-arm64
  locale_notes="${12}" locale_notes_digest="${13}"
  set -- "${@:1:7}" "$mode"
fi
if [[ $# != 7 && $# != 8 ]] || [[ $# == 8 && $mode != --compile && $mode != --unsigned-arm64 ]]; then
  echo "Usage: $0 EXACT_APP_HEAD CORE_GIT AUDIO_GIT VERIFIED_WEBSITE_SHA es|pt-BR|es,pt-BR 0.1.0-alpha.N PUBLIC_PREVIEW_CODE [--compile|--unsigned-arm64|--release-input FROZEN_CHANGELOG SHA256 NEW_ABSOLUTE_OUTPUT LOCALIZED_NOTES_RECEIPT RECEIPT_SHA256]" >&2
  exit 2
fi
here="$(cd -- "$(dirname -- "$0")" && pwd -P)"
root="$(git -C "$here" rev-parse --show-toplevel)"
app="$1"
core="$(realpath -e -- "$2")"
audio="$(realpath -e -- "$3")"
site="$4" locale="$5" version="$6" public_version="$7"
python="${OCF_PYTHON:-python3}"
node="${OCF_NODE:-node}"
[[ $app =~ ^[0-9a-f]{40}$ && $site =~ ^[0-9a-f]{40}$ ]]
[[ $locale == es || $locale == pt-BR || $locale == es,pt-BR ]]
[[ $mode != --unsigned-arm64 || $locale == es,pt-BR ]]
[[ $version =~ ^0\.1\.0-alpha\.[1-9][0-9]{0,8}$ && $public_version =~ ^[1-9][0-9]{0,9}$ ]]
version_code=$((2000 + 10#${version##*.}))
[[ $version_code -gt $public_version && $version_code -le 2100000000 ]]
[[ "$(git -C "$root" rev-parse HEAD)" == "$app" && -z "$(git -C "$root" status --porcelain)" ]]
readarray -t pins < <("$python" - "$here" <<'PY'
import json, pathlib, re, sys
source = pathlib.Path(sys.argv[1])
app = json.loads((source / "private-locale-registry.json").read_bytes())
audio = json.loads((source / "practice_affirmation_preview_pin.json").read_bytes())
for sha in app["app_revision"], app["core_revision"], audio["revision"]:
    if not re.fullmatch("[0-9a-f]{40}", sha):
        raise ValueError("expected an exact source pin")
    print(sha)
PY
)
[[ ${#pins[@]} == 3 ]]
git -C "$root" cat-file -e "${pins[0]}^{commit}"
git -C "$core" cat-file -e "${pins[1]}^{commit}"
git -C "$audio" cat-file -e "${pins[2]}^{commit}"

scratch="$(mktemp -d /tmp/ocf-canary-verify.XXXXXXXX)"
stage=""
cleanup() {
  if [[ -n $stage ]]; then rm -rf -- "$stage"; fi
  rm -rf -- "$scratch"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
stage="$(mktemp -d /tmp/ocf-private-locale.XXXXXXXX)"
mkdir "$scratch"/{app,core,deliver,out,practice,empty-signing}
git -C "$root" archive "${pins[0]}" | tar -x -C "$scratch/app"
GIT_LFS_SKIP_SMUDGE=1 git -C "$core" archive "${pins[1]}" | tar -x -C "$scratch/core"
cp "$scratch/app/assets/practice/morning-cues.json" "$scratch/morning-cues.json"
export PYTHONPATH="$scratch/core/scripts"
"$python" "$here/project-private-personal-receipts.py" "$scratch"
"$python" "$here/project-private-morning-receipts.py" "$scratch"
"$python" "$here/project-private-preparation-receipts.py"
git -C "$audio" show "${pins[2]}:site/assets/js/affirmations-data.js" >"$scratch/affirmations.js"
IFS=, read -r -a tags <<< "$locale"
for tag in "${tags[@]}"; do
  git -C "$audio" show "${pins[2]}:docs/localization/affirmations-drafts/$tag.json" >"$scratch/affirmations.json"
  "$node" "$here/pack_practice_affirmations_locale.cjs" "$scratch/affirmations.js" \
    "$scratch/app/assets/practice/affirmations.json" "$scratch/affirmations.json" "$tag" \
    "$scratch/practice/packed-$tag.json"
done

cp -a "$scratch/app/." "$stage/"
"$python" - "$root" "$locale" "$app" "$site" "$version" "$version_code" >"$scratch/receipt.json" <<'PY'
import json, pathlib, runpy, sys
root, locale, app, site, version, code = sys.argv[1:]
gate = runpy.run_path(str(pathlib.Path(root) / "packaging/check-android-locale-canary.py"))
print(json.dumps(gate["expected_receipt"](locale, app, site, version, int(code)),
                 sort_keys=True, separators=(",", ":")))
PY
"$python" "$here/stage-private-locale-preview.py" --android-canary-receipt "$scratch/receipt.json" \
  "$stage" "$scratch/deliver" "$scratch/practice" "$scratch/out"

# Apply only the audited #270 Local Playback delta to the projected app.
# Refuse context drift instead of replacing the generated entry point.
"$python" - "$here/paired-local-playback.patch.json" > "$scratch/local-playback.patch" <<'PY2'
import json, sys
from pathlib import Path

print("\n".join(json.loads(Path(sys.argv[1]).read_bytes())))
PY2
git -C "$stage" apply --check "$scratch/local-playback.patch"
git -C "$stage" apply "$scratch/local-playback.patch"

# No broad overlay from current HEAD onto the pinned app or Android manifests.
# This allowlist is the complete platform bridge and separately verified
# recorder and Help fixes; ordinary App entry source and catalogs are not copied.
paths=(
  android/app/build.gradle.kts
  android/app/src/main/kotlin/org/ocfproject/ocf/preview/AndroidLocaleCanary.kt
  android/app/src/main/kotlin/org/ocfproject/ocf/preview/MainActivity.kt
  lib/personal_function_page.dart
  lib/shared_voice_setup.dart
  lib/listening_help.dart
)
for path in "${paths[@]}"; do
  git -C "$root" show "$app:$path" >"$stage/$path"
done
"$python" "$root/packaging/stage-android-notification-copy.py" --staging-root "$stage" --copy-source "$root" --locale "$locale"
cmp "$scratch/receipt.json" "$stage/assets/locale-canary/receipt.json"
if [[ -n ${release_output-} ]]; then
  "$python" "$root/packaging/paired_preview_release_input.py" "$version" "$public_version" \
    "$app" "$site" "$release_notes" "$release_digest" "$scratch/verified-changelog"
  install -m 600 "$scratch/verified-changelog" "$stage/CHANGELOG.md"
  "$python" "$root/packaging/stage-paired-release-notes.py" "$version" \
    "$stage/CHANGELOG.md" "$locale_notes" "$locale_notes_digest" \
    "$root/assets/help" "$stage/assets/help"
fi
for path in assets/personal/en-US.json assets/practice/{affirmations,morning-cues}.json \
  assets/catalog/{documentation-index,function-guides}.json pubspec.lock; do
  cmp "$scratch/app/$path" "$stage/$path"
done
"$python" - "$root" "$stage" "$scratch/receipt.json" <<'PY'
import hashlib, json, pathlib, re, runpy, sys
root, stage, receipt = map(pathlib.Path, sys.argv[1:])
gate = runpy.run_path(str(root / "packaging/check-android-locale-canary.py"))
expected = json.loads(receipt.read_bytes())["assets"]
declared = set(re.findall(r"(?m)^    - (assets/[^\r\n]+)$", (stage / "pubspec.yaml").read_text()))
assert {path for path in declared if gate["DRAFT_PATH"].fullmatch(path)} == set(expected) | {gate["RECEIPT"]}
for path, digest in expected.items():
    assert hashlib.sha256((stage / path).read_bytes()).hexdigest() == digest, path
print(f"PASS: exact locale receipt, {len(expected)} assets, five unchanged English catalogs; pinned bridge overlay only")
PY

if [[ -z $mode ]]; then exit 0; fi
: "${FLUTTER_SDK:?Set FLUTTER_SDK to the pinned Flutter checkout}"
: "${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK}"
: "${GRADLE_BIN:?Set GRADLE_BIN to Gradle 9.5.0}"
for path in "$FLUTTER_SDK" "$ANDROID_HOME" "$GRADLE_BIN"; do
  [[ $path == /* && $path != *[$'\r\n\\']* ]]
done
[[ "$(git -C "$FLUTTER_SDK" rev-parse HEAD)" == ae9b586f34a8443573f82ef57c3bf914a908cbf7 ]]
[[ $("$GRADLE_BIN" --version) == *'Gradle 9.5.0'* ]]
# Rehearsals must not see any local Preview signing files.
export OCF_ANDROID_SIGNING_DIR="$scratch/empty-signing"
unset OCF_LABS_NATIVE_LIBS OCF_PROJECTM_NOTICES OCF_ANDROID_DIRECT_GITHUB_INSTALL
export SOURCE_DATE_EPOCH="$(git -C "$root" show -s --format=%ct "$app")"
flutter="$FLUTTER_SDK/bin/flutter"
cd "$stage"
"$flutter" pub get --offline --enforce-lockfile
cmp "$scratch/app/pubspec.lock" pubspec.lock
cp "$here/android_locale_canary_test.dart.in" "$stage/test/android_locale_canary_test.dart"
"$flutter" test --no-pub --reporter expanded test/android_locale_canary_test.dart
printf '%s\n' "flutter.sdk=$FLUTTER_SDK" "sdk.dir=$ANDROID_HOME" "flutter.buildMode=release" \
  "flutter.versionName=$version" "flutter.versionCode=$version_code" > android/local.properties
digest="$(sha256sum "$scratch/receipt.json" | cut -d' ' -f1)"
defines="$(printf '%s' OCF_ANDROID_LOCALE_CANARY=true | base64 -w0)"
gradle=(--offline --no-daemon --no-build-cache --console=plain
        "-Pocf-preview-locale-canary=$locale" "-Pocf-preview-locale-receipt-sha256=$digest")
pattern='^:app:(sign[[:alnum:]]*|validateSigning[[:alnum:]]*|install[[:alnum:]]*)[[:space:]]'
if [[ $mode == --unsigned-arm64 ]]; then
  # The public Preview uses Eyes Open. Do not silently make a smaller
  # package: compile the same pinned renderer from its public source.
  bash "$stage/packaging/stage-android-projectm.sh" "$scratch/renderer" arm64 --fetch
  (cd "$scratch/renderer" && sha256sum --strict -c SHA256SUMS.txt)
  export OCF_LABS_NATIVE_LIBS="$scratch/renderer/libs"
  export OCF_PROJECTM_NOTICES="$scratch/renderer/assets"
  for flag in OCF_MAIN_PROJECTM_ANDROID=true OCF_LABS_ORIGINAL_MOTION=true; do
    defines+=",$(printf '%s' "$flag" | base64 -w0)"
  done
  gradle+=(-Pocf-preview-unsigned=true -Pocf-main-projectm=true -Pdisable-abi-filtering=true
           -Ptarget-platform=android-arm64 "-Pdart-defines=$defines" :app:assembleRelease)
else
  pattern='^:app:(assemble[[:alnum:]]*|bundle[[:alnum:]]*|packageRelease(Bundle)?|sign[[:alnum:]]*|validateSigning[[:alnum:]]*|install[[:alnum:]]*)[[:space:]]'
  gradle+=(-Ptarget-platform=android-x64 "-Pdart-defines=$defines"
           :app:compileFlutterBuildRelease :app:compileReleaseKotlin :app:compileReleaseJavaWithJavac)
fi
cd android
"$GRADLE_BIN" "${gradle[@]}" --dry-run >"$scratch/tasks"
if grep -Eq "$pattern" "$scratch/tasks"; then
  echo 'Refusing an unexpected Android packaging, signing or installation task.' >&2
  exit 1
fi
if ! grep -q '^:app:compileFlutterBuildRelease[[:space:]]' "$scratch/tasks" ||
   ! grep -q '^:app:compileReleaseKotlin[[:space:]]' "$scratch/tasks" ||
   ! grep -q '^:app:compileReleaseJavaWithJavac[[:space:]]' "$scratch/tasks"; then
  cat "$scratch/tasks" >&2
  echo 'Missing requested Flutter, Kotlin, or Java compile task.' >&2
  exit 1
fi
"$GRADLE_BIN" "${gradle[@]}" -q
cd "$stage"
config="$(find "$stage/build" -path '*/buildConfig/release/*/BuildConfig.java' -print -quit)"
grep -F "OCF_PREVIEW_LOCALE_CANARY = \"$locale\";" "$config"
grep -F "OCF_PREVIEW_LOCALE_RECEIPT_SHA256 = \"$digest\";" "$config"
compiled_receipt="$(find "$stage/build" -path '*/flutter_assets/assets/locale-canary/receipt.json' -print -quit)"
cmp "$scratch/receipt.json" "$compiled_receipt"
compiled_assets="$(dirname -- "$(dirname -- "$(dirname -- "$compiled_receipt")")")"
"$python" - "$root" "$compiled_assets" "$scratch/receipt.json" <<'PY'
import hashlib, json, pathlib, runpy, sys
root, assets, receipt = map(pathlib.Path, sys.argv[1:])
gate = runpy.run_path(str(root / "packaging/check-android-locale-canary.py"))
expected = json.loads(receipt.read_bytes())["assets"]
classified = {path.relative_to(assets).as_posix() for path in assets.rglob("*")
              if path.is_file() and gate["DRAFT_PATH"].fullmatch(path.relative_to(assets).as_posix())}
assert classified == set(expected) | {gate["RECEIPT"]}
for path, digest in {**gate["ENGLISH"], **expected}.items():
    assert hashlib.sha256((assets / path).read_bytes()).hexdigest() == digest, path
PY
if [[ $mode == --unsigned-arm64 ]]; then
  apk="$stage/build/app/outputs/flutter-apk/app-release.apk"
  ANDROID_HOME="$ANDROID_HOME" bash "$root/packaging/check-android-eyes-open-apk.sh" \
    "$apk" "$scratch/renderer" "$version" "$version_code" arm64 --locale-canary
  "$python" - "$root" "$apk" "$scratch/receipt.json" <<'PY2'
import json, pathlib, runpy, sys, zipfile
root, apk, receipt = map(pathlib.Path, sys.argv[1:])
gate = runpy.run_path(str(root / "packaging/check-android-locale-canary.py"))
with zipfile.ZipFile(apk) as archive:
    gate["verify_archive"](archive, json.loads(receipt.read_bytes()))
print("PASS: exact paired locale assets in the unsigned ARM64 Preview APK; no signing, install, or retention")
PY2
  if [[ -n ${release_output-} ]]; then
    "$python" - "$apk" "$scratch/verified-changelog" "$stage/assets/help" <<'PY3'
from pathlib import Path
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as archive:
    name = "assets/flutter_assets/CHANGELOG.md"
    entries = [item for item in archive.infolist() if item.filename == name]
    if len(entries) != 1 or archive.read(entries[0]) != Path(sys.argv[2]).read_bytes():
        raise ValueError("APK changelog does not match the independently frozen record")
    for locale in ("es", "pt-BR"):
        basename = f"release-notes-{locale}.json"
        path = "assets/flutter_assets/assets/help/" + basename
        if archive.namelist().count(path) != 1 or archive.read(path) != (Path(sys.argv[3]) / basename).read_bytes():
            raise ValueError("APK localized release notes differ from frozen records: " + locale)
PY3
    "$python" "$root/packaging/paired_preview_release_input.py" "$version" "$public_version" \
      "$app" "$site" "$scratch/verified-changelog" "$release_digest" "$scratch/verified-changelog" \
      --export "$release_output" "$apk" "$scratch/receipt.json"
    echo 'PASS: verified unsigned Preview input retained privately; no signing or publication'
  fi
else
  [[ -z "$(find "$stage/build" -type f \( -name '*.apk' -o -name '*.aab' \) -print -quit)" ]]
  echo 'PASS: exact x64 release Flutter assets and Android Kotlin/Java compile; no APK, key access, or install'
fi
