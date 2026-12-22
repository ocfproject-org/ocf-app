#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_OS:-} == Linux ]]
: "${RUNNER_TEMP:?}" "${ANDROID_HOME:?}"
repo=$PWD
scratch=$(mktemp -d "$RUNNER_TEMP/ocf-aosp-installer.XXXXXX")
pid=
cleanup() {
  if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || :; wait "$pid" 2>/dev/null || :; fi
  rm -rf -- "$scratch"
}
trap cleanup EXIT
export ANDROID_AVD_HOME="$scratch/avd" ANDROID_EMULATOR_HOME="$scratch/emulator-home"
mkdir -p "$ANDROID_AVD_HOME" "$ANDROID_EMULATOR_HOME"
tools="$ANDROID_HOME/cmdline-tools/latest/bin"
image='system-images;android-36;default;x86_64'
"$tools/sdkmanager" --install "$image" 'platforms;android-36' 'build-tools;36.0.0' 'ndk;27.1.12297006'
grep -Eq '^Pkg.Revision[[:space:]]*=[[:space:]]*2$' "$ANDROID_HOME/system-images/android-36/default/x86_64/source.properties"
printf 'no\n' | "$tools/avdmanager" create avd -n ocf-disposable-aosp -k "$image" --device pixel_6
emulator="$ANDROID_HOME/emulator/emulator"
# Check the launcher and its selected QEMU runtime before attempting to boot.
for executable in "$emulator" "${emulator%/*}/qemu/linux-x86_64/qemu-system-x86_64"; do
  [[ -x $executable ]] || { echo "Missing emulator binary: $executable" >&2; exit 1; }
  if ! dependencies=$(LD_LIBRARY_PATH="${emulator%/*}/lib64:${emulator%/*}/lib64/qt/lib" ldd "$executable" 2>&1); then
    printf 'Cannot inspect %s:\n%s\n' "$executable" "$dependencies" >&2
    exit 1
  fi
  if grep -q '=> not found' <<<"$dependencies"; then
    printf 'Unresolved runtime dependencies for %s:\n%s\n' "$executable" "$dependencies" >&2
    exit 1
  fi
done
"$emulator" -version
sudo chmod a+rw /dev/kvm
"$emulator" -avd ocf-disposable-aosp -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -accel on -port 5560 > "$scratch/emulator.log" 2>&1 &
pid=$!
adb="$ANDROID_HOME/platform-tools/adb"
a() { "$adb" -s emulator-5560 "$@"; }
for _ in {1..75}; do
  if [[ $(a shell getprop sys.boot_completed 2>/dev/null | tr -d '\r') == 1 ]]; then break; fi
  sleep 2
done
[[ $(a shell getprop ro.build.version.sdk | tr -d '\r') == 36 ]]
if a shell pm path com.android.vending | grep -q '^package:' ||
   a shell pm path com.google.android.gms | grep -q '^package:'; then
  echo 'Not stock AOSP: Google Play packages detected' >&2
  exit 1
fi
a shell getprop ro.build.fingerprint


if [[ ${OCF_AOSP_PUBLIC_RELEASE:-0} == 1 ]]; then
  cd "$scratch"
  package=org.ocfproject.ocf.preview
  signer=768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c
  for ordinal in 245 246; do
    if [[ $ordinal == 245 ]]; then
      arch=arm64-x64
      sha=3f11dfc1dd69b127af114b3c1105c99707320b3df23b41b328150e9b9dcb3392
    else
      arch=x64
      sha=5d4c7adcbae8efcc0eb594af6202b560a54101d605654a7022e37fed43c9845a
    fi
    name="ocf-preview_0.1.0-alpha.${ordinal}_android_$arch.apk"
    curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 "https://github.com/ocfproject-org/ocf-app/releases/download/v0.1.0-alpha.$ordinal/$name" -o "$name"
    printf '%s  %s\n' "$sha" "$name" | sha256sum -c -
    build_tools="$ANDROID_HOME/build-tools/36.0.0"
    test "$("$build_tools/apksigner" verify --print-certs "$name" | grep '^Signer #[0-9]* certificate SHA-256 digest:')" = "Signer #1 certificate SHA-256 digest: $signer"
    "$build_tools/aapt2" dump badging "$name" >"$name.badging"
    grep -F "package: name='$package' versionCode='$((2000+ordinal))' versionName='0.1.0-alpha.$ordinal'" "$name.badging"
    grep -E "^native-code:.*'x86_64'" "$name.badging"
    a push "$name" "/sdcard/Download/OCF-$ordinal.apk"
  done
  export OCF_PROBE_ADB="$adb"
  python3 "$repo/packaging/test/android-aosp-installer/drive_public.py"
  exit
fi

