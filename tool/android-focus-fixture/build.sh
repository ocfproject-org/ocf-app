#!/usr/bin/env bash
set -euo pipefail
source_dir=$(cd "$(dirname "$0")" && pwd)
out=$1
mkdir -p "$out"/{classes,dex}
cd "$out"
sdk=${ANDROID_HOME:?}
bt="$sdk/build-tools/36.0.0"
jar="$sdk/platforms/android-36/android.jar"
javac --release 8 -cp "$jar" -d classes "$source_dir/Probe.java"
"$bt/d8" --min-api 26 --lib "$jar" --output dex classes/org/ocfproject/test/focus/Probe*.class
"$bt/aapt2" link -I "$jar" --manifest "$source_dir/AndroidManifest.xml" -o unsigned.apk
zip -j unsigned.apk dex/classes.dex >/dev/null
"$bt/zipalign" -p 4 unsigned.apk aligned.apk
# A unique throwaway certificate for the fixture only, never a project signer.
keytool -genkeypair -noprompt -storepass synthetictest -keypass synthetictest -alias probe \
  -dname CN=OCF-Test-Only -keyalg RSA -keysize 2048 -validity 15 -keystore probe.p12 >/dev/null 2>&1
"$bt/apksigner" sign --ks probe.p12 --ks-pass pass:synthetictest --out probe.apk aligned.apk
"$bt/apksigner" verify probe.apk
