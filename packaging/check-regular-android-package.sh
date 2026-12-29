#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Verify a build's exact staged locale receipt and native generation evidence.
# This is not a signing or store-admission test.
set -euo pipefail
[[ $# == 8 || ( $# == 9 && $9 == --include-armv7 ) ]] || {
  echo "Usage: $0 SOURCE_ROOT ARCHIVE apk|aab CHANNEL SOURCE_SHA VERSION CODE RECEIPT_DIGEST [--include-armv7]" >&2
  exit 2
}
root=$1 archive=$2 format=$3 channel=$4 revision=$5 version=$6 code=$7 digest=$8
include_armv7=false
if [[ $# == 9 ]]; then [[ $format == aab && $channel == play ]]; include_armv7=true; fi
[[ $revision =~ ^[0-9a-f]{40}$ && $digest =~ ^[0-9a-f]{64}$ ]]
[[ $code =~ ^[1-9][0-9]{0,8}$ ]]
case "$channel:$format" in github-preview:apk|play:aab) ;; *) exit 2 ;; esac
python3 "$root/packaging/regular-locale-payload.py" --channel "$channel" \
  --app-revision "$revision" --version-name "$version" --version-code "$code" \
  verify --archive-format "$format" "$archive"

# Verify embedded digest directly; do not rely only on generated marker text.
python3 - "$archive" "$format" "$digest" <<'PY'
import hashlib, sys, zipfile
archive, format, digest = sys.argv[1:]
prefix = {"apk": "assets/flutter_assets/", "aab": "base/assets/flutter_assets/"}[format]
with zipfile.ZipFile(archive) as bundle:
    assert hashlib.sha256(bundle.read(prefix + "assets/locale-package/receipt.json")).hexdigest() == digest
PY

mapfile -t configs < <(find "$root/build/app" -type f -name BuildConfig.java -exec grep -lFx 'package org.ocfproject.ocf.preview;' {} +)
[[ ${#configs[@]} == 1 ]] || { echo 'Expected one application BuildConfig.' >&2; exit 1; }
for marker in "OCF_REGULAR_LOCALE_CHANNEL = \"$channel\";" \
  "OCF_REGULAR_LOCALE_RECEIPT_SHA256 = \"$digest\";" \
  "OCF_REGULAR_LOCALE_APP_REVISION = \"$revision\";"; do
  grep -F "$marker" "${configs[0]}"
done

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
python3 - "$archive" "$format" "$scratch" "$include_armv7" <<'PY'
from pathlib import Path
import re, sys, zipfile
archive, format, target, include_armv7 = sys.argv[1:]
prefix = {"apk": "lib/", "aab": "base/lib/"}[format]
abis = "armeabi-v7a|arm64-v8a|x86_64"
pattern = re.compile(re.escape(prefix) + rf"({abis})/libocf_engine\.so")
with zipfile.ZipFile(archive) as bundle:
    rows = [(pattern.fullmatch(name), name) for name in bundle.namelist()]
    engines = [(match.group(1), name) for match, name in rows if match]
    if format == "aab":
        expected = {"arm64-v8a", "x86_64"}
        if include_armv7 == "true": expected.add("armeabi-v7a")
        assert len(engines) == len(expected) and {abi for abi, _ in engines} == expected
    else:
        assert len(engines) == 1
    for abi, name in engines:
        (Path(target) / (abi + ".so")).write_bytes(bundle.read(name))
PY
: "${ANDROID_HOME:?Set the pinned Android SDK}"
nm="$ANDROID_HOME/ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-nm"
for engine in "$scratch/"*.so; do
  symbols=$("$nm" --dynamic --defined-only "$engine")
  grep -E '[[:space:]]T[[:space:]]ocf_play_timeline_effects_v5$' <<<"$symbols"
  grep -E '[[:space:]]T[[:space:]]ocf_play_timeline_effects_v6$' <<<"$symbols"
  grep -E '[[:space:]]T[[:space:]]ocf_render_timeline_flac_v6$' <<<"$symbols"
  grep -E '[[:space:]]T[[:space:]]ocf_play_timeline_effects_v7$' <<<"$symbols"
  grep -E '[[:space:]]T[[:space:]]ocf_render_timeline_flac_v7$' <<<"$symbols"
  grep -E '[[:space:]]T[[:space:]]ocf_play_timeline_effects_v8$' <<<"$symbols"
  grep -E '[[:space:]]T[[:space:]]ocf_render_timeline_flac_v8$' <<<"$symbols"
  grep -E '[[:space:]]T[[:space:]]ocf_play_mix_ambience$' <<<"$symbols"
done

# Preview's existing APK verifier checks package, version, label and updater
# permission before this helper. Play uses the actual built bundle manifest.
if [[ $format == apk ]]; then
  "$ANDROID_HOME/build-tools/36.0.0/aapt2" dump resources "$archive" > "$scratch/native-resources.txt"
  if ! python3 "$root/packaging/check-android-notification-resources.py" "$root" apk "$scratch/native-resources.txt"; then
    # Preserve the focused compiled table in the failure log, not the binary.
    grep -A 5 -E "(string|plurals)/ocf_" "$scratch/native-resources.txt" || true
    exit 1
  fi
fi
if [[ $format == aab ]]; then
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
  "${bundletool[@]}" dump resources "--bundle=$archive" > "$scratch/native-resources.txt"
  "${bundletool[@]}" dump config "--bundle=$archive" > "$scratch/bundle-config.json"
  if ! python3 "$root/packaging/check-android-notification-resources.py" "$root" aab "$scratch/native-resources.txt" "$scratch/bundle-config.json"; then
    # Preserve the focused compiled table in the failure log, not the binary.
    grep -A 5 -E "(string|plurals)/ocf_" "$scratch/native-resources.txt" || true
    exit 1
  fi
  "${bundletool[@]}" dump manifest "--bundle=$archive" > "$scratch/manifest.xml"
  python3 "$root/packaging/check-android-installer-manifest.py" --channel play "$scratch/manifest.xml"
  python3 - "$scratch/manifest.xml" "$version" "$code" <<'PY'
import sys, xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
a = "{http://schemas.android.com/apk/res/android}"
assert root.get(a + "versionName") == sys.argv[2]
assert root.get(a + "versionCode") == sys.argv[3]
assert root.find("application").get(a + "label") == "Open Consciousness Functions"
PY
fi
