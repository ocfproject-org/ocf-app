#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Native development rehearsal ONLY. No archives, signing credentials,
# deployment, uploads, or existing iOS/macOS target modifications.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
out="${1:?Provide an empty owned development directory}"
test "$(uname -s)" = Darwin
test "$(uname -m)" = arm64
mkdir -p "$out"
test -z "$(ls -A "$out")"
mkdir "$out/evidence"
evidence="$out/evidence"
report_failure() {
  local status="$1"
  # The actual early compiler diagnostics can precede a long Xcode tail.
  # Preserve only a bounded sanitized structured witness, not raw log output.
  if [[ ! -f "$evidence/compiler-diagnostics.json" ]]; then
    python3 "$root/packaging/apple/tvos-compiler-diagnostics.py" --root "$root" --evidence "$evidence" --exit-status "$status" || true
  fi
}
trap 'report_failure "$?"' ERR
xcodebuild -version > "$evidence/xcode.txt"
cmake --version > "$evidence/cmake.txt"
git -C "$root" rev-parse HEAD > "$evidence/source.txt"
python3 "$root/tvos/product/generate_resources.py" --check
python3 "$root/tvos/product/project_catalog.py" --check
# Compile and run the same production timer/selection model without UIKit.
xcrun --sdk macosx swiftc "$root/tvos/product/TVContent.swift" "$root/tvos/product/TVVisualClock.swift" \
  "$root/tvos/product/Tests/Clock/main.swift" -o "$out/visual-clock-test"
"$out/visual-clock-test" "$root/tvos/product/Resources/Catalog.json" > "$evidence/visual-clock-test.txt"
project="$root/tvos/product/OCFTVProduct.xcodeproj"
for sdk_name in appletvos appletvsimulator; do
  sdk="$(xcrun --sdk "$sdk_name" --show-sdk-path)"
  build="$out/native-$sdk_name"
  cmake -S "$root/native" -B "$build" -G 'Unix Makefiles' \
    -DCMAKE_SYSTEM_NAME=tvOS -DCMAKE_OSX_SYSROOT="$sdk" \
    -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_OSX_DEPLOYMENT_TARGET=17.0 \
    -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
    -DCMAKE_BUILD_TYPE=Release -DOCF_APPLE_STATIC_ENGINE=ON \
    > "$evidence/configure-$sdk_name.txt" 2>&1
  cmake --build "$build" --target ocf_engine --parallel 4 \
    > "$evidence/native-$sdk_name.txt" 2>&1
  test -f "$build/libocf_engine.a"
  test -f "$build/third_party/libflac/libocf_flac.a"
  # Actual independent device and simulator builds of the product target. The
  # former is an unsigned development-only SDK receipt, not a deliverable.
  xcodebuild -project "$project" -target OCFTVProduct -sdk "$sdk_name" \
    -configuration Release ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO \
    "OCF_ENGINE_LIB=$build/libocf_engine.a" "OCF_FLAC_LIB=$build/third_party/libflac/libocf_flac.a" \
    "CONFIGURATION_BUILD_DIR=$out/product-$sdk_name" "OBJROOT=$out/intermediates-$sdk_name" \
    "SYMROOT=$out/build-$sdk_name" build \
    > "$evidence/xcode-build-$sdk_name.txt" 2>&1
  app="$out/product-$sdk_name/OCFTVProduct.app"
  executable="$app/OCFTVProduct"
  test -f "$executable"
  xcrun vtool -show-build "$executable" > "$evidence/platform-$sdk_name.txt"
  if [[ "$sdk_name" == appletvsimulator ]]; then
    grep -Ei 'platform[[:space:]]+TVOSSIMULATOR([[:space:]]|$)' "$evidence/platform-$sdk_name.txt"
  else
    grep -Ei 'platform[[:space:]]+TVOS([[:space:]]|$)' "$evidence/platform-$sdk_name.txt"
  fi
  for symbol in ocf_engine_new ocf_play_timeline_v2 ocf_timeline_elapsed ocf_timeline_duration ocf_pause ocf_timeline_seek ocf_resume ocf_stop ocf_master; do
    nm -gU "$executable" | grep -E "[[:space:]]_${symbol}$" >> "$evidence/exports-$sdk_name.txt"
  done
  python3 - "$root" "$app" "$sdk_name" > "$evidence/resources-$sdk_name.txt" <<'PY'
import hashlib, pathlib, plistlib, sys
root, bundle = (pathlib.Path(p) for p in sys.argv[1:3])
platform = "AppleTVSimulator" if sys.argv[3] == "appletvsimulator" else "AppleTVOS"
info = plistlib.loads((bundle / "Info.plist").read_bytes())
assert info["CFBundleIdentifier"] == "org.ocfproject.ocf.tvos.development"
assert info["UIDeviceFamily"] == [3] and info["CFBundleSupportedPlatforms"] == [platform]
files = ["tvos/product/Resources/Catalog.json", "tvos/product/Resources/Copy.json", "tvos/product/Resources/Guide.json", "tvos/product/Resources/SettleCue.wav",
         "assets/ambience/rain.flac", "assets/starter/stereo-check-left.wav", "assets/starter/stereo-check-right.wav",
         "assets/branding/ocf-app-icon-full-1024.png"]
