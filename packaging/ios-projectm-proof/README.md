# iOS ProjectM ordinary-app candidate (held)

This source is a **Simulator-only, no-secret engineering proof**, not an
admitted feature, device IPA, TestFlight rollout, or public App Store claim.
The ordinary Flutter capability remains off. The native candidate compile
macro fails on physical iPhone builds; the native audio build refuses
unmatched Dart flags and ordinary Apple static audio retains its existing
renderer-free export set. Do not remove the physical compile guard for
distribution until every separate product/rights gate is satisfied.

## Existing feature and proof provenance

The earlier exact [native feasibility job](https://github.com/ocfproject-org/ocf-app/actions/runs/52181932689/job/161361216769)
built the existing renderer on iPhone 16 iOS 26.2 Simulator and verified
12 distinct real nonuniform 160 x 128 EAGL frames. That is native renderer
feasibility, not complete installed app behavior.

This candidate reuses the actual Now Playing Flutter visualizer,
disclosure, original-preset gallery and rotation, all five existing visual
source controls, keyboard/accessibility semantics and existing localized
copy. The iOS registrar exposes a real FlutterTexture CVPixelBuffer bridge;
only a candidate-linked ProjectM 4.1.8 and actual five native passive PCM/
measurement symbols can admit the route. The render worker owns its EAGL
context; no microphone permission or new audible source is used. Native
background drains stop new visual rendering, leaving playback independently
owned by the existing audio engine. Flutter's iOS system overlay API is
scoped to entering/exiting fullscreen.

The two exact upstream visual-content archives are downloaded only following
the existing first-use motion disclosure and explicit opt-in. Their complete
SHA-256 and byte lengths, exact counts (552 presets and 67 textures), ZIP
record and local-header agreement, entry path/type/size/CRC and expansion
limits are checked before installation. The iOS private cache retains the
exact original archive bytes along with the extracted files so a cold
offline reopen can reconstruct and compare every member against the pinned
outer hashes, not trust a mutable local manifest alone. This uses more disk
space than the expanded files alone but does not change the network download
size. Both cache and separate versioned motion-consent marker are excluded
from platform backup and outside the app's portable user-data root.
The inline gallery explicitly asks to close the visualizer before removal,
then waits for the renderer and pack lease to retire; audio and consent
remain unchanged. Fullscreen callers exit to inline before removing.
No upstream presets/textures are bundled, mirrored, uploaded, or licensed
as OCF content.

## Serial, credential-free proof

The source-only workflow is held by default. The supervisor queues it once
the existing Apple native lane is idle; a queued/zero-step cancellation is
not evidence of product failure or success. An exact ordinary unmarked
Simulator build checks that no ProjectM framework or optional PCM/analysis
symbols escaped the hold. The isolated candidate builds the dynamic
framework and checks the actual native export delta, exercises actual app
Quick Play with synthetic stereo PCM, the established UI/consent/cache,
all five sources, fullscreen, rotation settings, pause/resume, and real
presented texture frame observations; then tests every original preset
through the actual native renderer, followed by cold cache and deliberately
corrupted-cache fail-closed checks in separately launched Simulator runs.
No media or personal data, signer or binary upload is involved.

Use the exact Flutter/SDK and no-secret workflow, not an arbitrary release
replay. The fixture Dart template is copied into the disposable integration
workspace with the existing pinned integration-test dependency patch.
The committed product dependency lock and Debug xcconfig are unchanged.
Do not describe a zero-download cold cache proof as airplane-mode testing
unless the actual test also independently excludes network access.

## First original selection and fixed terminal witness (held)

Exact Intel attempt 2 at `db0e0cbf48c263a77c27f71340769f708165310d`
completed both Xcode builds and the initial native frame (texture ID zero,
sequence 1, lit/varying pixels), but the first actual original selection
remained inside `projectm_opengl_render_frame`. The UI intentionally keeps the
startup placeholder hidden while preparing originals; passive PCM and texture
presentation cannot begin until selection completes. This is not evidence of a
PCM transport failure or a texture-ID-zero failure. The exact operation inside
ProjectM remains unknown from that terminal log.

A first successfully selected visible original replaces the never-visible
placeholder directly; no initial blend from an artificial starter scene. All
later real original selections/rotation still use the existing smooth
transition, and the first selected preset itself still runs animated normally
with real playback PCM. The all-552 renderer proof retains its existing
explicit direct-selection behavior. The integration test independently asserts
initial vs subsequent transition behavior, while retaining actual PCM,
changing pixels, texture, gallery persistence and every prior gate.

The disposable framework's lock-free numeric `rendererStage` is a diagnostic
only. 1/2 = timers/audio; 100–109 = active preset; 200–209 = transitioning
preset. The last digit is entry/resize/per-frame evaluation/previous-frame
flip/warp mesh/blur/shapes and waveforms/final flip/composite/framebuffer swap.
300 = host framebuffer setup; 310 = transition draw; 320 = output copy;
400 = returned from upstream render body. The existing outer `selectionPhase`
still distinguishes subsequent readback/publish failures. No data, path, raw
pixels or renderer internals beyond these fixed stage numbers are exposed.
This is a hypothesis-directed correction and instrumentation, not verified
native recovery; only the next exact serial marked test can prove it. No
release or real-device gate has changed.

## Fullscreen presentation witness (held)

Exact Intel hosted run `52468459441`, job `162314091083`, source
`d1d27d566b645b05b523c229014ab13920d6b65b`, completed both Xcode builds and
reached the actual product route's fullscreen exit assertion at generated
integration-test line 435, after actual earlier native selection, playback and
source steps. The retained log did not include the StateError reason or
actual widget count; no successful native receipt was produced. The original
assertion used `tester.widget<Texture>(find.byType(Texture))` immediately after
a 200 ms tap pump. On pinned Flutter's iOS Cupertino route (500 ms reverse
transition), an isolated marked host-level test of the actual ordinary
`LabsProjectMInline` route reproduced **two** presentation widgets, both
texture ID 0, with one native open, zero native closes and one outgoing viewer.
The original `.single` lookup failed with `StateError: Too many elements`.
This explains a concrete proof-harness timing hazard, not independently the
missing hosted exception text or native runtime success. The existing product
owns one renderer/audio tap and no product recreation fix is justified.

