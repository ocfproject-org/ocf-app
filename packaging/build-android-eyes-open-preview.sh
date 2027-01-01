#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Build only an unsigned OCF Preview signing input; never read a key.
set -euo pipefail
[[ $# -ge 5 ]] || {
  echo "Usage: $0 CLEAN_SOURCE_DIR RENDERER_STAGE VERSION_NAME ALPHA_ORDINAL armv7|arm64|x64|arm64-x64 [--offline] [--guided-qualification | --guided-release-control EXACT_CHECKOUT] [--github-direct-signing-input] [--experimental-visual-sources] [--regular-locale-payload STAGE --source-revision SHA]" >&2
  exit 2
}
: "${FLUTTER_SDK:?Set FLUTTER_SDK to the pinned Flutter checkout}"
: "${ANDROID_HOME:?Set ANDROID_HOME to the prepared Android SDK}"
: "${GRADLE_BIN:?Set GRADLE_BIN to the pinned Gradle executable}"
: "${SOURCE_DATE_EPOCH:?Set SOURCE_DATE_EPOCH to the source commit timestamp}"
[[ $SOURCE_DATE_EPOCH =~ ^[0-9]+$ ]]
[[ $3 =~ ^0\.1\.0-alpha\.[1-9][0-9]{0,8}$ && $4 =~ ^[1-9][0-9]{0,8}$ ]]
[[ ${3##*.} == "$4" ]] || { echo 'Preview version and alpha ordinal differ.' >&2; exit 2; }
root=$(realpath -e -- "$1")
stage=$(realpath -e -- "$2")
version=$3
# Preview upgrades already follow 2000 + alpha; Store has its own identity.
build=$((2000 + 10#$4))
abi=$5
case "$abi" in
  armv7) platform=android-arm ;;
  arm64) platform=android-arm64 ;;
  x64) platform=android-x64 ;;
  arm64-x64) platform=android-arm64,android-x64 ;;
  *) exit 2 ;;
esac
offline=()
direct=()
experimental=()
guided=()
guided_release=()
guided_control=
manifest_channel=preview
locale_payload=
locale_revision=
sources_sdk=
sources_args=()
sources_qualification=false
shift 5
while [[ $# -gt 0 ]]; do
  case "$1" in
    --offline) [[ ${#offline[@]} == 0 ]]; offline=(--offline) ;;
    --guided-qualification) [[ ${#guided[@]} == 0 && -z $guided_control ]]; guided=(-Pocf-main-guided-visuals=true) ;;
    --guided-release-control)
      [[ $# -ge 2 && ${#guided[@]} == 0 && -z $guided_control ]]
      guided_control=$(realpath -e -- "$2"); shift
      ;;
    --github-direct-signing-input)
      [[ ( $platform == android-arm || $platform == android-arm64 || $platform == android-x64 ) && ${#direct[@]} == 0 ]] || {
        echo 'GitHub direct updater signing requires a separate single-ABI input.' >&2
        exit 2
      }
      direct=(-Pocf-github-preview-installer=true)
      manifest_channel=github-preview
      ;;
    --experimental-visual-sources)
      [[ ${#experimental[@]} == 0 ]]
      experimental=(--experimental-visual-sources)
      ;;
    --regular-locale-payload)
      [[ $# -ge 2 && -z $locale_payload ]]
      locale_payload=$(realpath -e -- "$2")
      shift
      ;;
    --sources-qualification) [[ "$sources_qualification" == false ]]; sources_qualification=true ;;
    --audio-sources-sdk)
      [[ $# -ge 2 && -z $sources_sdk ]]
      sources_sdk=$(realpath -e -- "$2"); shift
      ;;
    --source-revision)
      [[ $# -ge 2 && -z $locale_revision && $2 =~ ^[0-9a-f]{40}$ ]]
      locale_revision=$2
      shift
      ;;
    *) exit 2 ;;
  esac
  shift
done
if [[ ${#guided[@]} -ne 0 && $manifest_channel != preview && $sources_qualification == false ]]; then
  echo 'Guided visual qualification is not a direct publication/signing input.' >&2
  exit 2
fi
if [[ -n $locale_payload || -n $locale_revision ]]; then
  [[ -n $locale_payload && -n $locale_revision && ${#experimental[@]} -ne 0 &&
     $manifest_channel == github-preview ]] || {
    echo 'Ordinary locale Preview requires its exact revision, measured renderer and single-ABI GitHub admission.' >&2
    exit 2
  }
fi
for dir in "$ANDROID_HOME" "$FLUTTER_SDK" "$GRADLE_BIN"; do
  [[ $dir == /* && $dir != *[$'\r\n\\']* ]]
done
test "$(git -C "$FLUTTER_SDK" rev-parse HEAD)" = ae9b586f34a8443573f82ef57c3bf914a908cbf7
[[ $("$GRADLE_BIN" --version) == *'Gradle 9.5.0'* ]]
[[ ! -e $root/.git && ! -e $root/build && ! -L $root/build &&
   ! -e $root/android/local.properties && ! -L $root/android/local.properties ]]
(cd "$stage" && sha256sum --strict -c SHA256SUMS.txt)
if [[ -n $guided_control ]]; then
  [[ $manifest_channel == github-preview && -n $locale_payload && -n $locale_revision && ${#experimental[@]} -ne 0 && ${#offline[@]} == 0 ]]
  policy_digest=$(python3 "$guided_control/packaging/guided_android_release_policy.py" --source "$locale_revision" --protected-build --prepare-archive "$root" --channel github-preview)
  [[ $policy_digest =~ ^[0-9a-f]{64}$ ]]
  guided=(-Pocf-main-guided-visuals=true)
  guided_release=(-Pocf-guided-release-candidate=true "-Pocf-guided-release-policy-sha256=$policy_digest")
fi
if [[ ${#experimental[@]} -ne 0 ]]; then
  case "$abi" in
    armv7) measured_abis=(armeabi-v7a) ;;
    arm64) measured_abis=(arm64-v8a) ;;
    x64) measured_abis=(x86_64) ;;
    arm64-x64) measured_abis=(arm64-v8a x86_64) ;;
  esac
  for native_abi in "${measured_abis[@]}"; do
    bash "$root/packaging/check-android-measured-engine.sh" "$stage/libs/$native_abi/libocf_engine.so"
  done
fi

export CI=true FLUTTER_SUPPRESS_ANALYTICS=true SOURCE_DATE_EPOCH ANDROID_HOME
export OCF_LABS_NATIVE_LIBS="$stage/libs"
export OCF_PROJECTM_NOTICES="$stage/assets"
unset OCF_ANDROID_SIGNING_DIR
unset OCF_ANDROID_DIRECT_GITHUB_INSTALL
cd "$root"
locale_args=()
if [[ -n $locale_payload ]]; then
  locale_digest=$(PYTHONDONTWRITEBYTECODE=1 python3 packaging/register-regular-locale-payload.py \
    "$root" "$locale_payload" --channel github-preview --app-revision "$locale_revision" \
    --version-name "$version" --version-code "$build")
  [[ $locale_digest =~ ^[0-9a-f]{64}$ ]]
  PYTHONDONTWRITEBYTECODE=1 python3 packaging/stage-android-notification-copy.py \
    "$root" github-preview "$locale_revision" "$version" "$build" "$locale_digest"
  locale_args=("-Pocf-regular-locale-channel=github-preview"
    "-Pocf-regular-locale-receipt-sha256=$locale_digest"
    "-Pocf-regular-locale-app-revision=$locale_revision")
fi
lock=$(sha256sum pubspec.lock)
"$FLUTTER_SDK/bin/flutter" pub get "${offline[@]}" --enforce-lockfile
[[ $(sha256sum pubspec.lock) == "$lock" ]]
printf 'flutter.sdk=%s\nsdk.dir=%s\nflutter.buildMode=release\nflutter.versionName=%s\nflutter.versionCode=%s\n' \
  "$FLUTTER_SDK" "$ANDROID_HOME" "$version" "$build" >android/local.properties
encode() { printf '%s' "$1" | base64 -w0; }
defines="$(encode OCF_MAIN_PROJECTM_ANDROID=true),$(encode OCF_LABS_ORIGINAL_MOTION=true)"
if [[ ${#experimental[@]} -ne 0 ]]; then
  defines+=",$(encode OCF_EXPERIMENTAL_VISUAL_SOURCES=true),$(encode OCF_MAIN_PROJECTM_ANALYSIS=true)"
fi
if [[ ${#guided[@]} -ne 0 ]]; then
  defines+=",$(encode OCF_MAIN_GUIDED_VISUALS=true)"
fi
if [[ ${#guided_release[@]} -ne 0 ]]; then
  defines+=",$(encode OCF_MAIN_GUIDED_RELEASE_CANDIDATE=true)"
fi
if [[ -n $locale_payload ]]; then
  defines+=",$(encode OCF_REGULAR_LOCALE_PAYLOAD=true)"
fi
if [[ -n $sources_sdk ]]; then
  [[ "$manifest_channel" == github-preview ]]
  if [[ $sources_qualification == true ]]; then
    [[ "$version" == 0.1.0-alpha.999999 && ${#guided[@]} -ne 0 && ${#guided_release[@]} == 0 && ${#offline[@]} -ne 0 ]]
  else
    [[ ${#guided_release[@]} -ne 0 ]]
  fi
  case "$abi" in arm64) sources_abi=arm64-v8a;; x64) sources_abi=x86_64;; armv7) sources_abi=armeabi-v7a;; *) exit 2;; esac
  python3 "$root/packaging/audio-sources/verify-mega-android.py" "$sources_sdk" --abis "$sources_abi"
  export OCF_PUBLIC_AUDIO_SOURCES_NATIVE_DIR="$sources_sdk/libs"
  defines+=",$(encode OCF_PUBLIC_AUDIO_SOURCES=true)"
  sources_args=(-Pocf-public-audio-sources=true)
  if [[ $sources_qualification == true ]]; then sources_args+=(-Pocf-audio-sources-qualification=true); fi
fi
[[ $sources_qualification == false || -n $sources_sdk ]]
gradle=(
  "$GRADLE_BIN" "${offline[@]}" --no-daemon --no-build-cache
  -Pocf-preview-unsigned=true -Pocf-main-projectm=true
  -Pdisable-abi-filtering=true "-Ptarget-platform=$platform"
  "-Pdart-defines=$defines" "${guided[@]}" "${guided_release[@]}" "${direct[@]}" "${locale_args[@]}" "${sources_args[@]}" :app:assembleRelease
)
(
  cd android
  if [[ ${#offline[@]} -ne 0 ]]; then
    "${gradle[@]}"
  else
    bash "$root/packaging/retry-gradle-maven-429.sh" "${gradle[@]}"
  fi
)
bash "$root/packaging/check-android-eyes-open-apk.sh" \
  "$root/build/app/outputs/flutter-apk/app-release.apk" "$stage" "$version" "$build" "$abi" "$manifest_channel" "${experimental[@]}"
python3 - "$root" "$root/build/app/outputs/flutter-apk/app-release.apk" "$sources_sdk" "$sources_qualification" <<'PYSDK'
import pathlib, sys, zipfile
root, apk, stage, qualification = sys.argv[1:]
with zipfile.ZipFile(apk) as z:
    assert ('assets/ocf-sources-local-qualification.txt' in z.namelist()) == (qualification=='true')
    names = [n for n in z.namelist() if n.endswith('/libmega.so')]
    if stage:
        expected = ['lib/' + str(p.relative_to(pathlib.Path(stage,'libs'))) for p in pathlib.Path(stage,'libs').rglob('libmega.so')]
        assert names == expected, names
        assert z.read(names[0]) == pathlib.Path(stage, 'libs', names[0].removeprefix('lib/')).read_bytes()
        notices = pathlib.Path(root, 'android/audio-sources/notice-assets')
        for p in notices.rglob('*'):
            if p.is_file():
                assert z.read('assets/' + str(p.relative_to(notices))) == p.read_bytes()
    else:
        assert not names, 'Unexpected SDK in unsupported release'
PYSDK
if [[ ${#guided[@]} -ne 0 ]]; then
  python3 "$root/packaging/check-guided-android-assets.py" "$root/build/app/outputs/flutter-apk/app-release.apk" --channel apk --marked
fi
if [[ -n $locale_payload ]]; then
  bash "$root/packaging/check-regular-android-package.sh" "$root" \
    "$root/build/app/outputs/flutter-apk/app-release.apk" apk github-preview \
    "$locale_revision" "$version" "$build" "$locale_digest"
fi

if [[ ${#guided_release[@]} -ne 0 ]]; then
  mapfile -t guided_configs < <(find "$root/build/app" -type f -name BuildConfig.java -exec grep -lFx 'package org.ocfproject.ocf.preview;' {} +)
  [[ ${#guided_configs[@]} == 1 ]]
  grep -F 'OCF_MAIN_GUIDED_VISUALS = true;' "${guided_configs[0]}"
  grep -F 'OCF_MAIN_GUIDED_RELEASE_CANDIDATE = true;' "${guided_configs[0]}"
  grep -F "OCF_GUIDED_RELEASE_POLICY_SHA256 = \"$policy_digest\";" "${guided_configs[0]}"
fi
