#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Only future explicitly held, owned Intel Simulator. No device or signer.
set -euo pipefail
test "$#" = 7
root="$1"; candidate="$2"; environment="$3"; source="$4"; run="$5"; shard="$6"; output="$7"
test "${GITHUB_ACTIONS:-}" = true
test "${GITHUB_RUN_ATTEMPT:-}" = 1
test "${GITHUB_RUN_ID:-}" = "$run"
test "$(git -C "$root" rev-parse HEAD)" = "$source"
[[ "$shard" =~ ^[0-7]$ ]]
test "$(uname -m)" = x86_64
helper="$root/packaging/ios-projectm-proof/catalog_shard_host.py"
test -d "$output"; test -z "$(ls -A "$output")"
stage=$(mktemp -d "$RUNNER_TEMP/ocf-catalog-shard-$shard.XXXXXXXX")
udid=""
config=""
phase="candidate"
cleanup() {
  rc=$?
  trap - EXIT
  local progress_args=()
  if test -n "$config" && test -f "$config"; then progress_args=(--config "$config"); fi
  if test "$rc" != 0; then
    python3 "$helper" failure "$stage/drive.log" "$source" "$run" "$shard" "$phase" "$output/diagnostic.json" "${progress_args[@]}" || true
  fi
  if [[ "$udid" =~ ^[0-9A-Fa-f]{8}-([0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}$ ]]; then
    if ! python3 - "$udid" <<'PY_CLEAN'
import subprocess,sys
for operation in ('shutdown','delete'):
    try:
        result=subprocess.run(['xcrun','simctl',operation,sys.argv[1]],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=30)
        if operation=='delete' and result.returncode: sys.exit(1)
    except subprocess.TimeoutExpired:
        if operation=='delete': sys.exit(1)
PY_CLEAN
    then
      if test "$rc" = 0; then
        rc=1
        python3 "$helper" failure "$stage/drive.log" "$source" "$run" "$shard" cleanup "$output/diagnostic.json" "${progress_args[@]}" || true
      fi
    fi
  fi
  exit "$rc"
}
trap cleanup EXIT
mkdir "$stage/app"
python3 "$helper" extract "$candidate" "$stage/app" "$source" "$run" "$environment"
app="$stage/app/Runner.app"
candidate_receipt="$candidate/candidate.json"
runtime=$(python3 - "$candidate_receipt" <<'PY'
import json,sys
print(json.load(open(sys.argv[1]))['environment']['runtime'])
PY
)
# Compile the exact independent sorter before starting the real guest.
# The installation-only preflight does not seal a native manifest.
if test "${OCF_CATALOG_INSTALL_ONLY:-0}" != 1; then
  python3 - "$root/packaging/ios-projectm-proof/catalog-shard-sort.swift" "$stage/catalog-shard-sort" <<'PY_SORT'
import subprocess,sys
subprocess.run(['xcrun','swiftc',sys.argv[1],'-o',sys.argv[2]],check=True,timeout=120)
PY_SORT
  sort_sha=$(shasum -a 256 "$stage/catalog-shard-sort" | awk '{print $1}')
fi
phase="simulator"
xcrun simctl list devicetypes -j > "$stage/models.json"
model=$(python3 - "$stage/models.json" <<'PY'
import json,sys
rows=[r['identifier'] for r in json.load(open(sys.argv[1]))['devicetypes'] if r['name']=='iPhone 17']
assert len(rows)==1
print(rows[0])
PY
)
udid=$(xcrun simctl create "OCF-Catalog-Shard-$shard-Disposable" "$model" "$runtime")
[[ "$udid" =~ ^[0-9A-Fa-f]{8}-([0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}$ ]]
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b
bundle=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")
test "$bundle" = org.ocfproject.ocfPreview
phase="install"
xcrun simctl install "$udid" "$app"
installed=$(xcrun simctl get_app_container "$udid" "$bundle" app)
container=$(xcrun simctl get_app_container "$udid" "$bundle" data)
test -n "$installed"; test -n "$container"
python3 "$helper" installed "$installed" "$candidate_receipt" --reference "$app" --diagnostic "$output/install-identity.json"
# Build-side single owned install preflight only. No shard receipt or native claim.
if test "${OCF_CATALOG_INSTALL_ONLY:-0}" = 1; then
  test "$shard" = 0
  phase="install-preflight-complete"
  exit 0
fi
config=$(python3 "$helper" configure "$container" "$udid" "$shard" "$candidate_receipt")
test -f "$config"
phase="driver"
port=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1]); s.close()')
xcrun simctl launch "$udid" "$bundle" --start-paused --enable-checked-mode --verify-entry-points \
  --vm-service-host=127.0.0.1 --vm-service-port="$port" --disable-service-auth-codes
ready=false
for _ in {1..90}; do
  if nc -z 127.0.0.1 "$port"; then ready=true; break; fi
  sleep 1
done
test "$ready" = true
export OCF_PARITY_RECEIPT="$stage/native-response.json"
export OCF_IOS_PROJECTM_RESPONSE_SECONDS=1200
test ! -e "$OCF_PARITY_RECEIPT"
cd "$root"
python3 packaging/ios-projectm-proof/bounded-drive.py --log "$stage/drive.log" --total-seconds 1140 --source "$source" --shard-config "$config" --shard-run "$run" --shard-index "$shard" -- \
  flutter --verbose drive --debug --no-pub --keep-app-running -d "$udid" \
  --use-existing-app="http://127.0.0.1:$port/" --timeout=900 \
  --driver=integration_test/ios_projectm_shard_driver.dart \
  --target=integration_test/ios_projectm_catalog_shard_test.dart
phase="seal"
test "$container" = "$(xcrun simctl get_app_container "$udid" "$bundle" data)"
test "$installed" = "$(xcrun simctl get_app_container "$udid" "$bundle" app)"
python3 "$helper" seal "$OCF_PARITY_RECEIPT" "$config" "$candidate_receipt" "$container" "$installed" 0 "$output/receipt.json" --sort-sha "$sort_sha"
xcrun simctl terminate "$udid" "$bundle"
phase="complete"
