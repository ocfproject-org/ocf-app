#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Explicit QA-only native television targets. No Store API, signing material,
# public installers, or changes to the existing iOS/macOS builds.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
out="${1:?Provide an empty owned QA directory}"
test "$(uname -s)" = Darwin
test "$(uname -m)" = arm64
mkdir -p "$out"
test -z "$(ls -A "$out")"
mkdir "$out/evidence"
evidence="$out/evidence"
# Expose the actual SDK/compiler error if a step fails, in addition to the
# read-only evidence artifact. This workflow has no credentials to disclose.
report_failure() {
  for log in "$evidence"/configure-*.txt "$evidence"/build-*.txt "$evidence"/swift-link-*.txt; do
    if [[ -f "$log" ]]; then
      printf '\n--- %s ---\n' "$(basename "$log")"
      tail -35 "$log"
    fi
  done
}
trap report_failure ERR
xcodebuild -version > "$evidence/xcode.txt"
cmake --version > "$evidence/cmake.txt"
git -C "$root" rev-parse HEAD > "$evidence/source.txt"
for sdk_name in appletvos appletvsimulator; do
  sdk="$(xcrun --sdk "$sdk_name" --show-sdk-path)"
  build="$out/native-$sdk_name"
  # Device SDK and Simulator SDK are independently compiled and linked.
  cmake -S "$root/native" -B "$build" -G "Unix Makefiles" \
    -DCMAKE_SYSTEM_NAME=tvOS \
    -DCMAKE_OSX_SYSROOT="$sdk" \
    -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
    -DCMAKE_BUILD_TYPE=Release -DOCF_APPLE_STATIC_ENGINE=ON \
    > "$evidence/configure-$sdk_name.txt" 2>&1
  cmake --build "$build" --target ocf_engine --parallel 4 \
    > "$evidence/build-$sdk_name.txt" 2>&1
  test -f "$build/libocf_engine.a"
  test -f "$build/third_party/libflac/libocf_flac.a"
  # The SwiftUI proof links the existing C ABI, not a second audio engine.
  # No app is packaged for the device SDK: only an unsigned link receipt.
  target=arm64-apple-tvos17.0
  if [[ "$sdk_name" == appletvsimulator ]]; then
    target="$target-simulator"
    app="$out/OCFTVNativeProof.app"
    mkdir "$app"
    executable="$app/OCFTVNativeProof"
  else
    executable="$out/OCFTVNativeProof-device-link"
  fi
  xcrun --sdk "$sdk_name" swiftc -swift-version 5 -parse-as-library \
    -sdk "$sdk" -target "$target" \
    -import-objc-header "$root/native/engine.h" \
    "$root/tvos/qa/TVNativeProof.swift" \
    -Xlinker -force_load -Xlinker "$build/libocf_engine.a" \
    "$build/third_party/libflac/libocf_flac.a" \
    -lc++ -framework CoreFoundation -framework CoreAudio \
    -framework AudioToolbox -framework AVFoundation \
    -o "$executable" > "$evidence/swift-link-$sdk_name.txt" 2>&1
  xcrun vtool -show-build "$executable" > "$evidence/platform-$sdk_name.txt"
  if [[ "$sdk_name" == appletvsimulator ]]; then
    grep -Ei 'platform[[:space:]]+TVOSSIMULATOR([[:space:]]|$)' "$evidence/platform-$sdk_name.txt"
  else
    grep -Ei 'platform[[:space:]]+TVOS([[:space:]]|$)' "$evidence/platform-$sdk_name.txt"
  fi
  for symbol in ocf_engine_new ocf_play_recording ocf_track_elapsed ocf_pause ocf_track_seek ocf_resume ocf_stop; do
    nm -gU "$executable" | grep -E "[[:space:]]_${symbol}$" >> "$evidence/exports-$sdk_name.txt"
  done
done
# A real Simulator .app uses only the bundled public synthetic test fixture.
cp "$root/tvos/qa/Info.plist" "$app/Info.plist"
plutil -lint "$app/Info.plist"
python3 - "$root/tool/fixtures/apple-stereo-2s.flac.b64" "$app/TVProofStereo.flac" <<'PY'
import base64, hashlib, pathlib, sys
raw = base64.b64decode(pathlib.Path(sys.argv[1]).read_bytes())
assert hashlib.sha256(raw).hexdigest() == "f98be7e1285dd41fa73e65fac30ae1a96a88fc4ef2b1894c5c9351c39e420491"
pathlib.Path(sys.argv[2]).write_bytes(raw)
PY
# Select an installed compatible runtime; create a uniquely owned simulator.
# If it is not available, preserve actual SDK receipts and fail closed.
xcrun simctl list -j runtimes > "$out/runtimes.json"
xcrun simctl list -j devicetypes > "$out/devicetypes.json"
read -r runtime type < <(python3 - "$out/runtimes.json" "$out/devicetypes.json" <<'PY'
import json, pathlib, sys
runtimes = json.loads(pathlib.Path(sys.argv[1]).read_text())["runtimes"]
available = [r for r in runtimes if r["isAvailable"] and r["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.tvOS-")]
available.sort(key=lambda r: tuple(int(x) for x in r["version"].split(".")), reverse=True)
types = json.loads(pathlib.Path(sys.argv[2]).read_text())["devicetypes"]
options = [t for t in types if "Apple TV" in t["name"]]
matching = [t for t in options if "1080p" in t["name"] and "3rd generation" in t["name"]]
if not available or not options:
    raise SystemExit("No installed compatible Apple TV Simulator runtime/device type")
print(available[0]["identifier"], (matching or options)[0]["identifier"])
PY
)
device="$(xcrun simctl create "OCF TV native proof ${GITHUB_RUN_ID:-local}-$RANDOM" "$type" "$runtime")"
cleanup() {
  xcrun simctl shutdown "$device" >/dev/null 2>&1 || true
  xcrun simctl delete "$device" >/dev/null 2>&1 || true
}
trap cleanup EXIT
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$app"
bundle=org.ocfproject.ocf.tvos.qa
xcrun simctl launch "$device" "$bundle" --ocf-tvos-native-selftest
data="$(xcrun simctl get_app_container "$device" "$bundle" data)"
receipt="$data/Library/Caches/OCFTVNativeProof.txt"
for i in $(seq 1 90); do
  [[ -r "$receipt" ]] && break
  sleep 1
done
test -r "$receipt"
cp "$receipt" "$evidence/runtime-proof.txt"
xcrun simctl io "$device" screenshot "$evidence/simulator-proof.png"
grep -Fx 'PASS native decoder, playback clock, pause, seek, resume, stop' "$evidence/runtime-proof.txt"
xcrun simctl terminate "$device" "$bundle"
echo OCF_TVOS_NATIVE_FEASIBILITY_PASS
