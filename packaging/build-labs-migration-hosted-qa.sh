#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Non-public unsigned exact Labs migration QA only. No release or credential reads.
set -euo pipefail
# QA only, external to the source archive. Do not publish or use a public signer.
[[ $# == 3 && $1 == --execute-hosted-qa ]] || { echo 'Usage: build-labs-migration-qa.sh --execute-hosted-qa EXACT_LABS_CHECKOUT NEW_OWNER_ONLY_WORK_DIR' >&2; exit 2; }
: "${ANDROID_HOME:?}" "${FLUTTER_SDK:?}" "${GRADLE_BIN:?}" "${GRADLE_USER_HOME:?}"
[[ ${GITHUB_ACTIONS:-} == true && ${OCF_MIGRATION_HOSTED_QA:-} == yes ]] || { echo 'Require exclusively routed disposable hosted QA; no publication or real signing.' >&2; exit 2; }
[[ -z ${OCF_ANDROID_SIGNING_DIR:-} && -z ${OCF_ANDROID_DIRECT_GITHUB_INSTALL:-} ]]
repo=$(realpath -e -- "$2")
work=$(realpath -m -- "$3")
revision=e087e8bd49fe42efd0a73740ace7cf31abdb8ba2
[[ $(git -C "$repo" rev-parse HEAD) == "$revision" && $(git -C "$repo" rev-parse HEAD^{tree}) == 7051c60184a86763edb45cc2d9d71820d2f12063 && $(git -C "$repo" rev-parse HEAD^) == ab8289b45f3e7091550af6e7e713939df49b0c0d ]]
[[ $(git -C "$repo" show "$revision:packaging/build-android-visual-labs-rehearsal.sh" | sha256sum | cut -d' ' -f1) == 1badc708c7253b70bc39ff04805de1f381a09b0ab2a4ffd2555f82f7bc025126 ]]
[[ ! -e $work && ! -L $work && $work != *[[:space:]]* ]]
umask 077
mkdir -m700 -- "$work"
root="$work/exact-source"
mkdir -m700 -- "$root"
git -C "$repo" archive "$revision" | tar -xf - -C "$root"
[[ ! -e $root/.git && ! -L $root/.git ]]
export SOURCE_DATE_EPOCH=$(git -C "$repo" show -s --format=%ct "$revision")
[[ $SOURCE_DATE_EPOCH == 1798519437 ]]
# Existing Labs .30 lineage from exact archived changelog, NOT a new release.
version=0.1.0-labs.30
build=5030
platform=android-x64
abis=(x86_64)
[[ -f "$root/android/app/src/stillwater/assets/stillwater/index.html" ]]
python3 "$root/packaging/bundled_changelog.py" "$version" "$root/CHANGELOG.md"
[[ $(git -C "$FLUTTER_SDK" rev-parse HEAD) = ae9b586f34a8443573f82ef57c3bf914a908cbf7 ]]
[[ $("$GRADLE_BIN" --version) == *'Gradle 9.5.0'* ]]
stage="$work/renderer"
# Same measured engine build and pinned projectM; --measured-regular permits x64.
# No locale release payload/marker: this rehearsal exercises English migration only.
bash "$root/packaging/stage-android-projectm.sh" "$stage" x64 --fetch --measured-regular
(cd "$stage" && sha256sum --strict -c SHA256SUMS.txt)
for abi in "${abis[@]}"; do
  python3 "$root/packaging/check_android_visual_labs_engine.py" "$stage/libs/$abi/libocf_engine.so" --require-visual-mix
done
export OCF_LABS_NATIVE_LIBS="$stage/libs" OCF_PROJECTM_NOTICES="$stage/assets"
export CI=true FLUTTER_SUPPRESS_ANALYTICS=true
export OCF_ANDROID_SIGNING_DIR="$work/NO-SIGNING-IDENTITY"
unset OCF_ANDROID_DIRECT_GITHUB_INSTALL
[[ ! -e $OCF_ANDROID_SIGNING_DIR ]]
cd "$root"
python3 "$root/packaging/check-lightweight-assets.py" "$root" --stage
lock=$(sha256sum pubspec.lock)
"$FLUTTER_SDK/bin/flutter" pub get --enforce-lockfile
[[ $(sha256sum pubspec.lock) == "$lock" ]]
printf 'flutter.sdk=%s\nsdk.dir=%s\nflutter.buildMode=release\nflutter.versionName=%s\nflutter.versionCode=%s\n' "$FLUTTER_SDK" "$ANDROID_HOME" "$version" "$build" >android/local.properties
encode() { printf '%s' "$1" | base64 -w0; }
defines="$(encode OCF_PRIVATE_LABS=true),$(encode OCF_LABS_ORIGINAL_MOTION=true),$(encode OCF_LABS_MEASURED_ANALYSIS=true),$(encode OCF_EXPERIMENTAL_VISUAL_SOURCES=true),$(encode OCF_VISUAL_PRACTICE_LABS=true)"
defines+=",$(encode OCF_STILLWATER_LABS=true)"
(cd android && "$GRADLE_BIN" --no-daemon --no-build-cache --max-workers=2 \
  -Pocf-labs-unsigned=true -Pocf-github-labs-installer=true -Pocf-stillwater-labs=true -Pdisable-abi-filtering=true "-Ptarget-platform=$platform" \
  "-Pdart-defines=$defines"  :app:assembleRelease)
apk="$root/build/app/outputs/flutter-apk/app-release.apk"
tools="$ANDROID_HOME/build-tools/36.0.0"
analyzer=${APKANALYZER:-"$ANDROID_HOME/cmdline-tools/latest/bin/apkanalyzer"}
verify=$(mktemp -d)
trap 'rm -rf -- "$verify"' EXIT
"$analyzer" manifest print "$apk" >"$verify/manifest.xml"
python3 "$root/packaging/check-android-installer-manifest.py" --channel github-labs "$verify/manifest.xml"
badging=$("$tools/aapt2" dump badging "$apk")
grep -Fx "application-label:'OCF Labs'" <<<"$badging"
grep -F "versionCode='$build' versionName='$version'" <<<"$badging"
grep -Fx "targetSdkVersion:'36'" <<<"$badging"
"$tools/zipalign" -c -P 16 4 "$apk"
if "$tools/apksigner" verify "$apk" >/dev/null 2>&1; then echo 'Unexpected signature' >&2; exit 1; fi
python3 - "$apk" "$stage" "$verify" "$root" "$ANDROID_HOME" "${abis[@]}" <<'PY'
from pathlib import Path, PurePosixPath
from zipfile import ZipFile
import hashlib,re,subprocess,sys
apk, stage, out, root, sdk, *expected_abis = sys.argv[1:]
strip=Path(sdk,'ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip')
intermediates=Path(root,'build/app/intermediates')
expected = {'libapp.so','libflutter.so','libocf_engine.so','libocf_labs_projectm.so','libprojectM-4.so','libc++_shared.so'}
with ZipFile(apk) as z:
    names = z.namelist()
    assert len(names) == len(set(names)) and z.testzip() is None
    assert not any(PurePosixPath(p).suffix.lower() in {'.milk','.zip','.p12','.jks','.keystore','.pem','.ocfbackup'} for p in names)
    libs = {}
    for name in names:
        m = re.fullmatch(r'lib/([^/]+)/(lib[-+._\w]+\.so)',name)
        if m:
            abi, lib = m.groups()
            libs.setdefault(abi,set()).add(lib)
            if lib in expected - {'libapp.so', 'libflutter.so'}:
                raw=Path(stage,'libs',abi,lib)
                merged=intermediates/'merged_native_libs/release/mergeReleaseNativeLibs/out/lib'/abi/lib
                agp=intermediates/'stripped_native_libs/release/stripReleaseDebugSymbols/out/lib'/abi/lib
                assert raw.read_bytes()==merged.read_bytes(), name
                transformed=Path(out,abi+'-'+lib)
                subprocess.run([str(strip),'--strip-unneeded','-o',str(transformed),str(raw)],check=True)
                exact=transformed.read_bytes()
                assert exact==agp.read_bytes()==z.read(name), name
                print(name,'exact-stage-AGP-strip-APK',hashlib.sha256(raw.read_bytes()).hexdigest(),hashlib.sha256(exact).hexdigest())
            if lib == 'libocf_engine.so':
                file = Path(out,abi,lib)
                file.parent.mkdir(exist_ok=True)
                file.write_bytes(z.read(name))
    assert set(libs) == set(expected_abis) and all(expected <= values for values in libs.values())
    for notice in (Path(stage)/'assets/ocf-eyes-open-notices').iterdir():
        assert z.read('assets/ocf-eyes-open-notices/'+notice.name) == notice.read_bytes()
PY
for abi in "${abis[@]}"; do
  python3 "$root/packaging/check_android_visual_labs_engine.py" "$verify/$abi/libocf_engine.so" --require-visual-mix
done
python3 "$root/packaging/check-lightweight-assets.py" "$root" "$apk" --expect-present
python3 "$root/packaging/check-stillwater-assets.py" "$root" "$apk" --expect-present
python3 - "$root/CHANGELOG.md" "$apk" <<'PYCHANGELOG'
from pathlib import Path
from zipfile import ZipFile
import sys
with ZipFile(sys.argv[2]) as archive:
    assert archive.read("assets/flutter_assets/CHANGELOG.md") == Path(sys.argv[1]).read_bytes()
PYCHANGELOG
# Deliberately no release success marker, no signer or install/upload action.
sha256sum "$apk" > "$work/UNSIGNED-QA-ONLY.sha256"
printf '%s\n' "producer=$revision" "lineage=$version+$build" "abi=x86_64" "scope=non-public English synthetic migration QA only" "release_admission=NO" > "$work/QA-ONLY.txt"
echo 'UNSIGNED_TWO_PACKAGE_MIGRATION_QA_INPUT_ONLY; NOT RELEASE-ELIGIBLE'
