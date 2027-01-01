#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Explicit held F-Droid guided unsigned qualification ONLY. Not called by the
# ordinary hosted APK matrix; no signing, publishing, submission or network.
set -euo pipefail
umask 077
[[ $# == 8 && $1 == --held-qualification && $2 =~ ^[0-9a-f]{40}$ && $4 =~ ^[1-9][0-9]{0,8}$ ]] || {
  echo "Usage: $0 --held-qualification EXACT_SOURCE VERSION_NAME VERSION_CODE NEW_FIXED_WORK_DIR PINNED_PROJECTM_CHECKOUT VERIFIED_LOCAL_LOCALE_SOURCE FROZEN_CHANGELOG" >&2
  exit 2
}
: "${OCF_FDROID_FROZEN_NOTES_SHA256:?Independently frozen exact changelog SHA-256 required}"
: "${FLUTTER_SDK:?Pinned Flutter checkout required}"
: "${ANDROID_HOME:?Pinned Android SDK required}"
: "${GRADLE_BIN:?Pinned Gradle executable required}"
: "${PUB_CACHE:?Locked prefilled offline Dart cache required}"
: "${GRADLE_USER_HOME:?Locked prefilled offline Gradle cache required}"
[[ $OCF_FDROID_FROZEN_NOTES_SHA256 =~ ^[0-9a-f]{64}$ ]]
source=$2; version=$3; code=$4
[[ $version =~ ^0\.1\.0-alpha\.[1-9][0-9]{0,8}$ ]]
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
test "$(git -C "$root" rev-parse HEAD)" = "$source"
test -z "$(git -C "$root" status --porcelain --untracked-files=no)"
parent=$(realpath -e -- "$(dirname -- "$5")")
work="$parent/$(basename -- "$5")"
pm=$(realpath -e -- "$6"); local_locale=$(realpath -e -- "$7"); frozen=$(realpath -e -- "$8")
[[ ! -e "$work" && ! -L "$work" && "$work" != "$root" && "$work" != "$root/"* && "$work" != *[[:space:]]* ]]
[[ -d "$pm" && -d "$local_locale" && -f "$frozen" && ! -L "$8" ]]
[[ "$(sha256sum "$frozen"|cut -d' ' -f1)" == "$OCF_FDROID_FROZEN_NOTES_SHA256" ]]
export SOURCE_DATE_EPOCH=$(git -C "$root" show -s --format=%ct "$source")
[[ $SOURCE_DATE_EPOCH =~ ^[0-9]+$ ]]
[[ "$(git -C "$FLUTTER_SDK" rev-parse HEAD)" == ae9b586f34a8443573f82ef57c3bf914a908cbf7 ]]
[[ "$("$GRADLE_BIN" --version)" == *'Gradle 9.5.0'* ]]
export CI=true FLUTTER_SUPPRESS_ANALYTICS=true OCF_PROJECTM_JOBS=1 PYTHONDONTWRITEBYTECODE=1
unset OCF_ANDROID_SIGNING_DIR OCF_ANDROID_DIRECT_GITHUB_INSTALL OCF_LABS_NATIVE_LIBS OCF_PROJECTM_NOTICES GH_TOKEN GITHUB_TOKEN
# Guard policy before any source staging or compilation. This gate never admits
# F-Droid metadata or production release; old build-unsigned.sh is untouched.
python3 - "$root" <<'PY'
import sys,pathlib
root=pathlib.Path(sys.argv[1]); sys.path.insert(0,str(root/'packaging/fdroid'))
import verify_guided_candidate as gate
gate.policy(root)
PY
mkdir -m700 "$work"; product="$work/product"; mkdir -m700 "$product"
git -C "$root" archive "$source" | tar -xf - -C "$product"
cp -- "$frozen" "$product/CHANGELOG.md"
# Reproject/recheck locale bytes separately in the authorized qualification
# environment; this builder consumes only the exact existing local pinned
# text inputs and verifies every byte against the source's immutable pins.
python3 "$root/packaging/regular-locale-payload.py" --channel fdroid --app-revision "$source" --version-name "$version" --version-code "$code" \
  stage --app-root "$product" --source-root "$local_locale" --output "$work/locale"
locale_digest=$(python3 "$product/packaging/register-regular-locale-payload.py" "$product" "$work/locale" --channel fdroid --app-revision "$source" --version-name "$version" --version-code "$code")
[[ $locale_digest =~ ^[0-9a-f]{64}$ ]]
python3 "$product/packaging/stage-android-notification-copy.py" "$product" fdroid "$source" "$version" "$code" "$locale_digest"
python3 "$product/packaging/stage-localized-release-notes.py" stage "$product" "$version" "$OCF_FDROID_FROZEN_NOTES_SHA256"
# Build actual renderer from pinned public source already present on the
# builder; never substitute precompiled libraries or use --fetch here.
bash "$product/packaging/stage-android-projectm.sh" "$work/renderer" armv7-arm64-x64 "$pm" --measured-regular
(cd "$work/renderer" && sha256sum --strict -c SHA256SUMS.txt)
python3 "$root/packaging/fdroid/verify_guided_candidate.py" --source "$source" --version "$version" --build "$code" \
  --renderer-manifest "$work/renderer/SHA256SUMS.txt" --frozen-notes "$frozen" --frozen-notes-sha256 "$OCF_FDROID_FROZEN_NOTES_SHA256" prepare --product "$product" > "$work/qualification-source-receipt.json"
export OCF_LABS_NATIVE_LIBS="$work/renderer/libs" OCF_PROJECTM_NOTICES="$work/renderer/assets"
cd "$product"
lock=$(sha256sum pubspec.lock)
"$FLUTTER_SDK/bin/flutter" pub get --offline --enforce-lockfile
[[ "$(sha256sum pubspec.lock)" == "$lock" ]]
printf 'flutter.sdk=%s\nsdk.dir=%s\nflutter.buildMode=release\nflutter.versionName=%s\nflutter.versionCode=%s\n' "$FLUTTER_SDK" "$ANDROID_HOME" "$version" "$code" > android/local.properties
encode() { printf '%s' "$1" | base64 -w0; }
defines="$(encode OCF_STORE_BUILD=true),$(encode OCF_FDROID_GUIDED_QUALIFICATION=true),$(encode OCF_MAIN_GUIDED_VISUALS=true),$(encode OCF_MAIN_PROJECTM_ANDROID=true),$(encode OCF_LABS_ORIGINAL_MOTION=true),$(encode OCF_EXPERIMENTAL_VISUAL_SOURCES=true),$(encode OCF_MAIN_PROJECTM_ANALYSIS=true),$(encode OCF_REGULAR_LOCALE_PAYLOAD=true)"
(cd android && "$GRADLE_BIN" --offline --no-daemon --no-build-cache --max-workers=1 \
  -Pocf-fdroid-guided-unsigned=true -Pocf-main-projectm=true -Pocf-main-guided-visuals=true \
  -Pdisable-abi-filtering=true -Ptarget-platform=android-arm,android-arm64,android-x64 \
  "-Pdart-defines=$defines" -Pocf-regular-locale-channel=fdroid "-Pocf-regular-locale-receipt-sha256=$locale_digest" \
  "-Pocf-regular-locale-app-revision=$source" :app:assembleRelease)
mapfile -t configs < <(find "$product/build/app" -type f -name BuildConfig.java -exec grep -lFx 'package org.ocfproject.ocf.preview;' {} +)
[[ ${#configs[@]} == 1 ]]
for marker in 'OCF_FDROID_GUIDED_QUALIFICATION = true;' 'OCF_MAIN_GUIDED_VISUALS = true;' 'OCF_DIRECT_GITHUB_PREVIEW = false;' 'OCF_MAIN_GUIDED_RELEASE_CANDIDATE = false;' 'OCF_REGULAR_LOCALE_CHANNEL = "fdroid";' "OCF_REGULAR_LOCALE_RECEIPT_SHA256 = \"$locale_digest\";" "OCF_REGULAR_LOCALE_APP_REVISION = \"$source\";"; do
  grep -F "$marker" "${configs[0]}"
done
apk="$product/build/app/outputs/flutter-apk/app-release.apk"
python3 "$root/packaging/fdroid/verify_guided_candidate.py" --source "$source" --version "$version" --build "$code" \
  --renderer-manifest "$work/renderer/SHA256SUMS.txt" --frozen-notes "$frozen" --frozen-notes-sha256 "$OCF_FDROID_FROZEN_NOTES_SHA256" inspect --apk "$apk" --android-sdk "$ANDROID_HOME" > "$work/unsigned-candidate-receipt.json"
cp -- "$apk" "$work/ocf_${version}_fdroid_android_armv7-arm64-x64_unsigned.apk"
(cd "$work" && sha256sum "ocf_${version}_fdroid_android_armv7-arm64-x64_unsigned.apk" > SHA256SUMS.txt)
echo 'Held F-Droid unsigned static qualification only; independent rebuild, actual signed reference and channel admission remain held.'
