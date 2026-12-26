#!/usr/bin/env bash
# Use a fresh, disposable archive at a fixed absolute path. Pre-populate
# SDK and dependency caches; neither signing credentials nor network needed.
set -euo pipefail
if [[ $# != 3 && ! ( $# == 4 && $4 == --online ) ]]; then
  echo "Usage: $0 CLEAN_SOURCE_DIR VERSION_NAME VERSION_CODE [--online]" >&2
  exit 2
fi
offline=(--offline)
if [[ ${4-} == --online ]]; then offline=(); fi
root=$(realpath -e -- "$1")
name=$2
code=$3
[[ $name =~ ^[0-9][A-Za-z0-9.+-]*$ && $code =~ ^[1-9][0-9]{0,8}$ ]] || exit 2
: "${FLUTTER_SDK:?Set FLUTTER_SDK to the pinned Flutter checkout}"
: "${ANDROID_HOME:?Set ANDROID_HOME to the Android SDK}"
: "${GRADLE_BIN:?Set GRADLE_BIN to the pinned Gradle executable}"
: "${SOURCE_DATE_EPOCH:?Set SOURCE_DATE_EPOCH to the release commit timestamp}"
: "${PUB_CACHE:?Set PUB_CACHE to the prepared, locked dependency cache}"
: "${GRADLE_USER_HOME:?Set GRADLE_USER_HOME to the prepared Gradle cache}"
[[ $SOURCE_DATE_EPOCH =~ ^[0-9]+$ ]] || exit 2
FLUTTER_SDK=$(realpath -e -- "$FLUTTER_SDK")
ANDROID_HOME=$(realpath -e -- "$ANDROID_HOME")
GRADLE_BIN=$(realpath -e -- "$GRADLE_BIN")
for path in "$FLUTTER_SDK" "$ANDROID_HOME"; do
  [[ $path != *$'\n'* && $path != *$'\r'* && $path != *\\* ]] || exit 2
done
test "$(git -C "$FLUTTER_SDK" rev-parse HEAD)" = ae9b586f34a8443573f82ef57c3bf914a908cbf7
[[ $("${GRADLE_BIN}" --version) == *'Gradle 9.5.0'* ]]
test -f "$root/pubspec.lock"
test -f "$root/android/app/build.gradle.kts"
grep -q 'ocf-store-unsigned' "$root/android/app/build.gradle.kts"
if [[ -e $root/.git || -e $root/build || -e $root/android/local.properties || -L $root/android/local.properties ]]; then
  echo 'Use a fresh source archive, not a working checkout or a previously built tree.' >&2
  exit 2
fi
export CI=true FLUTTER_SUPPRESS_ANALYTICS=true SOURCE_DATE_EPOCH ANDROID_HOME PUB_CACHE GRADLE_USER_HOME
unset OCF_ANDROID_SIGNING_DIR
cd "$root"
lock_before=$(sha256sum pubspec.lock)
"$FLUTTER_SDK/bin/flutter" pub get "${offline[@]}" --enforce-lockfile
test "$(sha256sum pubspec.lock)" = "$lock_before"
printf 'flutter.sdk=%s\nsdk.dir=%s\nflutter.buildMode=release\nflutter.versionName=%s\nflutter.versionCode=%s\n' \
  "$FLUTTER_SDK" "$ANDROID_HOME" "$name" "$code" >android/local.properties
cd android
gradle=("$GRADLE_BIN" "${offline[@]}" --no-daemon --no-build-cache
  -Pocf-store-unsigned=true -Pdisable-abi-filtering=true
  -Ptarget-platform=android-arm64,android-x64
  -Pdart-defines=T0NGX1NUT1JFX0JVSUxEPXRydWU= :app:assembleRelease)
if [[ ${4-} == --online ]]; then
  # Only the ordinary hosted online APK shares the exact 429 retry policy.
  # Offline F-Droid reproduction never waits on or accesses a repository.
  bash "$root/packaging/retry-gradle-maven-429.sh" "${gradle[@]}"
else
  "${gradle[@]}"
fi
cd "$root"
apk=build/app/outputs/flutter-apk/app-release.apk
test -f "$apk"
tools="$ANDROID_HOME/build-tools/36.0.0"
badging=$("$tools/aapt2" dump badging "$apk")
first_line=${badging%%$'\n'*}
[[ $first_line == "package: name='org.ocfproject.ocf' versionCode='$code' versionName='$name' "* ]]
grep -Fx "native-code: 'arm64-v8a' 'x86_64'" <<<"$badging"
"$tools/zipalign" -c -P 16 4 "$apk"
if "$tools/apksigner" verify "$apk" >/dev/null 2>&1; then
  echo 'Unexpected signed APK.' >&2
  exit 1
fi
sha256sum "$apk"
