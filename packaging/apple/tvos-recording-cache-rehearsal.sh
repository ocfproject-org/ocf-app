#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Development only. Prepare source proof; no signing, provider or uploaded content.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
out="${1:?Empty owned native proof directory}"
test "$(uname -s)" = Darwin
test "$(uname -m)" = arm64
mkdir -p "$out"
test -z "$(ls -A "$out")"
mkdir "$out/evidence"
evidence="$out/evidence"
git -C "$root" rev-parse HEAD > "$evidence/source.txt"
python3 "$root/tvos/product/project_recordings.py" --check > "$evidence/recording-metadata.txt"
xcrun --sdk macosx swiftc -parse-as-library \
  "$root/tvos/product/TVRecordingCache.swift" "$root/tvos/product/TVRecordingTransfer.swift" \
  "$root/tvos/product/Tests/RecordingCache/main.swift" -o "$out/recording-cache-test"
# Preserve exact native model phase/errors in its bounded evidence on failure.
"$out/recording-cache-test" "$root/tvos/product/Resources/Recordings.json" > "$evidence/cache-model.txt" 2>&1 || {
  rc=$?; cat "$evidence/cache-model.txt"; exit "$rc";
}
# Preserve and rerun the original four real product tests and native SDK
# builds; no relaxation of the existing native visual/catalog gates.
# Keep raw nested stdout outside the uploaded evidence. Copy only the actual
# bounded compiler witness and a fixed status on failure; preserve exit code.
set +e
bash "$root/packaging/apple/tvos-product-rehearsal.sh" "$out/prior-product" > "$out/prior-product.log" 2>&1
prior_status=$?
set -e
if [[ "$prior_status" -ne 0 ]]; then
  printf 'FAIL prior product rehearsal (exit %d); native gate remains terminal.\n' "$prior_status" > "$evidence/prior-product.txt" || true
  diagnostics="$out/prior-product/evidence/compiler-diagnostics.json"
  if [[ -f "$diagnostics" && ! -L "$diagnostics" ]]; then
    cp "$diagnostics" "$evidence/prior-product-diagnostics.json" || true
  fi
  exit "$prior_status"
fi
# Keep the actual prior success marker, rather than inferring success from a
# possibly incomplete log or substituting any of the original native gates.
grep -Fx 'OCF_TVOS_PRODUCT_REHEARSAL_PASS' "$out/prior-product.log" > "$evidence/prior-product.txt"
for sdk in appletvos appletvsimulator; do
  app="$out/prior-product/product-$sdk/OCFTVProduct.app"
  cmp "$root/tvos/product/Resources/Recordings.json" "$app/Recordings.json"
  executable="$app/OCFTVProduct"
  for symbol in ocf_play_recording ocf_track_elapsed ocf_track_duration ocf_track_seek ocf_track_seek_state; do
    nm -gU "$executable" | grep -E "[[:space:]]_${symbol}$" >> "$evidence/recording-exports-$sdk.txt"
  done
  test ! -e "$app/embedded.mobileprovision"
done
# The extra Debug-only synthetic fixture has its own disposable Simulator.
xcrun simctl list -j runtimes > "$out/runtimes.json"
xcrun simctl list -j devicetypes > "$out/devicetypes.json"
read -r runtime type < <(python3 - "$out/runtimes.json" "$out/devicetypes.json" <<'PY'
import json,pathlib,sys
r=[x for x in json.loads(pathlib.Path(sys.argv[1]).read_text())["runtimes"]
   if x["isAvailable"] and x["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.tvOS-")]
r.sort(key=lambda x:tuple(int(y) for y in x["version"].split(".")),reverse=True)
t=[x for x in json.loads(pathlib.Path(sys.argv[2]).read_text())["devicetypes"] if "Apple TV" in x["name"]]
preferred=[x for x in t if "1080p" in x["name"] and "3rd generation" in x["name"]]
assert r and t
print(r[0]["identifier"],(preferred or t)[0]["identifier"])
PY
)
device="$(xcrun simctl create "OCF TV recording cache ${GITHUB_RUN_ID:-local}-$RANDOM" "$type" "$runtime")"
cleanup() { xcrun simctl shutdown "$device" >/dev/null 2>&1 || true; xcrun simctl delete "$device" >/dev/null 2>&1 || true; }
trap cleanup EXIT
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
native="$out/prior-product/native-appletvsimulator"
xcodebuild -project "$root/tvos/product/OCFTVProduct.xcodeproj" -scheme OCFTVProduct -sdk appletvsimulator \
  -destination "platform=tvOS Simulator,id=$device" -configuration Debug \
  -derivedDataPath "$out/recording-derived" -resultBundlePath "$out/recording-results.xcresult" \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -only-testing:OCFTVRemoteTests/TVRemoteTests/testVerifiedRecordingCacheAndRemotePlayback \
  -test-timeouts-enabled YES -default-test-execution-time-allowance 300 -maximum-test-execution-time-allowance 420 \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO \
  "OCF_ENGINE_LIB=$native/libocf_engine.a" "OCF_FLAC_LIB=$native/third_party/libflac/libocf_flac.a" \
  test > "$evidence/recording-remote-test.txt" 2>&1 || { tail -90 "$evidence/recording-remote-test.txt"; exit 1; }
xcrun xcresulttool get test-results summary --path "$out/recording-results.xcresult" > "$evidence/recording-summary.json"
python3 - "$evidence/recording-summary.json" <<'PY'
import json,sys
r=json.load(open(sys.argv[1]))
assert r["passedTests"]==1 and r["failedTests"]==0 and r["skippedTests"]==0
PY
printf 'PASS existing native product gates, pinned recording metadata, Swift cache model, real TV Simulator synthetic offline cache and remote playback\n' > "$evidence/recording-product-receipt.txt"
echo OCF_TVOS_RECORDING_CACHE_REHEARSAL_PASS