The proof now uses the shared test-only ownership witness in
`test/support/projectm_fullscreen_witness.dart`, observing bounded route
completion rather than assuming a fixed tap duration. Both entry and exit
must settle to a single visible/keyed texture in the correct owner (5-second
bounded observation). During transition every observed texture ID must still
match the original; a lost inline audio owner, different ID, native failure
or regressed frame/PCM counters fails immediately. The original exact
single-texture assertion remains after route completion. Actual returned
inline presentation must also receive further native PCM and frames on that
same ID, with the same playback owner. The fixed fullscreen terminal witness
retains counts/IDs and native counter state only (no raw widget text or private
logs). All prior catalog, real PCM, native pixels, gallery, source, pause,
fullscreen, audio preservation, cold/corrupt cache and release gates remain.
The host-level transition test proves timing/identity logic with mock native
channels only; actual exact-source Intel rerun is still needed. No native
product, signing or publication change is made.

## Exact original catalog terminal witness (held)

Intel run `52477732275`, job `162344474843`, source
`ca542973fc80f3928d859f02b6d58e5451bc320d` completed both builds and got
past the previous fullscreen route assertions to the actual catalog loop.
The retained Flutter exception was `Expected: true`, `Actual: <false>` at
`proofSetPackPreset` (generated integration test line 526). The actual failed
preset name/ordinal and native reason were absent; no successful native
receipt or failure artifact was retained. False can mean the bridge's
session/foreground/selection guard, exact pack name/path resolution, upstream
preset load or existing compatible continuation callback failure, or selected
frame rejection (native GL/buffer/context). Do not guess a particular preset,
modify the original pack, retry a failed preset, or infer native parity.

The exact catalog remains bound to pinned archive SHA-256, verified 552
original preset names in native sorted order and 67 texture entries. The
native proof now retains closed phase names distinguishing context/path,
original/compatibility callback, native exception, and buffer/render failure.
No selection, preset parsing, texture, GL, PCM, consent, cache or fallback
behavior changed. The loop observes the exact native ordinal and acceptance,
then requires a new actual published frame and accepted PCM on the same native
renderer after each selection, exact 160×128 frame geometry and native pixel
hash witness. It still admits only all 552 names; a false result or missing
frame fails immediately, no skipping. Do not reinterpret a legitimate dark
preset as a generic visual failure: actual published buffer and PCM counters,
not inferred brightness, are required for every original. Timeouts are bounded
per native call and preserve the terminal witness before owned teardown.