for path in files:
    source = root / path
    assert (bundle / source.name).read_bytes() == source.read_bytes(), f"Bundled resource mismatch: {path}"
    print(hashlib.sha256(source.read_bytes()).hexdigest(), source.name)
assert not any(bundle.rglob("*.mobileprovision"))
PY
done
# Boot only a uniquely owned simulator. The test runs real native XCUIRemote
# events and reads native clock/transport-derived labels from the app itself.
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
if not available or not options: raise SystemExit("No installed Apple TV Simulator runtime/device type")
print(available[0]["identifier"], (matching or options)[0]["identifier"])
PY
)
device="$(xcrun simctl create "OCF TV product ${GITHUB_RUN_ID:-local}-$RANDOM" "$type" "$runtime")"
cleanup() {
  xcrun simctl shutdown "$device" >/dev/null 2>&1 || true
  xcrun simctl delete "$device" >/dev/null 2>&1 || true
}
trap cleanup EXIT
xcrun simctl boot "$device"
xcrun simctl bootstatus "$device" -b
simnative="$out/native-appletvsimulator"
result="$out/remote-results.xcresult"
# The development app and the test runner target use no signing credentials.
# The simulator owns its own application/container. No private user data.
set +e
xcodebuild -project "$project" -scheme OCFTVProduct -sdk appletvsimulator \
  -destination "platform=tvOS Simulator,id=$device" -configuration Release \
  -derivedDataPath "$out/test-derived" -resultBundlePath "$result" \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -test-timeouts-enabled YES -default-test-execution-time-allowance 240 -maximum-test-execution-time-allowance 360 \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO \
  "OCF_ENGINE_LIB=$simnative/libocf_engine.a" "OCF_FLAC_LIB=$simnative/third_party/libflac/libocf_flac.a" \
  test > "$evidence/xcode-remote-results.txt" 2>&1
status=$?
set -e
if [[ -d "$result" ]]; then
  xcrun xcresulttool get test-results summary --path "$result" > "$evidence/test-summary.json" || true
  mkdir "$out/attachments"
  if xcrun xcresulttool export attachments --path "$result" --output-path "$out/attachments" > "$evidence/attachment-export.txt" 2>&1; then
    # Evidence only, never a runner/app/test executable or xcresult bundle.
    mkdir "$evidence/screenshots"
    find "$out/attachments" -type f -name '*.png' -exec cp {} "$evidence/screenshots/" \;
    if [[ -f "$out/attachments/manifest.json" ]]; then cp "$out/attachments/manifest.json" "$evidence/attachment-manifest.json"; fi
  fi
fi
if [[ "$status" -ne 0 ]]; then report_failure "$status"; exit "$status"; fi
test -s "$evidence/test-summary.json"
python3 - "$evidence/test-summary.json" <<'PY'
import json,sys
r=json.load(open(sys.argv[1]));print(r)
assert r["passedTests"] == 4 and r["failedTests"] == 0 and r["skippedTests"] == 0
PY
test -d "$evidence/screenshots"
# Require each named screenshot from the four real passing tests, not arbitrary
# snapshots or failure frames. Validate actual native 16:9 geometry and SHA.
python3 - "$evidence" <<'PYSCREEN'
import hashlib, json, pathlib, struct, sys
root = pathlib.Path(sys.argv[1])
manifest = json.loads((root / "attachment-manifest.json").read_text())
expected = {"01-library-en-US", "02-playing-en-US", "03-paused-seek-en-US", "04-guide-en-US",
            "05-settings-arrival-en-US", "05-settings-en-US", "catalog-all-en-US", "catalog-cue-en-US", "catalog-favorites-en-US", "catalog-page2-en-US",
            "visual-practice-manual-en-US", "visual-practice-fullscreen-en-US", "visual-practice-audio-independent-en-US"}
expected |= {f"{page}-{locale}" for page in ("library", "guide", "catalog", "function") for locale in ("en-US", "es", "pt-BR", "fr", "zh-Hans")}
seen = set()
receipts = []
for test in manifest:
    for attachment in test["attachments"]:
        name = attachment["suggestedHumanReadableName"].split("_", 1)[0]
        if name not in expected:
            continue
        assert name not in seen and not attachment["isAssociatedWithFailure"]
        filename = attachment["exportedFileName"]
        assert pathlib.Path(filename).name == filename and filename.endswith(".png")
        png = (root / "screenshots" / filename).read_bytes()
        assert png[:16] == b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"
        width, height = struct.unpack(">II", png[16:24])
        assert width >= 1920 and height >= 1080 and width * 9 == height * 16
        receipts.append(f"{name} {width}x{height} {hashlib.sha256(png).hexdigest()} {filename}")
        seen.add(name)
assert seen == expected, f"Missing required native screenshot routes: {expected-seen}"
(root / "screenshot-receipts.txt").write_text("\n".join(sorted(receipts)) + "\n")
PYSCREEN
printf 'PASS native device SDK, actual Simulator remote focus/clock/transport/persistence, source-bound catalog routes, independent visual timer and five locales\n' > "$evidence/product-receipt.txt"
echo OCF_TVOS_PRODUCT_REHEARSAL_PASS
