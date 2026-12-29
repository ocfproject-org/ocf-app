#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Staged real KVM migration QA. No production signer, publish or appliance access.
set -euo pipefail
umask 077
[[ ${GITHUB_ACTIONS:-} == true ]]
root=$(cd "$(dirname "$0")/.." && pwd -P)
base=c5ab9dd91b9a76af284619127d11f6d576ae97aa
labs=e087e8bd49fe42efd0a73740ace7cf31abdb8ba2
[[ $# == 3 && ( $1 == --build || $1 == --guest ) && $2 =~ ^[a-f0-9]{40}$ ]]
mode=${1#--}; source=$2; producer=$(realpath -e "$3")
[[ ! ${OCF_HELD_PR_READ_TOKEN+x} && ! ${GITHUB_TOKEN+x} && ! ${GH_TOKEN+x} ]] || { echo 'Held: credential unexpectedly inherited by native work'; exit 1; }
[[ $(git -C "$root" rev-parse HEAD) == "$source" && $(git -C "$producer" rev-parse HEAD) == "$labs" ]]
[[ $(git -C "$root" rev-parse "$base^{tree}") == 5e14185c40089a414ec32a8beac3d89dadb856d4 ]]
git -C "$root" merge-base --is-ancestor "$base" "$source"
# Exact c5 product unchanged; if another lane changes source, explicitly review
# and update this pinned base rather than silently accepting an unrelated diff.
changed=$(git -C "$root" diff --name-only "$base" "$source")
[[ -n $changed ]]
# Only the independently reviewed TV diagnostic patch 36883d15… may also be
# present. Verify exact c5-derived resulting blobs AND file mode, all-or-none.
# This does not admit arbitrary edits to those paths or any new TV product file.
tv_changed=0
verify_tv_blob(){
 local path=$1 blob=$2
 [[ $(git -C "$root" ls-tree "$source" -- "$path") == "100644 blob $blob"$'\t'"$path" ]] || { echo 'Held: TV diagnostic file differs from exact reviewed blob'; exit 1; }
 tv_changed=$((tv_changed+1))
}
while IFS= read -r path; do
 case "$path" in
  .github/workflows/guided-android-migration-qualification.yml|packaging/route-guided-native-proof.py|packaging/tests/test_guided_native_proof_route.py|packaging/guided_android_migration_fixture.py|packaging/build-labs-migration-hosted-qa.sh|packaging/run-android-migration-hosted-qa.sh|packaging/guided-hosted-isolated-netns.sh|packaging/guided-android-migration-qa.py|packaging/tests/test_guided_android_migration_qa.py|docs/GUIDED_ANDROID_MIGRATION_QUALIFICATION_HELD.md) ;;
  packaging/tests/test_tv_disposable_recon.py) verify_tv_blob "$path" b1bd3c40200a7c8b5b99c0bec53bd37ac684d30d;;
  packaging/tv_disposable_dpad_qa.py) verify_tv_blob "$path" 9a2c96a0d80b06dfc8c8bbcf9851c4f3cb7c3fec;;
  packaging/tv_disposable_recon.py) verify_tv_blob "$path" 947beef98fd20542e48f2b00728b38c5997202e6;;
  *) echo 'Held: product or unrelated file differs from reviewed c5'; exit 1;;
 esac