The driver atomically saves the latest fixed ordinal/fully-rendered count/phase
and allowlisted native result fields to a small JSON diagnostic; both existing
Simulator workflows retain only these files on failure or success. Unknown
values, raw renderer output, preset paths, images/audio, service URLs and
arbitrary stack text are excluded from the artifact. The diagnostic explicitly
cannot admit native or release qualification, even when the driver exits zero;
existing exact first/cold/corrupt integration receipts, export gates, full
actual UI/pixels/PCM, physical and release checks remain independent. A missing
checkpoint is explicitly unknown, not a zero-preset observation. The new
source keeps the exact product behavior until a real failing ordinal/reason
provides evidence to justify a correction. No provider/device/install/signing
or release action was performed in preparing this held patch.

## First blur allocation ownership correction (held)

Exact Intel diagnostic run `52494315176`, job `162400045443`, source
`dd856d02f9782c47506b681443f0f534b927d3f9`, retained bounded artifact
`18134347940` SHA-256
`80a9cabc5dce1cb891ce9a119511ede9aff3bf684c1b64f7b484983821f20c14`.
The unmarked guard and actual UI/fullscreen playback reached the catalog probe.
Ordinal 0 completed; ordinal 1 returned false in `select`, with frame
`frame-gl-error-1286` (`GL_INVALID_FRAMEBUFFER_OPERATION`), renderer stage 400,
sequence 10 and accepted PCM 4096 unchanged, actual native texture ID 1,
ready exact 552/67 pack. Latest pixels were the previous frame. No full
catalog, cold/corrupt, physical or distribution admission. The exact ordinal
is known; whether its actual original uses blur is not independently proved
by this diagnostic (no preset file fetched, edited or inspected).

A concrete ownership bug in pinned ProjectM is consistent with that native
error: `BlurTexture::Update` previously calls `AllocateTextures` before
saving the caller's split read and draw FBO bindings. On first blur allocation
or changed source size, `AllocateTextures` calls `m_blurFramebuffer.SetSize`;
`Framebuffer::SetSize` deliberately calls `glBindFramebuffer(GL_FRAMEBUFFER,0)`.
The later save then captures zero for both, and the blur pass restores zero.
`MilkdropPreset::RenderFrame` immediately proceeds to the real shapes/waves
and other drawing; EAGL's offscreen default FBO is not drawable. The unchanged
size early-return concealed the defect on subsequent frames. The correction
moves only the existing caller binding snapshot before allocation. Existing
allocation sizes, blur passes, split restore, preset data, all 552 selection
and actual frame/PCM/pixel gates, native `glGetError` rejection and catalog
witness are unchanged; no error is swallowed or fallback substituted. Do not
change `Framebuffer::SetSize` globally because other callers may rely on its
existing state changes.

The portable `probe-blur-framebuffer.py` verifies exact pinned upstream
source, checks that all other blur source is byte-equivalent (normalized
line endings), extracts the actual original and corrected statement order
and the pinned resize unbind, then compiles a C++14 mock binding-state probe.
With distinct caller read/draw IDs, the baseline loses both on first/resize
allocation and the correction preserves both, including unchanged-size case.
It is a source-bound mock red/green, not an Apple GL test or confirmation that
ordinal 1 itself used blur. Only the next separately coordinated exact hosted
native run can determine whether this resolves the observed failure. No
renderer installation, external media, native build, signer or publication
is performed by the portable probe.

## Driver health vs actual app progress witness (held)

Exact Intel run `52511522331`, job `162458217074`, source
`deac330cbf6ea04d460d8e8a181e38e49c6737c3`: unmarked negative and marked build
passed, boot/launch/loopback reached the Driver. The first driver phase hit its
existing total deadline at 12:16:41 UTC. Actual bounded artifact `18143676267`
(479 bytes, SHA-256
`d9f8301240a5d2f7a0454629a01477b5209030fefa3a6c1382ffb7ace16faa40`) has
`driver_success:false`, checkpoint null, terminal empty. Last driver lines:
isolate paused at start, attempted resume, connected. In exact pinned Flutter
`packages/flutter_driver/lib/src/driver/vmservice_driver.dart`, the latter
line is emitted only after the real extension is available and `checkHealth`
returns OK. `integration_test_driver.dart` then awaits `requestData` before
printing the terminal test response; app-side `print`s need not stream to the
host (previous actual ordinal-1 failure had a terminal witness but null
checkpoint). Thus this is not evidence of failed isolate attachment, proof
that the test body never began, or a new renderer error. The last completed
actual app phase and reason for the unfinished request remain unknown. No
retry/relaunch, deadline inflation or product/gl changes are justified.