cd "$scratch"
curl --proto '=https' --proto-redir '=https' -fsSL --retry 2 https://services.gradle.org/distributions/gradle-9.5.0-all.zip -o gradle.zip
printf '%s  %s\n' a3c4ba4aca8f0075688b9c5b18939fd28e8cb4357c227da5c1d9f38343791439 gradle.zip | sha256sum -c
unzip -q gradle.zip -d gradle
export JAVA_HOME="$JAVA_HOME_21_X64"
target=app/src/main
src="$target/java/org/ocfproject/ocf/preview"
mkdir -p "$src" "$target/res/xml" "$target/assets" "$target/jniLibs/x86_64"
cat > settings.gradle.kts <<'GRADLE'
pluginManagement { repositories { google(); mavenCentral(); gradlePluginPortal() } }
dependencyResolutionManagement { repositories { google(); mavenCentral() } }
rootProject.name = "DisposableOcfUpdaterProbe"
include(":app")
GRADLE
cat > gradle.properties <<'GRADLE'
android.useAndroidX=true
android.builtInKotlin=false
android.newDsl=false
org.gradle.jvmargs=-Xmx2g -Dfile.encoding=UTF-8
GRADLE
cat > app/build.gradle.kts <<'GRADLE'
plugins { id("com.android.application") version "9.3.1"; id("org.jetbrains.kotlin.android") version "2.4.20" }
val synthetic = providers.gradleProperty("probeVersion").get().toInt()
android {
    namespace = "org.ocfproject.ocf.preview"
    compileSdk = 36
    defaultConfig {
        applicationId = "org.ocfproject.ocf.preview"
        minSdk = 24
        targetSdk = 36
        versionCode = 2000 + synthetic
        versionName = "0.1.0-alpha.$synthetic"
        ndk { abiFilters += "x86_64" }
        buildConfigField("boolean", "OCF_DIRECT_GITHUB_PREVIEW", "true")
    }
    signingConfigs {
        create("synthetic") {
            storeFile = rootProject.file("disposable.p12")
            storePassword = "disposable-test"
            keyAlias = "disposable"
            keyPassword = "disposable-test"
        }
    }
    buildFeatures { buildConfig = true }
    buildTypes { release { signingConfig = signingConfigs.getByName("synthetic") } }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    packaging { jniLibs { useLegacyPackaging = true } }
}
kotlin { compilerOptions { jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 } }
dependencies { implementation("androidx.core:core:1.17.0") }
GRADLE
cp "$repo/android/app/src/main/kotlin/org/ocfproject/ocf/preview/"{InstalledDirectPreview,PreviewApkArchive}.kt "$src/"
cp "$repo/android/app/src/githubPreview/kotlin/org/ocfproject/ocf/preview/PreviewSystemInstaller.kt" "$src/"
cp "$repo/android/app/src/githubPreview/res/xml/ocf_preview_update_paths.xml" "$target/res/xml/"
cp "$repo/android/app/src/githubPreview/AndroidManifest.xml" "$target/AndroidManifest.xml"
cp "$repo/packaging/test/android-aosp-installer/ProbeActivity.kt" "$src/"
sed -i 's/<application>/<application android:label="OCF synthetic update test">\n        <activity android:name=".ProbeActivity" android:exported="true" \/>/' "$target/AndroidManifest.xml"
keytool -genkeypair -alias disposable -storetype PKCS12 -keystore disposable.p12 -storepass disposable-test -keypass disposable-test -keyalg RSA -keysize 2048 -validity 2 -dname 'CN=Disposable OCF test only'
cert=$(keytool -exportcert -alias disposable -keystore disposable.p12 -storepass disposable-test | sha256sum | cut -d' ' -f1)
sed -i "s/768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c/$cert/" "$src/InstalledDirectPreview.kt"
cc="$ANDROID_HOME/ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/x86_64-linux-android24-clang"
for lib in app flutter ocf_engine; do
  printf 'int ocf_fixture(void) { return 42; }' | "$cc" -shared -x c - -Wl,-z,max-page-size=16384 -o "$target/jniLibs/x86_64/lib$lib.so"
done
gradle/gradle-9.5.0/bin/gradle --no-daemon -PprobeVersion=990012 :app:assembleRelease
cp app/build/outputs/apk/release/app-release.apk "$target/assets/synthetic-next.apk"
sha256sum "$target/assets/synthetic-next.apk" | cut -d' ' -f1 > "$target/assets/synthetic-next.sha"
gradle/gradle-9.5.0/bin/gradle --no-daemon -PprobeVersion=990011 :app:assembleRelease
a shell input keyevent KEYCODE_WAKEUP
a shell wm dismiss-keyguard
a install app/build/outputs/apk/release/app-release.apk
# All subsequent launches and actions are normal visible UI, not installer APIs.
export OCF_PROBE_ADB="$adb"
python3 "$repo/packaging/test/android-aosp-installer/drive.py"
