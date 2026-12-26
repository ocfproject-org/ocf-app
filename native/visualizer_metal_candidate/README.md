# Private Native Flow Metal proof — NOT ProjectM

Pinned App main 0ff96ef496d6e9b6b640827aa9dcedfa9066f481.
Separate source-only material, no Flutter runner, engine, app ID, packaging,
release notes, product capability flags, media, preset pack or playback changes.
Do not advertise this as a feature on Apple or Windows.

## Evidence and scope

- #463 exact 4606018e2f55655d7be8c9589c5ac29c1f2663d9: pinned ProjectM
  4.1.8 desktop OpenGL ABI/contract and passive PCM/measured paced-null tests
  passed. Job 160410894915 explicitly had no graphics context.
- #468 exact cb640e4a395b2e425d69d1feda5d94bbcfe73914:
  job 160391934025 reported FLUTTER_PINNED_PIXEL_LEASE_CONTRACT_PASS,
  PACED_NULL_NATIVE_PASS, NATIVE_WGL_CONTEXT_UNAVAILABLE and
  FLUTTER_NATIVE_BRIDGE_FAIL_CLOSED (no registered texture). Physical
  Windows WGL + actual Flutter install proof remains necessary.
- #471 exact 928e09c0dbe216c73c647a3263a1b09242f374c3:
  job 160398836228 logged MACOS_NATIVE_DRAWABLE_UNAVAILABLE,
  runtime_verified=false reason=core-profile-view. The reviewed AppKit
  GL4.1 drawable candidate is genuine ProjectM but not a positive result.
  Keep compatibility path private until supported Mac hardware proves it.
  Stable ProjectM doesn't target Metal; upstream issue #683 is open.
  Do not switch to deprecated iOS OpenGLES or use an unreviewed backend.
- Existing Dart `ExperimentalVisualFlow` draws seven slow strands;
  this proof uses its palette/strand spacing/32s phase in a separate native
  Metal compute material. Independent and measured controls draw on
  `experimental_visual_source.dart` periods; source-reference consumes only
  a host-validated pinned reference frame, not a new reference profile.
  Audio input consumes only a bounded copied PCM block (maximum 512 stereo
  frames), never writes to samples or playback. Missing/invalid measured
  input uses independent motion and an explicit unavailable status.
  The reduced-motion input freezes geometry regardless of source.
- Existing `LabsMeasuredStereoReading` must remain the single authority for
  eligible/ambiguous/explicit pairs. Host must enforce current subscription,
  epoch, pause/seek/route and stale-data checks; these inputs are not proofs
  of source identity. No actual host integration here.
- No brightness modulation or flash cues. Fixed subdued palette, source
  changes only bounded geometry; still requires visual/physical acceptance.

## Verification

On Linux (CPU-only, no Metal or ProjectM rendering):
```sh
g++ -std=c++17 -Wall -Wextra -Werror -pedantic flow_control_test.cpp -o /tmp/flow-control-test
/tmp/flow-control-test
```
Verified locally on the personal Linux development host: strict GCC C++17
and AddressSanitizer/UndefinedBehaviorSanitizer returned
NATIVE_FLOW_CONTROL_PASS. Tests assert the exact 32s phase wrap, source
selection, bounded/finiteness fail-closed PCM, no input mutation, ambiguous
measured fallback, reference validation, reduced-motion static uniforms
and invalid time. No Apple compiler or GPU is emulated. Shell syntax,
ShellCheck, and the 11 synthetic outcome-classifier fixtures also passed.
The fixture markers do not represent native results.

On an approved macOS build runner, script `run-apple-proof.sh` compiles
the actual ObjC++ source against the macOS 12 deployment target and the
iPhoneOS arm64/iOS Simulator arm64 SDKs with iOS 15 deployment targets.
Only macOS runs the offscreen native Metal pixel proof. No device returns
77 explicitly, not success. Rendered PNGs/media are not saved. Native
buffer readback defines 18 fixed, bounded 320×180 frame renders and checks
real RGBA, dark/light spatial structure, motion at 0/8s, exact pause-repeat
and 32s loop-seam pixels, five source-mode geometry/fallback cases, and
reduced-motion stability across all five sources. Scalar PCM samples and
validated-input flags are synthetic, not actual captured audio, source
detection or proof of a host integration. Apple compiler and actual GPU
results have **not** yet been obtained. Runtime readback intentionally
blocks only in this disposable acceptance executable, never audio or UI.

