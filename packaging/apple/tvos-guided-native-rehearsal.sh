#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Held, unsigned, source-derived guided native proof. No installation on a real
# device, no private media, no signing, publication, or ordinary release.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
payload="${1:?Exact approved source-derived payload directory}"
out="${2:?Fresh owned native proof directory}"
test "$(uname -s)" = Darwin
test "$(uname -m)" = arm64
test "$(git -C "$root" rev-parse HEAD)" = "${REVIEWED_HEAD:?Exact reviewed head required}"
mkdir -p "$out"; test -z "$(ls -A "$out")"; mkdir "$out/evidence"
evidence="$out/evidence"
printf '%s\n' "$REVIEWED_HEAD" > "$evidence/source.txt"
python3 - "$root" "$payload" <<'PY'
import hashlib,pathlib,re,sys,json
root,payload=map(pathlib.Path,sys.argv[1:]);source=(root/'tvos/product/TVGuidedNativeData.swift').read_text();expected=re.search(r'static let manifestSHA = "([0-9a-f]{64})"',source)[1]
raw=(payload/'Manifest.json').read_bytes();assert hashlib.sha256(raw).hexdigest()==expected
assert json.loads(raw)['currentRegularSource']=='e6ab991f6f7e77339f2645d4cd07ebf8e4290fce'
print('Exact source payload manifest verified before native work',expected)
PY
# Real pinned Xcode Swift parser preflight before the expensive native gate.
# Parse all product + test files under both actual tvOS target conditions;
# this catches lexical/source grammar only, never substitutes for SDK builds,
# actual Apple Swift model execution, prior native remote tests or smoke.
for sdk in appletvos appletvsimulator; do
  sdkroot="$(xcrun --sdk "$sdk" --show-sdk-path)"
  target=arm64-apple-tvos17.0
  if [[ "$sdk" == appletvsimulator ]]; then target+=-simulator; fi
  log="$evidence/swift-parse-$sdk.txt"
  for file in "$root"/tvos/product/*.swift "$root"/tvos/product/Tests/TVRemoteTests.swift \
              "$root"/tvos/product/Tests/Guided/main.swift "$root"/tvos/product/Tests/RecordingCache/main.swift; do
    printf 'PARSE %s %s\n' "$target" "${file#"$root/"}" >> "$log"
    if ! xcrun --sdk "$sdk" swiftc -frontend -parse -swift-version 5 -sdk "$sdkroot" -target "$target" \
        -D DEBUG -D OCF_TV_RECORDING_DEV -D OCF_TV_GUIDED_DEV -D OCF_TV_GUIDED_TEST "$file" >> "$log" 2>&1; then
      tail -100 "$log"; exit 1
    fi
  done
  printf 'PASS Swift grammar only (%s); native proof still required\n' "$target" >> "$log"
done
# Preserve the original native product and recording/cache proof. A prior gate
# failure is terminal for this run; never skip it to report guided success.
set +e
bash "$root/packaging/apple/tvos-recording-cache-rehearsal.sh" "$out/prior-recording" > "$evidence/prior-recording.txt" 2>&1
prior=$?
set -e
if [[ -d "$out/prior-recording/evidence" ]]; then
  cp -R "$out/prior-recording/evidence" "$evidence/prior-recording-evidence"
fi
if (( prior != 0 )); then tail -100 "$evidence/prior-recording.txt"; exit "$prior"; fi
# Compile actual Apple-host data and source-cue model tests before app work.
xcrun --sdk macosx swiftc -D OCF_TV_RECORDING_DEV -D OCF_TV_GUIDED_DEV \
  "$root/tvos/product/TVRecordingCache.swift" "$root/tvos/product/TVRecordingTransfer.swift" \
  "$root/tvos/product/TVGuidedNativeData.swift" "$root/tvos/product/TVSourceReview.swift" "$root/tvos/product/Tests/Guided/main.swift" \
  -o "$out/guided-model-test" > "$evidence/guided-model-compile.txt" 2>&1 || { tail -100 "$evidence/guided-model-compile.txt"; exit 1; }
"$out/guided-model-test" "$payload" > "$evidence/guided-model.txt"
# Compile the real MSL source programs, not a placeholder shader. The Aurora
# kernel resides in the native Swift source; extract its exact multiline body.
python3 - "$root" "$out/Paths-Aurora.metal" <<'PY'
import pathlib,sys
root=pathlib.Path(sys.argv[1]);text=(root/'tvos/product/TVGuidedManual.swift').read_text();start=text.index('private final class TVGuidedAuroraRenderer');part=text[start:];a=part.index('static let source="""')+len('static let source="""');b=part.index('"""',a);pathlib.Path(sys.argv[2]).write_text(part[a:b])
PY
project="$root/tvos/product/OCFTVProduct.xcodeproj"
flags='DEBUG OCF_TV_RECORDING_DEV OCF_TV_GUIDED_DEV OCF_TV_GUIDED_TEST'
for sdk in appletvos appletvsimulator; do
  sdkroot="$(xcrun --sdk "$sdk" --show-sdk-path)"
  for framework in UIKit SwiftUI SceneKit Metal MetalKit JavaScriptCore ImageIO; do
    test -d "$sdkroot/System/Library/Frameworks/$framework.framework"
    printf '%s %s\n' "$sdk" "$framework" >> "$evidence/frameworks.txt"
  done
  for file in "$out/Paths-Aurora.metal" "$payload/Paths-Falls.metal" "$payload/Paths-Sea.metal" "$payload/Paths-Woods.metal"; do
    name="$(basename "$file" .metal)"
    xcrun --sdk "$sdk" metal -std=metal3.0 -c "$file" -o "$out/$name-$sdk.air" > "$evidence/metal-$name-$sdk.txt" 2>&1 || { tail -80 "$evidence/metal-$name-$sdk.txt"; exit 1; }
  done
  native="$out/prior-recording/prior-product/native-$sdk"
  test -f "$native/libocf_engine.a";test -f "$native/third_party/libflac/libocf_flac.a"
  if [[ "$sdk" == appletvos ]]; then
    xcodebuild -project "$project" -target OCFTVProduct -sdk "$sdk" -configuration Debug ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO \
      "SWIFT_ACTIVE_COMPILATION_CONDITIONS=$flags" "OTHER_SWIFT_FLAGS=-Xcc -DOCF_GUIDED_VISUAL_AUDIO=1" \
      "OCF_ENGINE_LIB=$native/libocf_engine.a" "OCF_FLAC_LIB=$native/third_party/libflac/libocf_flac.a" \
      "CONFIGURATION_BUILD_DIR=$out/guided-$sdk" "OBJROOT=$out/guided-obj-$sdk" "SYMROOT=$out/guided-sym-$sdk" build > "$evidence/guided-build-$sdk.txt" 2>&1 || { tail -100 "$evidence/guided-build-$sdk.txt"; exit 1; }
    app="$out/guided-$sdk/OCFTVProduct.app"
    python3 "$root/tvos/product/stage_guided_development_payload.py" --payload "$payload" --app "$app" >> "$evidence/guided-stage.txt"
    test ! -e "$app/embedded.mobileprovision"
    for symbol in ocf_play_recording ocf_track_seek ocf_play_guided_visual_mix_v1 ocf_guided_visual_mix_gain_v1; do
      nm -gU "$app/OCFTVProduct" | grep -E "[[:space:]]_${symbol}$" >> "$evidence/guided-exports-$sdk.txt"
    done
  fi
done
# Build-for-testing first; stage the *actual* Debug simulator app consumed by
# the generated .xctestrun. test-without-building avoids losing the payload.
xcrun simctl list -j runtimes > "$out/runtimes.json"
xcrun simctl list -j devicetypes > "$out/devicetypes.json"
read -r runtime type < <(python3 - "$out/runtimes.json" "$out/devicetypes.json" <<'PY'
import json,pathlib,sys
r=[x for x in json.loads(pathlib.Path(sys.argv[1]).read_text())["runtimes"] if x["isAvailable"] and x["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.tvOS-")]
r.sort(key=lambda x:tuple(int(y) for y in x["version"].split(".")),reverse=True)
t=[x for x in json.loads(pathlib.Path(sys.argv[2]).read_text())["devicetypes"] if "Apple TV" in x["name"]]
p=[x for x in t if "1080p" in x["name"] and "3rd generation" in x["name"]];assert r and t
print(r[0]["identifier"],(p or t)[0]["identifier"])
PY
)
device="$(xcrun simctl create "OCF guided native ${GITHUB_RUN_ID:-local}-$RANDOM" "$type" "$runtime")"
cleanup(){ xcrun simctl shutdown "$device" >/dev/null 2>&1 || true; xcrun simctl delete "$device" >/dev/null 2>&1 || true; }
trap cleanup EXIT
xcrun simctl boot "$device";xcrun simctl bootstatus "$device" -b
native="$out/prior-recording/prior-product/native-appletvsimulator"
xcodebuild -project "$project" -scheme OCFTVProduct -sdk appletvsimulator -destination "platform=tvOS Simulator,id=$device" -configuration Debug \
  -derivedDataPath "$out/guided-derived" -parallel-testing-enabled NO ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO \
  "SWIFT_ACTIVE_COMPILATION_CONDITIONS=$flags" "OTHER_SWIFT_FLAGS=-Xcc -DOCF_GUIDED_VISUAL_AUDIO=1" \
  "OCF_ENGINE_LIB=$native/libocf_engine.a" "OCF_FLAC_LIB=$native/third_party/libflac/libocf_flac.a" build-for-testing > "$evidence/guided-sim-build.txt" 2>&1 || { tail -100 "$evidence/guided-sim-build.txt"; exit 1; }
products="$out/guided-derived/Build/Products"
app="$products/Debug-appletvsimulator/OCFTVProduct.app"
test -f "$app/OCFTVProduct";test ! -e "$app/embedded.mobileprovision"
run="$(python3 - "$products" "$app" <<'PY'
import pathlib,plistlib,sys
root,app=map(pathlib.Path,sys.argv[1:]);runs=list(root.glob('*.xctestrun'));assert len(runs)==1
v=plistlib.loads(runs[0].read_bytes());paths=[]
def walk(obj):
 if isinstance(obj,dict):
  for k,x in obj.items():
   if k in ('UITargetAppPath','TestHostPath') and isinstance(x,str):paths.append(x)
   else:walk(x)
 elif isinstance(obj,list):
  for x in obj:walk(x)
walk(v);assert any(pathlib.Path(x.replace('__TESTROOT__',str(root))).resolve()==app.resolve() for x in paths),paths
print(runs[0])
PY
)"
python3 "$root/tvos/product/stage_guided_development_payload.py" --payload "$payload" --app "$app" >> "$evidence/guided-stage.txt"
for symbol in ocf_play_recording ocf_track_seek ocf_play_guided_visual_mix_v1 ocf_guided_visual_mix_gain_v1; do nm -gU "$app/OCFTVProduct" | grep -E "[[:space:]]_${symbol}$" >> "$evidence/guided-exports-appletvsimulator.txt";done
result="$out/guided-results.xcresult"
set +e
xcodebuild test-without-building -xctestrun "$run" -destination "platform=tvOS Simulator,id=$device" -resultBundlePath "$result" \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -only-testing:OCFTVRemoteTests/TVRemoteTests/testHeldGuidedOriginalSceneRemoteSmoke \
  -test-timeouts-enabled YES -default-test-execution-time-allowance 900 -maximum-test-execution-time-allowance 1200 \
  > "$evidence/guided-remote-test.txt" 2>&1
status=$?
set -e
if [[ -d "$result" ]]; then
  xcrun xcresulttool get test-results summary --path "$result" > "$evidence/guided-remote-summary.json" || true
  mkdir "$evidence/guided-attachments"
  xcrun xcresulttool export attachments --path "$result" --output-path "$evidence/guided-attachments" > "$evidence/guided-attachment-export.txt" 2>&1 || true
fi
if (( status != 0 )); then tail -100 "$evidence/guided-remote-test.txt"; exit "$status"; fi
python3 - "$evidence/guided-remote-summary.json" <<'PY'
import json,sys
r=json.load(open(sys.argv[1]));assert r['passedTests']==1 and r['failedTests']==0 and r['skippedTests']==0
PY
printf '%s\n' 'PASS unsigned native source/model/Metal builds, prior product/recording gates and actual clean Simulator guide scene/remote smoke only. No real recording cue/physical-device/art/mix/file-transfer/signing/release claim.' > "$evidence/guided-native-receipt.txt"
echo OCF_TVOS_GUIDED_NATIVE_HELD_SMOKE_PASS