done <<< "$changed"
[[ $tv_changed == 0 || $tv_changed == 3 ]] || { echo 'Held: partial reviewed TV diagnostic patch'; exit 1; }
# Recheck the same exact event + fresh nonsecret receipt from the immediate
# preceding live read in its own token-only workflow step. No API or credential
# in this build/guest process. The live read is still required at both boundaries.
cd "$root"; python3 packaging/route-guided-native-proof.py --expect-platform android-migration --check-migration-phase-proof "$mode"
: "${RUNNER_TEMP:?}" "${ANDROID_HOME:?}" "${FLUTTER_SDK:?}" "${GRADLE_BIN:?}"
[[ $(id -u) != 0 && -c /dev/kvm && -r /dev/kvm && -w /dev/kvm ]]
[[ -z ${OCF_ANDROID_SIGNING_DIR:-} && -z ${OCF_ANDROID_DIRECT_GITHUB_INSTALL:-} ]]
export OCF_MIGRATION_HOSTED_QA=yes OCF_MIGRATION_RECEIVER_SOURCE="$source"
inputs="$RUNNER_TEMP/guided-migration-inputs"
evidence="$RUNNER_TEMP/guided-migration-evidence"
build_ready(){ printf 'Producer=%s\nReceiver=%s\nRun=%s\nAttempt=%s\n' "$labs" "$source" "$GITHUB_RUN_ID" "$GITHUB_RUN_ATTEMPT"; }
cleanup_inputs(){ rc=$?; trap - EXIT; if [[ $mode == guest || $rc != 0 ]]; then rm -rf -- "$inputs"; fi; exit "$rc"; }
if [[ $mode == build ]]; then
[[ ! -e $inputs && ! -L $inputs && ! -e $evidence && ! -L $evidence ]]
mkdir -m700 "$inputs" "$evidence"
trap cleanup_inputs EXIT
printf 'Producer=%s\nReceiver=%s\nReceiver reviewed product base=%s\nScope=staged single Stillwater audio scene; not full migration or release admission\n' "$labs" "$source" "$base" > "$evidence/scope.txt"
PYTHONDONTWRITEBYTECODE=1 /usr/bin/python3 -m unittest discover -s packaging/tests -p test_guided_android_migration_qa.py
bash "$root/packaging/build-labs-migration-hosted-qa.sh" --execute-hosted-qa "$producer" "$inputs/labs" > "$evidence/labs-build.log" 2>&1
mkdir "$inputs/ordinary-source"
git -C "$root" archive "$source" | tar -xf - -C "$inputs/ordinary-source"
export SOURCE_DATE_EPOCH=$(git -C "$root" show -s --format=%ct "$source")
work="$inputs/ordinary-source"
[[ $(sha256sum "$work/CHANGELOG.md" | cut -d' ' -f1) == $(git -C "$root" show "$source:CHANGELOG.md" | sha256sum | cut -d' ' -f1) ]]
bash "$work/packaging/stage-android-projectm.sh" "$inputs/ordinary-native" x64 --fetch > "$evidence/ordinary-native.log" 2>&1
bash "$work/packaging/build-android-eyes-open-preview.sh" "$work" "$inputs/ordinary-native" 0.1.0-alpha.990022 990022 x64 --guided-qualification > "$evidence/ordinary-build.log" 2>&1
# Verify exact packaged native provenance after AGP's deterministic strip.
python3 - "$inputs" "$ANDROID_HOME" <<'PY' > "$evidence/ordinary-native-strip-proof.txt"
from pathlib import Path
from zipfile import ZipFile
import hashlib,subprocess,sys
p,sdk=map(Path,sys.argv[1:]);root=p/'ordinary-source';base=root/'build/app/intermediates';strip=sdk/'ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip';out=p/'ordinary-strip';out.mkdir();h=lambda b:hashlib.sha256(b).hexdigest()
with ZipFile(root/'build/app/outputs/flutter-apk/app-release.apk') as z:
 for f in sorted((p/'ordinary-native/libs/x86_64').glob('*.so')):
  raw=f.read_bytes();merged=(base/'merged_native_libs/release/mergeReleaseNativeLibs/out/lib/x86_64'/f.name).read_bytes();assert raw==merged
  subprocess.run([strip,'--strip-unneeded','-o',out/f.name,f],check=True)
  det=(out/f.name).read_bytes();agp=(base/'stripped_native_libs/release/stripReleaseDebugSymbols/out/lib/x86_64'/f.name).read_bytes();assert det==agp==z.read('lib/x86_64/'+f.name)
  print(f.name,h(raw),h(det),'exact')
 assert len(list(out.glob('*.so')))==4
