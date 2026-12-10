#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
fixture=$(cd -- "$(dirname -- "$0")" && pwd)
sdk=${ANDROID_SDK_ROOT:-${ANDROID_HOME:-"$HOME/Android/Sdk"}}
bt="$sdk/build-tools/36.0.0"
android="$sdk/platforms/android-36/android.jar"
out=${1:?Provide a path for a new test-only APK}
out=$(realpath -m -- "$out")
test ! -e "$out" || { echo "Will not overwrite $out" >&2; exit 1; }
test -d "$(dirname "$out")" || { echo "Create the output directory first." >&2; exit 1; }
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/classes" "$scratch/dex"
javac --release 8 -cp "$android" -d "$scratch/classes" "$fixture/TrimDocuments.java"
"$bt/d8" --lib "$android" --min-api 23 --output "$scratch/dex" \
  "$scratch/classes/org/ocfproject/test/trimfixture/TrimDocuments.class"
"$bt/aapt2" link -I "$android" --manifest "$fixture/AndroidManifest.xml" -o "$scratch/unsigned.apk"
(cd "$scratch/dex"; zip -q "$scratch/unsigned.apk" classes.dex)
"$bt/zipalign" -f -p 4 "$scratch/unsigned.apk" "$scratch/aligned.apk"
keytool -genkeypair -keystore "$scratch/disposable.p12" -storetype PKCS12 \
  -storepass android -keypass android -alias fixture-only -keyalg RSA \
  -keysize 2048 -validity 30 -dname 'CN=Disposable OCF Android Picker Fixture' >/dev/null
"$bt/apksigner" sign --ks "$scratch/disposable.p12" --ks-pass pass:android \
  --out "$scratch/signed.apk" "$scratch/aligned.apk"
"$bt/apksigner" verify "$scratch/signed.apk"
test "$("$bt/aapt2" dump packagename "$scratch/signed.apk")" = org.ocfproject.test.trimfixture
cp -n -- "$scratch/signed.apk" "$out"
printf 'Verified test fixture APK: %s\n' "$out"