The marked test-only target now records a fixed, exact-source checkpoint in
its **disposable app temp** directory before binding initialization and at
real test/native capability/storage/ordinary playback/consent/pack/texture/
fullscreen/catalog/removal and cold/corrupt milestones. The 552-catalog
checkpoint remains ordinal/accepted/phase only; native actual evidence gates
are unchanged. A small same-directory atomic replace (no fsync per frame)
retains the latest record without relying on stdout or a terminal response.
No arbitrary UI strings, media, file paths, user data or credentials are in
it. It explicitly cannot qualify runtime or publication.

Both existing host workflows pass their exact source to the marked test
build, keep their existing deadlines/launch/teardown, and retain the driver
exit code. Before any failure exit, the host reads only the fixed owned tmp
entry from the exact prelaunch-verified disposable container, validates closed
schema/source/phase/counters, and retains a bounded JSON diagnostic alongside
the existing catalog witness. Missing/stale/redirected/invalid is explicitly
unknown; a nonzero driver never admits. A zero driver exit additionally needs
the matching final checkpoint (`first-receipt`, `cold-receipt` or
`corrupt-receipt`) and the existing actual integration/receipt/export gates;
this progress file alone never qualifies the app. The driver artifact now
separately records VM-service discovery, exact extension health-connected log,
and terminal integration response observed. Failure teardown uses the same
owned simulator, no additional install or retry. Actual next native evidence
is required; source-only portable tests are not proof of device/renderer
recovery.

## Distribution and relinkability are independent release gates