PY
python3 "$root/packaging/guided_android_migration_fixture.py" fixture "$inputs/fixtures" > "$evidence/fixture-receipt.json"
tools="$ANDROID_HOME/build-tools/36.0.0"
key="$inputs/disposable.p12"; pass=$(openssl rand -hex 16)
keytool -genkeypair -storetype PKCS12 -keystore "$key" -storepass "$pass" -keypass "$pass" -alias qa -keyalg RSA -keysize 2048 -validity 2 -dname 'CN=OCF Disposable Migration QA' >/dev/null 2>&1
for pair in labs ordinary; do
 if [[ $pair == labs ]]; then apk="$inputs/labs/exact-source/build/app/outputs/flutter-apk/app-release.apk"; else apk="$work/build/app/outputs/flutter-apk/app-release.apk"; fi
 if "$tools/apksigner" verify "$apk" >/dev/null 2>&1; then echo 'Unexpected signature'; exit 1; fi
 sha256sum "$apk" >> "$evidence/package-hashes.txt"
 "$tools/apksigner" sign --ks "$key" --ks-key-alias qa --ks-pass "pass:$pass" --key-pass "pass:$pass" --out "$inputs/$pair-qa.apk" "$apk"
 "$tools/apksigner" verify --print-certs "$inputs/$pair-qa.apk" >> "$evidence/disposable-certs.txt"
 sha256sum "$inputs/$pair-qa.apk" >> "$evidence/package-hashes.txt"
