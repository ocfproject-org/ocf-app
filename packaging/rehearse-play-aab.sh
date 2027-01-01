#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Builds the final unsigned AAB signing input (AGP bundleRelease with no signing config).
# For a strict no-sign-task rehearsal, use a separate packageReleaseBundle graph instead.
# This script never reads a key, signs, uploads, or allocates a release version.
set -euo pipefail
[[ $# -ge 1 ]] || {
  echo "Usage: $0 CLEAN_SOURCE_DIR [--offline] [--include-armv7] [--guided-qualification | --guided-release-control EXACT_CHECKOUT] [--experimental-visualizer-stage STAGE] [--regular-locale-payload STAGE --source-revision SHA]" >&2
  exit 2
}
source_dir=$1
shift
offline=()
guided=()
guided_release=()
guided_control=
include_armv7=false
renderer_stage=
locale_payload=
locale_revision=
sources_sdk=
sources_args=()
sources_qualification=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --offline)
      [[ ${#offline[@]} == 0 ]]
      offline=(--offline)
      shift
      ;;
    --guided-qualification)
      [[ ${#guided[@]} == 0 && -z $guided_control ]]
      guided=(-Pocf-main-guided-visuals=true)
      shift
      ;;
    --guided-release-control)
      [[ $# -ge 2 && ${#guided[@]} == 0 && -z $guided_control ]]
      guided_control=$(realpath -e -- "$2")
      shift 2
      ;;
    --include-armv7)
      [[ $include_armv7 == false ]]
      include_armv7=true
      shift
      ;;
    --experimental-visualizer-stage)
      [[ $# -ge 2 && -z $renderer_stage ]]
      renderer_stage=$(realpath -e -- "$2")
      shift 2
      ;;
    --regular-locale-payload)
      [[ $# -ge 2 && -z $locale_payload ]]
      locale_payload=$(realpath -e -- "$2")
      shift 2
      ;;
    --sources-qualification) [[ "$sources_qualification" == false ]]; sources_qualification=true; shift ;;
    --audio-sources-sdk)
      [[ $# -ge 2 && -z $sources_sdk ]]
      sources_sdk=$(realpath -e -- "$2"); shift 2
      ;;
    --source-revision)
      [[ $# -ge 2 && -z $locale_revision && $2 =~ ^[0-9a-f]{40}$ ]]
      locale_revision=$2
      shift 2
      ;;
    *) exit 2 ;;
  esac
done
if [[ -n $locale_payload || -n $locale_revision ]]; then
  [[ -n $locale_payload && -n $locale_revision && -n $renderer_stage ]] || {
    echo 'Ordinary locale Play requires exact revision and measured renderer.' >&2
    exit 2
  }
fi
abis=(arm64-v8a x86_64)
platforms=android-arm64,android-x64
armv7_gradle=()
armv7_check=()
if [[ $include_armv7 == true ]]; then
  [[ -n $renderer_stage && -n $locale_payload && -n $locale_revision ]] || { echo 'ARMv7 rehearsal requires exact ordinary locale and measured renderer.' >&2; exit 2; }
  abis=(armeabi-v7a arm64-v8a x86_64)
  platforms=android-arm,android-arm64,android-x64
  armv7_gradle=(-Pocf-play-armv7-rehearsal=true)
  armv7_check=(--include-armv7)
fi
: "${FLUTTER_SDK:?Set the pinned Flutter SDK path}"
: "${ANDROID_HOME:?Set the Android SDK path}"
: "${GRADLE_BIN:?Set the pinned Gradle executable}"
: "${SOURCE_DATE_EPOCH:?Set the source commit timestamp}"
[[ $SOURCE_DATE_EPOCH =~ ^[0-9]+$ ]]
version_name=${OCF_ANDROID_UNSIGNED_VERSION_NAME:-0.0.0-rehearsal}
version_code=${OCF_ANDROID_UNSIGNED_VERSION_CODE:-1}
[[ $version_name =~ ^[0-9][A-Za-z0-9.+-]*$ && $version_code =~ ^[1-9][0-9]{0,8}$ ]]
for path in "$FLUTTER_SDK" "$ANDROID_HOME" "$GRADLE_BIN"; do
  [[ $path == /* && $path != *[$'\r\n\\']* ]]
done
[[ "$(git -C "$FLUTTER_SDK" rev-parse HEAD)" == ae9b586f34a8443573f82ef57c3bf914a908cbf7 ]]
[[ "$("$GRADLE_BIN" --version)" == *'Gradle 9.5.0'* ]]
packaging=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
cd "$(realpath -e -- "$source_dir")"
[[ ! -e .git && ! -e build && ! -L build && ! -e android/local.properties && ! -L android/local.properties ]]
if [[ -n $guided_control ]]; then
  [[ -n $renderer_stage && -n $locale_payload && -n $locale_revision && ${#offline[@]} == 0 && ${include_armv7:-false} == true ]]
  policy_digest=$(python3 "$guided_control/packaging/guided_android_release_policy.py" --source "$locale_revision" --protected-build --prepare-archive "$PWD" --channel play)
  [[ $policy_digest =~ ^[0-9a-f]{64}$ ]]
  guided=(-Pocf-main-guided-visuals=true)
  guided_release=(-Pocf-guided-release-candidate=true "-Pocf-guided-release-policy-sha256=$policy_digest")
fi
export SOURCE_DATE_EPOCH ANDROID_HOME CI=true FLUTTER_SUPPRESS_ANALYTICS=true
unset OCF_ANDROID_SIGNING_DIR OCF_ANDROID_DIRECT_GITHUB_INSTALL OCF_LABS_NATIVE_LIBS OCF_PROJECTM_NOTICES
encode() { printf '%s' "$1" | base64 -w0; }
defines="$(encode OCF_STORE_BUILD=true)"
if [[ ${#guided[@]} -ne 0 ]]; then
  defines+=",$(encode OCF_MAIN_GUIDED_VISUALS=true)"
fi
if [[ ${#guided_release[@]} -ne 0 ]]; then
  defines+=",$(encode OCF_MAIN_GUIDED_RELEASE_CANDIDATE=true)"
fi
renderer=()
if [[ -n $renderer_stage ]]; then
  (cd "$renderer_stage" && sha256sum --strict -c SHA256SUMS.txt)
  for abi in "${abis[@]}"; do
    bash "$packaging/check-android-measured-engine.sh" "$renderer_stage/libs/$abi/libocf_engine.so"
  done
  export OCF_LABS_NATIVE_LIBS="$renderer_stage/libs"
  export OCF_PROJECTM_NOTICES="$renderer_stage/assets"
  renderer=(-Pocf-main-projectm=true)
  defines+=",$(encode OCF_MAIN_PROJECTM_ANDROID=true),$(encode OCF_LABS_ORIGINAL_MOTION=true)"
  defines+=",$(encode OCF_EXPERIMENTAL_VISUAL_SOURCES=true),$(encode OCF_MAIN_PROJECTM_ANALYSIS=true)"
fi
locale_args=()
if [[ -n $locale_payload ]]; then
  locale_digest=$(PYTHONDONTWRITEBYTECODE=1 python3 packaging/register-regular-locale-payload.py \
    "$PWD" "$locale_payload" --channel play --app-revision "$locale_revision" \
    --version-name "$version_name" --version-code "$version_code")
  [[ $locale_digest =~ ^[0-9a-f]{64}$ ]]
  PYTHONDONTWRITEBYTECODE=1 python3 packaging/stage-android-notification-copy.py \
    "$PWD" play "$locale_revision" "$version_name" "$version_code" "$locale_digest"
  locale_args=("-Pocf-regular-locale-channel=play"
    "-Pocf-regular-locale-receipt-sha256=$locale_digest"
    "-Pocf-regular-locale-app-revision=$locale_revision")
  defines+=",$(encode OCF_REGULAR_LOCALE_PAYLOAD=true)"
fi
if [[ -n $sources_sdk ]]; then
  if [[ $sources_qualification == true ]]; then
    [[ "$version_name" == 0.1.0-alpha.999999 && "$version_code" == 1 && ${#guided[@]} -ne 0 && ${#guided_release[@]} == 0 && ${#offline[@]} -ne 0 ]]
  else
    [[ ${#guided_release[@]} -ne 0 ]]
  fi
  python3 "$packaging/audio-sources/verify-mega-android.py" "$sources_sdk" --abis "${abis[@]}"
  export OCF_PUBLIC_AUDIO_SOURCES_NATIVE_DIR="$sources_sdk/libs"
  defines+=",$(encode OCF_PUBLIC_AUDIO_SOURCES=true)"
  sources_args=(-Pocf-public-audio-sources=true)
  if [[ $sources_qualification == true ]]; then sources_args+=(-Pocf-audio-sources-qualification=true); fi
fi
[[ $sources_qualification == false || -n $sources_sdk ]]
lock=$(sha256sum pubspec.lock)
"$FLUTTER_SDK/bin/flutter" pub get --enforce-lockfile "${offline[@]}"
[[ "$(sha256sum pubspec.lock)" == "$lock" ]]
printf 'flutter.sdk=%s\nsdk.dir=%s\nflutter.buildMode=release\nflutter.versionName=%s\nflutter.versionCode=%s\n' \
  "$FLUTTER_SDK" "$ANDROID_HOME" "$version_name" "$version_code" > android/local.properties
(
  cd android
  if [[ ${#offline[@]} -ne 0 ]]; then
    "$GRADLE_BIN" "${offline[@]}" --no-daemon --no-build-cache \
      -Pocf-store-unsigned=true -Pdisable-abi-filtering=true \
      "-Ptarget-platform=$platforms" "${armv7_gradle[@]}" \
      "-Pdart-defines=$defines" "${guided[@]}" "${guided_release[@]}" "${renderer[@]}" "${locale_args[@]}" "${sources_args[@]}" :app:bundleRelease
  else
    bash "$packaging/retry-gradle-maven-429.sh" \
      "$GRADLE_BIN" --no-daemon --no-build-cache \
      -Pocf-store-unsigned=true -Pdisable-abi-filtering=true \
      "-Ptarget-platform=$platforms" "${armv7_gradle[@]}" \
      "-Pdart-defines=$defines" "${guided[@]}" "${guided_release[@]}" "${renderer[@]}" "${locale_args[@]}" "${sources_args[@]}" :app:bundleRelease
  fi
)
bundle=build/app/outputs/bundle/release/app-release.aab
python3 - "$bundle" "$sources_sdk" "$PWD/android/audio-sources/notice-assets" "$sources_qualification" <<'PYSDK'
from pathlib import Path
from zipfile import ZipFile
import sys
bundle,stage,notice,qualification=sys.argv[1:]
with ZipFile(bundle) as z:
    assert ("base/assets/ocf-sources-local-qualification.txt" in z.namelist()) == (qualification=="true")
    names=sorted(n for n in z.namelist() if n.endswith('/libmega.so'))
    if stage:
        root=Path(stage)/'libs'
        files=sorted(root.rglob('libmega.so'))
        assert names==['base/lib/'+str(p.relative_to(root)) for p in files]
        for n,p in zip(names,files): assert z.read(n)==p.read_bytes()
        for p in Path(notice).rglob('*'):
            if p.is_file(): assert z.read('base/assets/'+str(p.relative_to(notice)))==p.read_bytes()
    else:
        assert not names,"Unexpected SDK in unsupported Play build"
PYSDK
verify=$(mktemp -d)
trap 'rm -rf -- "$verify"' EXIT
python3 - "$bundle" "$renderer_stage" "$verify" "${abis[@]}" <<'PY'
from pathlib import Path, PurePosixPath
import re
import sys
from zipfile import ZipFile

bundle_path, stage, verify, *expected_abis = sys.argv[1:]
with ZipFile(bundle_path) as bundle:
    paths = bundle.namelist()
    assert len(paths) == len(set(paths)), "Duplicate bundle paths"
    assert "base/manifest/AndroidManifest.xml" in paths, "Missing packaged manifest"
    assert not any(re.fullmatch(r"META-INF/[^/]+\.(SF|RSA|DSA|EC)", p, re.I) for p in paths), "Unexpected signature"
    assert not any(PurePosixPath(p).suffix.lower() in {".p12", ".jks", ".keystore", ".pass", ".pem", ".ocfbackup"} for p in paths), "Unexpected private-file type"
    required = {"libapp.so", "libflutter.so", "libocf_engine.so"}
    if stage:
        required |= {"libocf_labs_projectm.so", "libprojectM-4.so", "libc++_shared.so"}
        prefix = "assets/ocf-eyes-open-notices/"
        notices = Path(stage) / prefix
        assert notices.is_dir() and any(notices.iterdir()), "Missing renderer notices"
        for notice in notices.iterdir():
            assert notice.is_file() and bundle.read("base/" + prefix + notice.name) == notice.read_bytes(), f"Notice mismatch {notice.name}"
    libraries = set(p for p in paths if re.fullmatch(r"base/lib/[^/]+/[^/]+\.so", p))
    abis = {p.split("/")[2] for p in libraries}
    assert abis == set(expected_abis), f"Unexpected ABI set: {abis}"
    for abi in abis:
        present = {p.rsplit("/", 1)[-1] for p in libraries if p.split("/")[2] == abi}
        assert required <= present, f"{abi} missing {required - present}"
        if stage:
            out = Path(verify, abi)
            out.mkdir()
            for name in present:
                (out / name).write_bytes(bundle.read(f"base/lib/{abi}/{name}"))
    assert bundle.testzip() is None, "Corrupt bundle ZIP entry"
PY
if [[ -n $renderer_stage ]]; then
  readelf="$ANDROID_HOME/ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf"
  for abi in "${abis[@]}"; do
    machine=AArch64
    if [[ $abi == x86_64 ]]; then machine='Advanced Micro Devices X86-64'; elif [[ $abi == armeabi-v7a ]]; then machine=ARM; fi
    for library in "$verify/$abi/"*.so; do
      "$readelf" -hW "$library" | grep -Eq "Machine:[[:space:]]+$machine$"
      armv7_runtime=0
      if [[ $abi == armeabi-v7a && ${library##*/} == libc++_shared.so ]]; then
        cmp -s "$renderer_stage/libs/$abi/libc++_shared.so" "$ANDROID_HOME/ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/arm-linux-androideabi/libc++_shared.so"
        # AGP may strip the packaged runtime. The staged input must be the exact NDK prebuilt.
        armv7_runtime=1
      fi
      if [[ $abi == armeabi-v7a && ${library##*/} == libmega.so && -n $sources_sdk ]]; then
        # 16 KiB Android page size applies to 64-bit ABIs; this exact
        # SDK's 32-bit ELF is independently verified against its receipt.
        # No other native library is exempted.
        cmp -s "$sources_sdk/libs/$abi/libmega.so" "$library"
        armv7_runtime=1
      fi
      "$readelf" -lW "$library" |
        awk -v runtime="$armv7_runtime" '$1=="LOAD" {n++; if ($NF !~ /^0x(4000|8000|10000|20000|40000|80000|100000|200000)$/ && !(runtime && $NF ~ /^0x(1000|2000)$/)) bad=1} END {exit (!n || bad)}'
    done
    bash "$packaging/check-android-measured-engine.sh" "$verify/$abi/libocf_engine.so"
  done
fi
if [[ -n $locale_payload ]]; then
  bash packaging/check-regular-android-package.sh "$PWD" "$PWD/$bundle" aab play \
    "$locale_revision" "$version_name" "$version_code" "$locale_digest" "${armv7_check[@]}"
else
  python3 "$packaging/check-standard-play-locale.py" "$bundle" --english-source "$PWD"
  # Default Play must retain its existing identity and never inherit Preview's
  # installer. Use the actual manifest rather than inferring from Gradle flags.
  # A shared Gradle home can contain incompatible older Guava/protobuf jars.
  # A supplied standalone pinned bundletool is preferred, with the same
  # explicit classpath option as the offline split verifier. Retain the
  # historical clean-runner fallback; fail closed unless it is exactly 1.18.3.
  if [[ -n ${BUNDLETOOL_JAR:-} ]]; then
    bundletool=(java -jar "$(realpath -e -- "$BUNDLETOOL_JAR")")
  elif [[ -n ${BUNDLETOOL_CLASSPATH:-} ]]; then
    bundletool=(java -cp "$BUNDLETOOL_CLASSPATH" com.android.tools.build.bundletool.BundleToolMain)
  else
    bundletool_cp=$(find "${GRADLE_USER_HOME:-$HOME/.gradle}/caches/modules-2/files-2.1" -type f -name '*.jar' -print | sort | paste -sd: -)
    test -n "$bundletool_cp"
    bundletool=(java -cp "$bundletool_cp" com.android.tools.build.bundletool.BundleToolMain)
  fi
  [[ $("${bundletool[@]}" version) == 1.18.3 ]] || { echo 'Expected bundletool 1.18.3.' >&2; exit 1; }
  "${bundletool[@]}" dump manifest "--bundle=$bundle" > "$verify/manifest.xml"
  python3 "$packaging/check-android-installer-manifest.py" --channel play "$verify/manifest.xml"
  python3 - "$verify/manifest.xml" "$version_name" "$version_code" <<'PY'
import sys, xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
a = "{http://schemas.android.com/apk/res/android}"
assert root.get(a + "versionName") == sys.argv[2]
assert root.get(a + "versionCode") == sys.argv[3]
assert root.find("application").get(a + "label") == "Open Consciousness Functions"
PY
fi
if [[ ${#guided[@]} -ne 0 ]]; then
  python3 "$packaging/check-guided-android-assets.py" "$bundle" --channel aab --marked
fi
sha256sum "$bundle"

if [[ ${#guided_release[@]} -ne 0 ]]; then
  mapfile -t guided_configs < <(find "$PWD/build/app" -type f -name BuildConfig.java -exec grep -lFx 'package org.ocfproject.ocf.preview;' {} +)
  [[ ${#guided_configs[@]} == 1 ]]
  grep -F 'OCF_MAIN_GUIDED_VISUALS = true;' "${guided_configs[0]}"
  grep -F 'OCF_MAIN_GUIDED_RELEASE_CANDIDATE = true;' "${guided_configs[0]}"
  grep -F "OCF_GUIDED_RELEASE_POLICY_SHA256 = \"$policy_digest\";" "${guided_configs[0]}"
fi