- [Pinned ProjectM COPYING](https://github.com/projectM-visualizer/projectm/blob/4967dc003e5206d7df3ff447287f7609c47d2343/COPYING)
  and [LGPL 2.1 license text](https://github.com/projectM-visualizer/projectm/blob/4967dc003e5206d7df3ff447287f7609c47d2343/LICENSE.txt).
  Section 6 requires the relevant notices and license, user modification
  and debugging reverse-engineering rights, and a corresponding source/
  relinkable-work path or a genuinely replaceable compatible shared library
  mechanism. The current separate `projectM.framework` is a technical
  candidate for that mechanism, not legal or signed-package proof.
- Preserve complete corresponding pinned renderer source, the exact
  applied iOS portability patch, evaluator submodule source at
  e8c311e86f4d8c082e96e02b6a33525034eee6d4, and all bundled dependency
  licenses/authors/notices. Independently inventory actual evaluator,
  SOIL2, GLM, hlslparser and generated parser sources from the exact
  checkout and provide source/rebuild materials and notices through an
  approved distribution channel. The current proof deliberately does not
  publish a binary or claim that these materials alone satisfy every term.
- [Apple Standard EULA](https://www.apple.com/legal/internet-services/itunes/dev/stdeula/)
  includes an open-source-license exception to its ordinary modification
  restrictions. It does **not** by itself demonstrate that a recipient
  can replace the framework/relink/re-sign their own device package.
  Verify actual distribution terms and permissions with the owner and
  appropriate licensing review. Do not weaken sandbox, code-signing or
  library validation settings to manufacture a compatibility result.
- Demonstrate a reproducible exact source re-build and interface-compatible
  modified framework/relink using an independently recipient-controlled
  signing identity and documented procedure for each directed Apple channel.
  No historical/publisher signer or source secret is required or supplied.
  Until verified, do not distribute a ProjectM-enabled iPhone IPA, TestFlight
  package, or public App Store build. Direct macOS and Mac Store have their
  own independent gates.
- Actual physical iPhone/iPad GPU/thermal/foreground/background/resume and
  audio-route behavior, all five visual sources, missing/corrupt pack and
  real-device UI accessibility remain necessary. The announced current
  iPhone builds do not gain a feature from this source-only draft.

Future ordinary admission must update package inspectors and signed artifact
receipts to bind the exact separate framework, source, notice/rights
materials, all native exports, locale/documentation and version-specific
release notes. Do not reserve a release number or pre-register translated
notes for this unadmitted candidate.

## Bounded Intel catalog throughput and dormant shard contract (held)

Exact `872b090a358a243485b064fc37fa9519b73305e3`, Intel run
`52526270147`, job `162508031732`, artifact `18150961398` (924 bytes,
SHA-256 `934b9f4257f7bdb9e619fc870968eefe16e6cbc0678a49e4014b177e0b87c7fc`):
ordinary negative proof passed. The actual marked app's exact-source progress
was `stage:catalog, ordinal:131, accepted:131, catalogPhase:pcm,
elapsedMs:1102236, step:558`; driver discovered VM service, confirmed health,
and never observed integration response. The exact scoped job log recorded
`Flutter drive: total phase timeout` at 13:49:54 UTC. No actual native error
at ordinal 131 was retained. This establishes completion of ordinals 0–130
according to the unchanged test assertions, and progression beyond the old
ordinal-1 selection error in this run, not a fully qualified catalog or a
known error inside ordinal 131. The earlier app route completed in this run,
but cold, corruption, redownload and terminal success were not reached.

The 1140-second bounded host phase is inside a 60-minute whole job budget.
The observed total elapsed / completed ordinal ratio is about 8.41 seconds;
linear extrapolation at that aggregate rate gives about 77 minutes for 552
before later phases (not a per-preset benchmark; setup and UI are included,
and the unobserved presets may be faster or slower). The catalog loop itself
has no scheduled delay or tester pump: each preset sends serial native
selection and eight genuine 512-stereo-frame PCM calls. The selected frame
and each PCM render run actual ProjectM GL, synchronous readback and buffer
publication on the native worker; each call waits for the main-queue result.
The three `proofFrame` requests hash real published pixels. Selection may
retry a busy buffer (up to three 16ms waits). Four small progress writes per
ordinal are atomic without fsync. There is no evidence allowing us to
attribute the observed time to GL, shader loading, readback, platform channel,
main queue, hashing, or the small checkpoint writes individually. A future
marked-only bounded phase histogram could quantify these costs without
removing a render, PCM call, pixel check or deadline. Do not parallelize PCM
calls: the bridge explicitly drops overlapping busy/selecting calls. Do not
reduce eight calls, disable motion/GL errors, or change product for speed.

For review only, `catalog_shard_contract.py` and its synthetic tests define
an **inactive** receipt-shape proposal: eight 69-core-ordinal batches, with
one preceding ordinal repeated in batches 1–7. Actual order would be 0–68,
68–137, 137–206, 206–275, 275–344, 344–413, 413–482, 482–551. Thus 552
unique core admissions + 7 explicitly repeated boundary selections = 559
ordinal visits, each with all eight genuine PCM calls, real native selection
and new published native frame/PCM counters, unchanged 160x128 geometry,
pixel hash witness and exact pack identities (552/67). No inference from
partial progress or previous source, no synthetic receipt may qualify.
Within each shard, actual same renderer identity and nonregressing counters
must hold. Repeating the prior ordinal does not prove the state of the
previous renderer instance or the original full-run history. Eight distinct
sessions are explicit; this is not a continuous same-instance 552 proof.

A future implementation must independently derive exact manifest-order
identity from the authenticated, pinned archive (native order, canonical
encoding documented before execution), bind every receipt to the exact
candidate executable/framework image and exact SDK/toolchain/architecture,
verify unique actual owned simulator/run/job/test terminal response with
provider artifacts and closed source-bound ordinal evidence, and retain
separate exact existing ordinary negative, real full UI/playback/consent,
remove/redownload, cold and corruption receipts. The candidate is not a
store build. The proposed shape validator cannot authenticate any input,
does not launch a runner, accesses no archive or media, and always returns
`runtimeQualified:false` and `continuousRendererProved:false`; tests use
fabricated structurally valid counters only to test rejection logic. A
missing, partial, duplicated, reordered, drifted or failed shard must remain
held. Source-only shape completeness is not actual coverage. Before any
workflow implementation or release admission, supervisor review must settle
whether independently proven shards are supplemental and how to obtain the
still-mandatory full 552 same-instance consecutive native proof. All previous
full sequential, actual UI/export, cold/corrupt, physical and release gates
remain unchanged, no native dispatch or activation.

### Marked-only phase timing diagnostic

The existing progress file's closed schema 2 adds four fixed aggregate
latency rows (`selection`, `pcm`, `frame`, `selectionState`), each containing
completed call count, summed wall-clock microseconds, and seven exclusive
buckets: <10ms, 10–<100ms, 100–<500ms, 500ms–<1s, 1–<2s, 2–<5s, >=5s.
The marked Dart target wraps the same serial awaited calls and their same
per-call timeouts; the native method, parameters, result, errors, PCM count,
assertions and renderer/control code are unchanged. A successful call's time
includes native work, thread scheduling and channel overhead; this does not
separate GPU, readback, or channel internals. It uses a monotonic stopwatch,
a small constant-size in-memory histogram, and no extra native calls or
writes. Timing is included only at the existing atomic checkpoints. A
failed or in-flight call and progress after the latest checkpoint are not
included (a timeout at `pcm` may leave up to eight current PCM calls unknown).
No per-preset payload, samples, paths or raw log is retained.

The host requires exact-source schema 2, closed four phase rows, fixed bucket
counts, nonnegative bounded values, and counts consistent with the exact
persisted catalog phase and accepted ordinal; final first receipt requires
all 552 selection, 552 selection-state, 4416 PCM and 1656 frame calls. The
fixed file cap is 2048 bytes; unrelated diagnostics still fail closed.
The host keeps original terminal response and first/cold/corrupt assertion
receipts independently mandatory. Portable tests validate fixed aggregate
shape, count drift, duration bounds and zero-driver success checks; Dart
host-level tests validate call/error preservation and persistence only at
an existing checkpoint. No native timing or throughput improvement is
claimed. No change to existing deadlines, source admission, or deployment.

## Exact measured continuous Intel budget alternative (held, no dispatch)

The actual Intel run `52544236757`, job `162569656986`, exact source
`e9d983331d9c76d957bd18f3a9997b80263ef80b`, retained artifact `18156438630`
(1064 bytes; SHA-256
`e840e2b424e9d96a8b35e4cf939b3c84d9542b5f8d4de73b2247c0bd3fc281d6`).
Its exact source-bound schema-2 checkpoint recorded 142 fully accepted
ordinals, ordinal 142 `select` in progress, elapsed 1082.496 s. The real
completed catalog wall-call aggregates were:

| Phase | Calls | Total seconds |
|---|---:|---:|
| Native selection | 142 | 327.246665 |
| Native PCM | 1136 | 541.737939 |
| Published frame/hash observation | 427 | 0.467025 |
| Native selection state | 142 | 0.058959 |

The total measured calls are 869.510588 s; estimated 552 at that
aggregate completed rate is about 3380 s. The elapsed non-call remainder
is about 213 s (setup, ordinary UI, cache and diagnostic/control overhead,
not an isolated stage benchmark). Extrapolated first catalog completion
~3593 s (~60 minutes) precedes later actual removal and redownload.
These are measured call times inclusive of native work, readback,
scheduling/transport, not native substage profiling. No evidence supports
changing the original catalog, renderer, PCM count, frame dimensions or
error rejection to claim a speedup. The actual total job completed after
44m15s: exact unmarked build 9m35s, marked build/launch/first phase
33m42s; the existing 19-minute wrapper was the observed terminal bound.
The unseen originals can be faster/slower; no full qualification yet.

Ordinary codec run `52579496067`, actual `macos` job `162692715586`,
completed at 17:54:14 UTC (six actual successful steps including native
AudioToolbox AAC/ALAC seek). Its runner log explicitly stated
`Image: macos-26-arm64`, image release `20261215.0569`. That shows
recent intermittent available Apple Silicon capacity, not an iOS proof:
its same-run `ios-simulator` job `162692715722` cancelled with zero steps;
the previous codec run `52573714876` also had zero-step macOS and iOS
cancellations. Prefer one serial actual arm64 full proof when capacity
returns, using the existing pinned SDK and ordinary gates, not repeated
blind dispatches. A distinct held Intel alternative is available if owner
and supervisor decide to spend one longer serial runner slot.

This alternative **requires both** the existing exact held draft Intel
queue marker and the additional `ocf-ios-projectm-intel-continuous: queue`
marker; neither has been set here. The existing Intel queue alone retains
60-minute whole job, 35-minute test, ordinary 1200-second response,
900-second Flutter drive and 1140-second wrapper. Arm64 workflow and
other Apple driver templates are unchanged. Only the marked long Intel
first phase uses:

| Independent bound | Fixed long budget |
|---|---:|
| actual Flutter test | 85 min |
| integrationDriver requestData | 87 min (5220 s) |
| Flutter drive CLI | 90 min (5400 s) |
| host wrapper absolute | 92 min (5520 s) |
| whole hosted job | 170 min |

85 minutes provides ~25 minutes over the measured extrapolation for
unseen original variability and later actual removal/redownload. The
whole budget allows observed ~26-minute setup/build/boot + 92-minute
first phase + two unchanged 19-minute cold/corrupt wrapper bounds and
teardown reserve. These are fixed hard upper limits, not predictions
or a retry policy. The existing startup discovery deadline (240 s),
all native per-call and UI waits, real GL/readback/publish/error checks,
full sequential 552/67 actual PCM and pixel checks, same-process catalog,
ordinary negative, actual UI, removal/redownload and exact terminal
first/cold/corrupt receipts are untouched. A longer test-config timeout
is compiled only into the marked Intel candidate; actual cold/corrupt
outer/response/CLI budgets remain unchanged, even in that build.

The long wrapper additionally polls the existing exact verified disposable
app progress file at most once a second, only after VM discovery; no
extra native call or app write. Missing, invalid, foreign, replayed or
nonadvancing step/elapsed evidence does not renew the 300-second
no-progress watchdog. 300 s bounds the existing longest checkpoint gap
(eight consecutive 30-second PCM-call deadlines plus observation margin).
The absolute 5520-second phase cap is never renewed. The capture host
accepts elapsed above 60m only for exact-source first-phase explicit
long budget, capped at 5520s, and all existing closed schema/count/final
stage checks remain. A stall/timeout/false native result is a failure with
bounded evidence and established disposable cleanup, never a partial pass.
No source-only optimization, sharding, synthetic qualification or protective
error-gate change is claimed. The independently marked real rotation
supplement is a separate proof, not a replacement for continuous catalog,
actual cold/corrupt, physical device or release admission. No remote,
provider, device, signing or publication action was performed here.

## Actual ordinal 487 composite-phase failure (held diagnostic)

Exact continuous Intel source `c3410cb0f1068cd298ac0522781fe3328cc341fb`,
run `52601551649`, job `162768471809`, artifact `18183568219` (1343 bytes,
SHA-256 `7ef5ccc7fd41de172971bf45acea6cffeb7f38b1adada0b08441f4ac4882d72a`):
487 originals completed in one actual native renderer. The terminal
integration response was observed; this is **not** a wrapper budget,
provider capacity, or no-progress timeout. At ordinal 487, phase `select`,
`selected:null`, `selection.state:native-selecting`, `selecting:true`,
`failed:false`, pack ready 552/67; the last published sequence 4384 and
PCM count 1994752 were unchanged. Those counters equal the initial frame
plus all nine rendered frames per prior completed ordinal, and all eight
512-stereo-frame PCM calls per prior ordinal. Actual frame phase was
`render-frame`, renderer mark 108, last frame 160×128 and varying pixels.
The retained actual integration TestFailure is the catalog terminal witness
from the common catch. The original exception class was not preserved.
Because the awaited 30s selection call had not assigned its result while
the actual native worker was still in render, the evidence is consistent
with that per-call timeout, not an explicit rejection or GL error. Do not
claim the exact exception, native hang vs slow completion, or particular
original shader content are established. No preset was fetched or edited.

Prior completed aggregate timing: 487 selection calls total 967.949442s
(mean 1.987576s), 3896 PCM calls total 1461.951028s (mean .375244s), 1462
frame observations 1.763557s, 487 selection-state observations .255061s.
The checkpoint elapsed was 2560.866s (~42m41s) and measured completed call
sum 2431.919088s. At that aggregate rate projected full 552 plus observed
non-call remainder is ~2885s (~48m05s), before later real removal/redownload.
The long budget was adequate at observed throughput; no broader deadline
change is justified by this terminal failure. Unseen work may differ.

In pinned ProjectM, mark 108 is immediately before
`m_finalComposite.Draw(m_state,m_perFrameContext)`, followed by optional
old-school texture flip and then mark 109. This interval includes mesh
initialization, hue colors, GL buffer upload, shader variable/texture
binding, draw call or legacy echo/filters, and unbind/flip. A mark is entry,
not completion; asynchronous GPU work can block at a later API, so even
a finer stage cannot on its own prove underlying GPU instructions.
The proof-only fixed lock-free marks now distinguish 120 mesh, 121 hue,
122 GL setup, 123 buffer upload, 124 variables, 125 draw, 126 legacy echo,
127 filters, 128 VAO unbind, 129 shader unbind, 130 composite returned,
131 legacy flip (same offsets +100 for transitioning role). The source
preparer independently strips only the added numeric marks/declaration
and requires exact byte-equivalence to both pinned upstream renderer files;
no render, GL, fallback, audio, shader or preset behavior changed.
The marked terminal catch also saves a closed exception class
(`timeout/platform/assertion/other`) and elapsed milliseconds since the
latest phase checkpoint, before terminal native probes. No raw errors,
paths, media, payload or unbounded timing fields are retained. The old
30s selection and PCM per-call deadlines and all other qualifications
remain unchanged. A future exact allowed native run can determine which
substage/actual exception blocks the original; do not skip ordinal 487,
substitute a fallback, or claim a repair from these source diagnostics.

## Routine native catalog sampling versus explicit renderer qualification

A routine ordinary product proof does **not** render 552 visualizer presets.
Its exact checked-out tree is compared locally with the pinned PR base tree;
renderer, original-pack, native audio/rendering code, native build/toolchain
and relevant dependencies select exhaustive scope, as does an explicit
`<!-- ocf-ios-projectm-exhaustive: queue -->` marker. Unavailable base/source
holds instead of guessing. The separately marked Intel diagnostic and held
8-shard catalog workflow retain their exhaustive scope and all original
bounds/admission constraints; do not launch both exhaustive routes merely
because a routine app change occurs. Existing started jobs are not canceled.

The ordinary representative scope selects 21 canonical ASCII ordinals from
the exact pinned pack (the sample plan's manifest digest agrees with the
previous independently verified native manifest). It includes beginning,
intermediate catalog ranges, adjacent middle/end switches, equation-only,
shader-only, parameter-only, textures backed by real named assets,
multi-texture, random-texture references, and the previously troublesome
486→487 transition. Eight real serial PCM calls, exact hard-cut selection,
non-stale native texture/frame/PCM evidence and negative invalid-preset probe
remain mandatory per chosen ordinal. The original ordinary app consent,
5 source modes, live gallery/rotation, fullscreen, pause/resume, playback,
cache removal/redownload, cold restore, corrupt-cache rejection and exact
unmarked/marked build/exports remain mandatory in either mode.

The actual owned cache is separately validated after first-route success:
outer lengths and SHA-256 of both pinned ZIPs, 552 distinct preset names and
67 texture names, bounded member reads with CRC and SHA-256 for every member,
canonical manifest hash, and exact representative member identities and
texture stems. Only aggregate digests and counts are reported; inventory is
not proof a preset rendered. A representative first-phase receipt requires
exact selected ordinal list, `presetsRendered: 21`, `catalogScope:
representative`, `allPresetsRendered: false`; exhaustive means exact 0–551
and `allPresetsRendered: true`. Progress validation likewise checks actual
planned ordinal rather than a fabricated sequential checkpoint. Failed or
missing receipts hold. Neither scope proves physical Apple device,
installer, signing, App Store or wider release qualification.

Based on the previously observed ~5 s serial native selection+PCM per
finished preset, 21 routine visits versus 552 remove 531 visits (96.2% of
catalog-only work), reducing an estimated 46 minutes of serial native catalog
progress to ~1m45s. Actual setup, build, download, product UI and cold/corrupt
phase timing is separate. Do not report this estimate as measured hosted CI.


## Same-instance host-overhead reduction (held)

The previous real Intel continuous run reached 487/552 then timed out.
Measured selection cost was 967.95 seconds, PCM calls 1461.95 seconds
(3896 completed calls), and frame and state reads 2.02 seconds combined.
That is actual wall timing; no claim of a native GPU bottleneck or
improvement without a new exact hosted result. The held continuous proof
now transfers the same 512-frame synthetic PCM chunk once and performs
eight actual serial render/publish operations on the same native worker,
rather than eight Swift/Flutter round trips. Each must succeed before it
can count: final published sequence advances exactly eight and accepted
PCM exactly 4096 stereo frames. The native durations and full batch wall
duration are separately printed by ordinal; bounded progress timing counts
all eight completed native operations and does not fabricate channel
latencies. Ordinary playback, actual gallery transitions, shard proof,
exact 552 ordering, all pixel/PCM and cache gates remain independent.
The long separately marked Intel budget is unchanged; test this revised
proof against actual Simulator results before considering performance proven.
