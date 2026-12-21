#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Builds a diagnostic unsigned bundle. Never signs, uploads, or allocates a release version.
set -euo pipefail
[[ $# == 1 || ( $# == 2 && $2 == --offline ) ]] || exit 2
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
cd "$(realpath -e -- "$1")"
[[ ! -e .git && ! -e build && ! -L build && ! -e android/local.properties && ! -L android/local.properties ]]
export SOURCE_DATE_EPOCH ANDROID_HOME CI=true FLUTTER_SUPPRESS_ANALYTICS=true
unset OCF_ANDROID_SIGNING_DIR
offline=()
if [[ ${2-} == --offline ]]; then offline=(--offline); fi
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
      -Ptarget-platform=android-arm64,android-x64 \
      -Pdart-defines=T0NGX1NUT1JFX0JVSUxEPXRydWU= :app:bundleRelease
  else
    bash "$packaging/retry-gradle-maven-429.sh" \
      "$GRADLE_BIN" --no-daemon --no-build-cache \
      -Pocf-store-unsigned=true -Pdisable-abi-filtering=true \
      -Ptarget-platform=android-arm64,android-x64 \
      -Pdart-defines=T0NGX1NUT1JFX0JVSUxEPXRydWU= :app:bundleRelease
  fi
)
bundle=build/app/outputs/bundle/release/app-release.aab
python3 - "$bundle" <<'PY'
from pathlib import PurePosixPath
import re
import sys
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as bundle:
    paths = bundle.namelist()
    assert len(paths) == len(set(paths)), "Duplicate bundle paths"
    assert "base/manifest/AndroidManifest.xml" in paths, "Missing packaged manifest"
    assert not any(re.fullmatch(r"META-INF/[^/]+\.(SF|RSA|DSA|EC)", p, re.I) for p in paths), "Unexpected signature"
    assert not any(PurePosixPath(p).suffix.lower() in {".p12", ".jks", ".keystore", ".pass", ".pem", ".ocfbackup"} for p in paths), "Unexpected private-file type"
    required = {"libapp.so", "libflutter.so", "libocf_engine.so"}
    libraries = set(p for p in paths if re.fullmatch(r"base/lib/[^/]+/[^/]+\.so", p))
    abis = {p.split("/")[2] for p in libraries}
    assert abis == {"arm64-v8a", "x86_64"}, f"Unexpected ABI set: {abis}"
    for abi in abis:
        present = {p.rsplit("/", 1)[-1] for p in libraries if p.split("/")[2] == abi}
        assert required <= present, f"{abi} missing {required - present}"
    assert bundle.testzip() is None, "Corrupt bundle ZIP entry"
PY
python3 "$packaging/check-standard-play-locale.py" "$bundle" --english-source "$PWD"
sha256sum "$bundle"