done
rm -f -- "$key"; unset pass
# Keep only disposable inputs on this runner for the immediately following
# separately live-authorized guest step; no signer or token survives the build.
(cd "$inputs" && sha256sum labs-qa.apk ordinary-qa.apk > signed-pair.sha256)
build_ready > "$inputs/build-ready.txt"
exit 0
fi
[[ -d $inputs && ! -L $inputs && -O $inputs && -d $evidence && ! -L $evidence && -O $evidence ]]
trap cleanup_inputs EXIT
[[ ! -e $inputs/disposable.p12 && ! -L $inputs/disposable.p12 ]]
[[ -f $inputs/build-ready.txt && ! -L $inputs/build-ready.txt && -f $inputs/signed-pair.sha256 && ! -L $inputs/signed-pair.sha256 ]]
[[ $(cat "$inputs/build-ready.txt") == "$(build_ready)" ]] || { echo 'Held: disposable build phase receipt mismatch'; exit 1; }
[[ $(wc -l < "$inputs/signed-pair.sha256") == 2 ]]
[[ $(grep -Ec '^[a-f0-9]{64}  labs-qa[.]apk$' "$inputs/signed-pair.sha256") == 1 && $(grep -Ec '^[a-f0-9]{64}  ordinary-qa[.]apk$' "$inputs/signed-pair.sha256") == 1 ]]
[[ -f $inputs/labs-qa.apk && ! -L $inputs/labs-qa.apk && -f $inputs/ordinary-qa.apk && ! -L $inputs/ordinary-qa.apk ]]
(cd "$inputs" && sha256sum --strict -c signed-pair.sha256)
# Live marker was verified in the adjacent dedicated token-only step; exact
# event/source/run/phase/freshness rechecked above, then guest isolation.
# Keep the guest program separate from its stdin. An adb/shell child may
# consume stdin; a streaming bash -s program can then silently end early.
guest_program="$inputs/guest-program.sh"
[[ ! -e $guest_program && ! -L $guest_program ]]
(set -o noclobber; cat > "$guest_program") <<'GUEST'
set -euo pipefail
umask 077
root=$1; inputs=$2; evidence=$3
# Helper has already raised lo and irrevocably dropped root/capabilities.
ns=$(readlink /proc/self/ns/net)
[[ $(id -u) == "$OCF_QA_RUNNER_UID" && $(id -g) == "$OCF_QA_RUNNER_GID" && $(id -u) != 0 && $ns == "$OCF_QA_NETNS" && $ns != "$OCF_QA_HOST_NETNS" ]]
[[ $(grep -Ec '^Cap(Inh|Prm|Eff|Bnd|Amb):[[:space:]]*0+$' /proc/self/status) == 5 ]]
grep -Eq '^NoNewPrivs:[[:space:]]*1$' /proc/self/status
[[ $(ip -o link show | wc -l) == 1 && -z $(ip -4 route show default) && -z $(ip -6 route show default) && -r /dev/kvm && -w /dev/kvm ]]
ip -o link show dev lo >/dev/null
printf 'namespace=%s\nhost_namespace=%s\nuid=%s\ngid=%s\n' "$ns" "$OCF_QA_HOST_NETNS" "$(id -u)" "$(id -g)" > "$evidence/network-isolation.txt"; ip -brief addr >> "$evidence/network-isolation.txt"; grep -E '^(Cap(Inh|Prm|Eff|Bnd|Amb)|NoNewPrivs):' /proc/self/status >> "$evidence/network-isolation.txt"
export HOME="$inputs/guest-home" ANDROID_USER_HOME="$inputs/guest-home/.android" ANDROID_EMULATOR_HOME="$inputs/guest-home/.android" ANDROID_AVD_HOME="$inputs/guest-avd"
export ANDROID_ADB_SERVER_PORT=5049 ADB_SERVER_SOCKET=tcp:127.0.0.1:5049 ADB_MDNS_AUTO_CONNECT=0
mkdir -m700 "$HOME" "$ANDROID_AVD_HOME"
adb="$ANDROID_HOME/platform-tools/adb"
"$adb" -P 5049 --one-device OCF_MIGRATION_NO_PHYSICAL_USB_DEVICE start-server
[[ -z $("$adb" -P 5049 devices | tail -n +2 | sed '/^$/d') ]]
printf 'no\n' | "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" create avd -n ocf_guided_migration_qa -k 'system-images;android-35;google_apis;x86_64' -d pixel_6
"$ANDROID_HOME/emulator/emulator" -accel-check > "$evidence/kvm-check.txt"
gpu=swiftshader_indirect
if "$ANDROID_HOME/emulator/emulator" -help-gpu 2>&1 | grep -Eq '^[[:space:]]+swiftshader[[:space:]]'; then gpu=swiftshader; fi
"$ANDROID_HOME/emulator/emulator" -avd ocf_guided_migration_qa -port 5568 -no-window -no-audio -no-boot-anim -no-snapshot -no-metrics -gpu "$gpu" -feature -Vulkan -accel on -memory 4096 -cores 2 > "$inputs/emulator.log" 2>&1 &
emu=$!
cleanup(){ rc=$?; trap - EXIT; [[ ! -e $inputs/emulator.log ]] || tail -80 "$inputs/emulator.log" > "$evidence/emulator-bounded.log"; "$adb" -P 5049 -s emulator-5568 emu kill >/dev/null 2>&1 || true; kill "$emu" 2>/dev/null || true; wait "$emu" 2>/dev/null || true; "$adb" -P 5049 kill-server || true; exit "$rc"; }
trap cleanup EXIT
ready=false
for _ in $(seq 1 120); do
 kill -0 "$emu" || exit 1
 if [[ $(timeout 5 "$adb" -P 5049 -s emulator-5568 shell getprop sys.boot_completed 2>/dev/null | tr -d '\r') == 1 && $(timeout 5 "$adb" -P 5049 -s emulator-5568 shell service check package 2>/dev/null | tr -d '\r') == 'Service package: found' && $(timeout 5 "$adb" -P 5049 -s emulator-5568 shell service check activity 2>/dev/null | tr -d '\r') == 'Service activity: found' ]]; then ready=true; break; fi
 sleep 2
done
[[ $ready == true ]]
[[ $("$adb" -P 5049 devices | tail -n +2 | sed '/^$/d' | cut -f1,2) == $'emulator-5568\tdevice' && $("$adb" -P 5049 -s emulator-5568 emu avd name | head -1 | tr -d '\r') == ocf_guided_migration_qa ]]
timeout 35m /usr/bin/python3 "$root/packaging/guided-android-migration-qa.py" "$inputs" "$evidence" "$ns"
GUEST
[[ -f $guest_program && ! -L $guest_program && -O $guest_program ]]
[[ $(/usr/bin/stat -c '%a' -- "$guest_program") == 600 ]]
/bin/bash -n "$guest_program"
bash "$root/packaging/guided-hosted-isolated-netns.sh" --run "$root" "$inputs" "$evidence" <<'LAUNCHER'
exec /bin/bash --noprofile --norc "$2/guest-program.sh" "$1" "$2" "$3" </dev/null
LAUNCHER
# Exit status alone never qualifies the guest. Validate bounded actual runtime
# evidence while the signed inputs/exports still exist, before cleanup.
timeout 2m /usr/bin/python3 "$root/packaging/guided-android-migration-qa.py" --verify-evidence "$inputs" "$evidence" "$source"