Primary references:
[Upstream Metal issue #683](https://github.com/projectM-visualizer/projectm/issues/683),
[ProjectM 4.1.8](https://github.com/projectM-visualizer/projectm/releases/tag/v4.1.8),
[Apple MTLDevice](https://developer.apple.com/documentation/metal/mtldevice),
[Apple pixel readback](https://developer.apple.com/documentation/metal/reading-pixel-data-from-a-drawable-texture),
[Metal in Simulator and actual-device testing](https://developer.apple.com/documentation/metal/developing-metal-apps-that-run-in-simulator).

## Next gates

1. Coordinate Apple SDK compile and real offscreen proof once current signed
   Store CI has capacity. Do not confuse a context-unavailable job or iOS
   cross-compile with positive actual runtime.
2. Native Flow, if desired as a distinct user-selectable visual style, would
   need an Apple MetalKit surface and bounded asynchronous frame/presentation
   ownership, actual Flutter inline/fullscreen lifecycle and keyboard/VoiceOver
   testing, system Reduce Motion + app animation controls, hide/background/
   reopen and power/resource checks. Integrate existing source-mode controls
   and epoch-filtered passive PCM/analysis only behind independent exact
   packaged capability checks. Match user settings and localization.
   Prove unchanged audio buffers/clock and no subscription after close.
3. Actual ProjectM parity is separate. A reviewed supported Metal port must
   preserve pinned evaluator/effect semantics, shader translator, feedback
   framebuffers/texture/audio-response/render clock, real original preset
   selection/rotation/cache, path/credits and all native lifecycle behavior.
   Select exact audited dependency/license before implementing; evaluate
   representative built-in and Original pack preset behavior with recorded
   pixel/temporal comparisons on supported native Windows/macOS/iOS hardware.
   For macOS, consider a reviewed stable explicit FBO GL interoperability
   route only after its real hardware proof and compatibility/admission review.
   Do not imply native Metal ProjectM from a framebuffer bridge or this flow.
4. Ship nothing from this harness until user-visible scope, actual installed
   hardware entry points, reduced motion, real playback/passive analysis,
   all locales, packaging/credits and independent release gates agree.

The original manual-only workflow was not dispatchable while absent from
the default branch. The isolated correction to
`.github/workflows/native-flow-metal-private-proof.yml` uses only
`pull_request`, filter paths limited to that workflow and private proof
directory, base main, and an exact same-repository head branch guard
(`feat/native-flow-metal-private-20261226`). It checks out the immutable PR
head SHA using a pinned checkout action without persisted credentials and
`contents: read`. It has no secrets, protected environment, build artifacts,
push/release/manual trigger or product changes. One macos-26 runner uses
the existing pinned Xcode 26.5 build 17F42 toolchain, with a bounded time
limit and same-PR concurrency.

`proof-outcome.sh` requires exact CPU-control/SDK markers and both actual
native pixel/source-mode markers with status zero. Missing or contradictory
markers and nonzero failures never produce a positive receipt. A missing
Metal device (77) after SDK compilation records
`runtime_verified=false` in the summary and **keeps the runtime check
non-green**. Do not silently retry or reinterpret absent GPU capability as
positive rendering. This is distinct from failure to compile the SDK; a
native runtime success would still be limited to the particular offscreen
runner.

Keep this correction local until the release coordinator clears Apple runner
capacity. Then update only the existing private source branch and open a
draft PR; do not merge, activate or dispatch a production release just to
trigger a proof. If the runner has no Metal device, preserve the negative
receipt and use separately authorized supported Mac hardware when available.
Do not substitute a CPU renderer, deprecated OpenGLES, or claim that this
native material is ProjectM or a supported iOS runtime.
