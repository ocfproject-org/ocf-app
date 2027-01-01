# Apple ProjectM native feasibility lane

The app already has a substantial iOS Simulator implementation in held
[PR #573](https://github.com/ocfproject-org/ocf-app/pull/573).
The verified branch head `8560eacdbd7811d3cc88ea00a8a72fbe42402dea`
has passing regular UI and Linux checks, but the iOS-specific proof is not
complete: the latest head's native jobs were skipped, historical Intel native
playback and fullscreen worked, and 142 original presets were demonstrated
before the complete route timed out. Do not copy that branch wholesale over
the newer app: integrate its iOS-specific changes and reconcile shared
behavior and ordinary ABI gates. Do not enable the Apple visualizer from this
separate native work.

This directory is a separately reviewable macOS candidate. It uses CGL core
profile, the same OCF-authored ProjectM built-in presets and fixed stereo
PCM limit (512 frames, 4096 bytes) as the existing real app renderer, with a
three-buffer CoreVideo BGRA pool and explicit texture/session retirement.
The FlutterMacOS bridge speaks the existing
`org.ocfproject.ocf.labs/visualizer` channel, is gated by
`OCF_MAC_PROJECTM_PROOF`, and is not registered in a shipping host.
The renderer keeps frame/PCM data in memory only; the verified pack and consent use a separate private app-support sibling outside the portable library. The disposable integration binds the ordinary Now Playing route, and the native
availability check requires actual linked read-only PCM and analysis exports.
It reuses the byte-identical iOS pinned pack provider and versioned consent
cache, with native CGL file selection and the same exact original-equation
compatibility path. No catalog paths are accepted directly from Flutter.
Native full-gallery parity remains unverified until the actual Mac host
completes initial, full-catalog, cold, and corrupt-cache proofs.

Portable regression:

```
cmake -S native/apple/projectm -B /tmp/ocf-mac-frame-proof
cmake --build /tmp/ocf-mac-frame-proof
ctest --test-dir /tmp/ocf-mac-frame-proof --output-on-failure
```

This checks stereo order, invalid length/NaN/infinity, dimensions, exact GL
RGBA-to-BGRA orientation, opaque alpha, padding clearing and overflow-safe
bounds. It does **not** test Apple native APIs.

Native test, only on a macOS host with the SDK, CMake, real GPU context, and
the current existing **clean local source checkouts**, without network or
signing:

```
cmake -S native/apple/projectm -B /tmp/ocf-mac-renderer-proof \
  -DOCF_MAC_PROJECTM_PROOF=ON -DPROJECTM_SOURCE=/path/to/pinned/projectm
cmake --build /tmp/ocf-mac-renderer-proof --parallel 2
ctest --test-dir /tmp/ocf-mac-renderer-proof --output-on-failure
```

The native smoke requires actual nonuniform opaque pixels, changed built-in
presets, bounded synthetic stereo, a retained prior immutable frame, and
idempotent close; it fails rather than substituting a simulated texture. Native
Apple compile/runtime and Swift bridging remain unverified until executed.

## Exact ordinary app candidate (held credential-free host lane)

Archive the *reviewed* OCF
commit into a new disposable source directory, including repository submodule
content as required by the ordinary Apple workflow. Create
`.ocf-mac-projectm-disposable` in that directory and run
`python3 native/apple/projectm/prepare_runner.py "$PWD"`. The script rejects
a Git checkout and missing marker, then binds the actual normal Flutter
Runner, native channel and audio engine read-only PCM tap. Its source-anchor
tests accept the current app and reject a repeated mutation. It does not
change any shipping Dart or Xcode file in this PR. The build phase refuses
anything except macOS with `CODE_SIGNING_ALLOWED=NO` and builds/runs the native smoke in the same CMake build tree as the linked dylib.

Set a disposable Xcode override configuration containing
`CODE_SIGNING_ALLOWED = NO`, `CODE_SIGNING_REQUIRED = NO`, and
`OCF_MAC_PROJECTM_SOURCE = /absolute/path/to/clean/pinned/projectm`, then run
the existing pinned Flutter workflow's macOS build with
`--dart-define=OCF_MAC_PROJECTM_PROOF=true --dart-define=OCF_LABS_ORIGINAL_MOTION=true` and the override
`XCODE_XCCONFIG_FILE`. Native source preparation archives clean pinned Git
objects and applies only known headless FBO fixes to the private copy.
The package phase requires exact architecture slices and @rpath install
name, embeds a separate dylib, and retains exact notices, source pins and
patch recipe. Verify the actual Runner links that dylib, the dylib's
dependencies resolve, the ordinary app with no candidate marker still
contains no Labs exports, and the candidate includes the two passive PCM
exports. Launch the actual candidate, play a synthetic stereo fixture,
exercise the actual Visualizer menu, explicit consent, all 552 pinned original
presets with 67 verified textures, cache lifecycle, and all three built-in presets, verify
actual native varying frames, same texture in fullscreen and return,
playback continuity, foreground/background and repeated close. Only use
credential-free host capacity designated by the release owner; do not
dispatch this alongside the separate Apple lane already in progress.

Dependency versions are ProjectM v4.1.8
`4967dc003e5206d7df3ff447287f7609c47d2343` and evaluator
`e8c311e86f4d8c082e96e02b6a33525034eee6d4` (existing Android/Linux pins).
Use upstream COPYING and LICENSE.txt and evaluator LICENSE.md exactly as in
`packaging/stage-android-projectm.sh`; do not distribute a signed or
embedded native renderer from this proof. Before ordinary package admission,
verify independent dynamically linked framework, exact corresponding source
and modifications, notices and source/relinkability on the actual package.
Other qualification remains: native macOS build/runtime, actual Flutter
texture registration/id zero and close races, display sleep lease and
background/foreground, actual PCM/read-only playback on both architectures,
original gallery, source modes and settings, physical device and Store checks.
No protected audio or user content is used or needed for any synthetic test.

Exact shared pack provider snapshot from iOS draft d4e5aa2b: SHA-256 `2dba5476d8f3c803f9a38630ed1f490f1be00342a1953e67a39647999c3ed9d9`. Keep this byte-identical until both Apple platform candidates can use a single shared source.

The dormant `mac-projectm-held-native-proof.yml` route is bound to draft #625 and requires one exact current-head marker from the coordinator. It builds an unmarked negative bundle, one marked candidate (with actual same-tree native smoke), checks linked dylib/exports/slices/notices, and uses that exact candidate for first, cold and corrupt phases. The first phase requires all 552 originals on the same renderer with eight native frames and exact 4096 accepted PCM frames per original, plus actual product UI consent, source choices, fullscreen and playback, cache removal/reinstall. The separate cold proof verifies zero new starts, not airplane mode; a deliberately modified cached archive must fail closed. No source-only checks admit a Store or release build.
