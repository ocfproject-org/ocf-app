# OCF Opal • Android Labs

Target ocfproject-org/ocf-app-labs at be060d6129b248232eb005b8cd86f878dc150fab. Keep this change in experimental Labs. Preserve newer work, the local-only WebView boundary, audio controls and saved preferences.

## Changes

1. Stillwater 3D embeds three sculpted GLBs with indigo satin, closed lids, softer facial contours, open hands and fine rim highlights. All 63 nodes per pose match the supplied anchor file. The seven-center view uses small rings. A selected center still has a 3D spiral. Flutter Detailed 3D uses reduced meshes and baked vertex lighting. Simple and Auto keep the three illustrated poses.
2. Settle in, Relaxation, Resonant Tuning and Focus 10 entry have separate animations, sampled from their typed blocks over the assigned landscape. Turning that background off hides the new foreground. Pausing freezes the scene, and a seek updates it from the transport. There are no audio changes or new narration timings.
3. Stars fills unguided gaps, with Nebula and Light Tunnel available manually. The new sky artwork and six total Flutter WebPs ship offline. Reduced motion uses still frames.
4. The Energy Conversion Box names all 13 symbols, including Expectations, plus ten personal shapes. Ordered chips identify the current object. Personal names remain separate from inscriptions. The editor and immersive fullscreen intentionally hide the tray. The host supports English, Spanish, Portuguese, French and Chinese.

## Updated Code

The update directory contains all 43 complete changed files in their repository paths. Labs.patch is a Git binary patch with those same changes. It includes the earlier lightweight pass rebased onto the newer guided Energy Ball cycle and Box progress, plus the build 26 ambient mixer. If the earlier pass is already in your working tree, merge the changes once and retain any more recent fixes. Only apply cleanly matching hunks. The source archive has the regenerated runtime receipts, original build tools, a copy of the anchor table, tests, and selected reference captures.

## Apply and check

From the extracted directory run the first group. Use a clean Labs worktree for the second group. If the check fails, reconcile against the complete files in update. Keep unrelated changes.

```bash
set -e
export KIT="$PWD"
sha256sum --check SHA256SUMS
python3 build/verify_models.py
```

```bash
git apply --check "$KIT/Labs.patch"
git apply "$KIT/Labs.patch"
git diff --check
flutter pub get
flutter gen-l10n
dart analyze lib test
node tools/test_stillwater_runtime.cjs
node tools/light-box/test_host.cjs
flutter test --no-pub --reporter expanded
OCF_EBT_PACED_NULL=1 OCF_VISUAL_MIX_PACED_NULL=1 flutter test --no-pub test/energy_bar_labs_test.dart test/visual_practice_ambient_mix_test.dart
OCF_SCENE_PERF=1 flutter test --no-pub test/visual_energy_scene_perf_test.dart
```

Use the usual Labs toolchain for native audio, Chromium and Playwright. Follow the full Labs build and signature checks. Run packaging/check-stillwater-assets.py with --expect-present on the actual Labs APK. Check the six WebPs are present and that developer GLBs and video are absent. The supplied QA log uses a ZIP fixture of the three exact native pages and actual Flutter test assets. Physical Android installation, device performance, WebView composition, signing, upgrade, CI and the opt-in native Energy Bar and ambient mix checks remain outstanding.

## Example on Android

1. In Stillwater 3D, choose Seated, REBAL and All centers. Orbit, select Heart, then change to Standing and Lying down. Check the Living Body Map and the Energy Bar in both hands. Compare the same poses under Lightweight views with Detailed 3D selected.
2. In a Focus Journey, add Settle in, Relaxation, Resonant Tuning and Focus 10 entry. Start playback and open Guided Visualization in Automatic. Seek into each block. Verify the background, pause, resume, reduced motion, no-image behavior, and landscape rotation. Check Energy Ball with REBAL enabled shows only one figure.
3. Try a gap between known cues. Change Stars to Nebula and Light Tunnel. Switch back to Automatic and seek to a verified cue. Audio and the mixer should continue independently.
4. In the 3D Energy Conversion Box, select Money then Expectations and play. Verify the names and active chip, then add a custom object with different name and inscription. Check narrow-screen layout, large text, RTL safety, all supported languages, restore and an existing profile upgrade. Report the tested build number, install link and navigation path to Mike.

## Regeneration

All components are already built. The model script checks the original Stillwater GLBs. The style script runs on the exact shipped runtime at the target revision because it includes both the Energy Bar and subsequent guided adaptations. Supply that checkout as base, and unpack OCF-Stillwater-Kit.zip into kit so kit/Stillwater exists. Run from the extracted package root with NumPy and SciPy available. Use a temporary copy for regeneration.

```bash
python3 build/sculpt.py kit/Stillwater/models models
python3 build/look.py
python3 build/verify_models.py
blender -b -t 2 --factory-startup -P build/simplify.py -- models topology
python3 build/generate.py models topology update/lib/opal_mesh_data.dart
dart format update/lib/opal_mesh_data.dart
```

The runtime receipt records the old and new GLB hashes. Running the old Stillwater preparer alone would restore the prior bodies. The box generator remains the existing tools/prepare_light_box_viewer.py workflow using OCF-Expectations-Kit.zip. The C++ sky generator contains its build instructions. The supplied textures are authoritative for this revision. Review checks in checks and the app documentation in update/docs/VISUAL_PRACTICE_LABS.md.
