# Apple TV detailed Guided Visual Meditation: held source qualification

This is a **separate, unadmitted source increment**, based on held native
recording-cache draft #574 (`ff48c9e52e0e8695ffdfa50ae8478fbd5f354748`).
Offline catalog and the original silent visual timer (#545/#547) are already
merged; this increment does not rename, replace, or time either. The exact
ordinary guided migration input is #589
`20f97a09b816f167647a574cba9b3d7e72f18d5f`; a later merge must reconcile both
heads and reverify the pinned input data. No distribution target or release
workflow is changed. The new route requires **both** `OCF_TV_RECORDING_DEV`
and `OCF_TV_GUIDED_DEV` and a separately staged exact data bundle; absent either,
ordinary/native distribution behavior remains unchanged.

## Current exact qualification target (supersedes earlier incremental receipts below)

This is still a **held source-only candidate**. Active source baseline is owner-approved sanitized #591 `ba04111c766a362b9075165db6119d0afa85c87f`, previously reviewed #589 `20f97a09b816f167647a574cba9b3d7e72f18d5f` for identical input pins, plus owner-required exact recovered original ring source `0efa7a698eb68bc7c48fa24be1044db1a5a9fa8e` and original pre-.30 source `ef10646b1c5ca598677c5988609e955d74872234`. Exact held TV recording base #574 remains `ff48c9e52e0e8695ffdfa50ae8478fbd5f354748`. Reconcile without copying unrelated drafts; the three reachable historical/current shared-source Git objects must be present. Current approved #591 head `e6ab991f6f7e77339f2645d4cd07ebf8e4290fce` is required and all 25 source inputs verified, with only expected restored ring painter and awake/viewport playback contract changes. Recovery and pre-.30 original commit objects are remotely unreachable; preserved minimal exact original unwind source-only fixture SHA `d86f689fc4de9a53339c3ba014ffab300a9d888f9b18c2d4639eebc4463dc993` independently verified locally, plus original full painter/method digests. No private media fixture. Current schema **16** payload SHA **`5ee534e6f045cd56f44d8ae655f6b3a78c8fb5d3b126fdd221755720a3483022`**. Generate with existing approved Dart 3.14.0 and Node toolchain:

```
PYTHONDONTWRITEBYTECODE=1 python3 tvos/product/project_guided_native.py --repo . --output /tmp/<owned>/GuidedNative --dart /path/to/existing/dart
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tvos/product/Tests/Guided -p 'test_*.py'
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s packaging/apple/tests -p 'test_tvos_*.py'
```

All eight original detailed Paths scenes, all three original source Cosmos scenes, original four preparation painters (including owner-recovered ring and owner-approved resonant tuning), REBAL/Energy Ball, chakra/body map/Energy Bar, conversion box with actual ten original personal templates, source map/Journey illustration, source independent single-engine mixer and native guided idle ownership have **source adapters**. This is not an Apple TV release, actual native compile, headset/remote/device/pixel quality/performance or audio qualification. Device-managed audio importer/File transfer and private design image/file transfer remain gates; only existing authorized bundled rain is locally present for the separate mix, official Focus/Farfield offers metadata only; 60 verified composites are not split into lanes. Full WebGL↔native light/material/particle/shadow and bitmap/font/transition equivalence, other manual/foreground composition choices, real source media selection/import and device source routes remain explicit. No private user saved designs or raw media accessed; no audio fetched, native build allocated, sign/merge/publish or ordinary distribution target changed.

**Hosted source-projection failure and exact portable correction:** #574 head
`69bd5624ec5cefd9510ddef230af8b5df80ab0de`, run `52463241168`, source job
`162296962735`: pinned source reconciliation and Node/Dart setup passed;
portable projection produced schema 16 manifest SHA
`bba7728abf24bd0a7e00a82be5f6d2b93f7dc8b7d1e72a9e275313cd3b54ab23`, 318104
bytes. Two source tests failed (manifest and intended plate tamper stopped by
that earlier manifest gate); native Mac smoke was skipped. No hosted artifact
was retained; the exact output SHA and length were reproduced on the existing
Pop!_OS Python 3.12.3 (default local prior review Python 3.9.6), same pinned
Node 16.14.2 and Dart 3.14.0. All 54 non-manifest members matched byte-for-byte;
recursive manifest comparison isolated a single leaf,
`poses.supine.sphereBound`: `0.9664044345836779` became `0.9664044345836778`
(one binary64 ULP). Python's improved `math.dist` norm caused the difference,
not source asset, cues, or provenance. Explicit max-scaled distance with
fixed division/multiplication/addition/sqrt order reproduces the original
reviewed radius (hex `0x1.eecc8fe27e16dp-1`) without version-sensitive
`math.dist` or `sum`. The geometric source and all original manifest,
per-file, tamper and cue gates remain unchanged. The new projector reports
bounded member names/lengths/SHA-256 and Python version (not source geometry,
cue text, raw data, or paths) before subsequent gates so future failure can
be diagnosed without uploading payloads. This correction locally restores
all 55 exact reviewed members on both Python versions; no native pass or
new hosted run is implied. The held native route must still be coordinated.

**Native prior-gate failure and held cache correction:** exact #574
`c2b1206e2c06a39fb6efe3657b87d149905c6133`, run `52466465827`, Linux
source-projection job `162307560853` completed successfully (schema 16
manifest `5ee534e6…`, source projection and original native synthetic mixer
passed; payload artifact `18122305910`). Mac job `162308351065` reached the
verified manifest and compiled/ran the original Swift recording-cache host
model. It failed at `tvos-recording-cache-rehearsal.sh` line 18, exit 133,
`TVRecordingError.checksum`. Actual prior device product/Simulator gates and
current guided model/Metal/smoke were not reached. Native evidence artifact
`18121004529`, 1,185 bytes, SHA-256
`918dbf156ecd3eb1e002fb7f457c11274aeb21cf16333974d7ff7fd19205a816`,
verified exact source and local pinned recording metadata (44,251 bytes,
SHA `5d1d98dbce529f7767251f1c03d1731b3ec678f3b444cd4a88256879675ce8ef`);
`cache-model.txt` was empty and the prior stderr had no phase detail. No
actual audio downloaded; model uses synthetic `0x5a` repeated 240,000 bytes.

Static source trace isolates an unsafe metadata-cache dependency: a resumed
partial URL is reused across `regularSize(part)` (80,000 checkpoint bytes),
transport append and `fileMatches(part)` (240,000 actual bytes). Apple's
[resourceValues docs](https://developer.apple.com/documentation/foundation/url/resourcevalues%28forkeys%3A%29)
explain URL resource caching and main-run-loop invalidation; the actor path
cannot assume such invalidation. `tvRecordingFreshResourceValues` explicitly
clears URL cached values before each mutable root/file observation, both in
cache and transport. This changes no manifest, size, streamed SHA-256,
post-read size, exact offset, identity encoding, symlink or promotion gate.
This is the strongest source-supported diagnosis; old hosted artifact does
not prove which unhandled checksum throw occurred, nor actual stale size.
The next real native model must demonstrate it: the synthetic probe grows
80,000→240,000 bytes on the same primed URL and checks fresh regular-file
length/digest, transport separately records cached-before/after vs actual
path byte length, original cancellation/resume/cold-offline/remove/range/
symlink/capacity checks remain and new same-size digest corruption and bad
manifest cases must reject. Bounded stage labels and model stderr are now
retained on any terminal error without weakening the previous gate. Actual
Apple Foundation and native execution remain mandatory; Linux portable
source tests cannot establish that behavior. No new hosted run or native
pass implied by this held correction.

**Actual Apple cache proof and next Swift syntax blocker:** exact #574
`0641dc9b4314d2948bad3b12fc9e31e4ade4deb8`, run `52483939036`, native job
`162365936975`. Source projection passed. Verified owner-held native evidence
artifact `18129726650` (3,954 bytes, SHA-256
`a6722d72459c886dcc42db1c307f33df0279d1907792ebb0766bbc44bd8cb490`) confirms
on actual Apple Foundation: size probe old 80,000 / ordinary 80,000 / fresh
240,000; resume cached 80,000 before and after, actual disk 240,000; all
original cache model, corrupt manifest and digest, cold reopen, range,
symlink and capacity tests passed. This verifies the preceding cache fix's
source-supported diagnosis on the native host. The prior product Xcode
build then failed before any product Simulator or guided Model/Metal/smoke
execution: `TVGuidedOverlay.swift:128`, parser errors for adjacent `=!`
in a compressed multi-binding declaration. The new three explicitly spaced
bindings preserve recipe selection, logical negation of system or map
reduced motion, resolved light and all existing clock/sway/transition
semantics. A real pinned Xcode Swift grammar preflight now parses all
product/test Swift files with guided/recording/test flags and both actual
tvOS SDK targets before the expensive existing gate; it is **syntax only**
and does not replace any native build, prior product/recording test or
current guided model/Metal/Simulator gate. No installed Swift compiler or
Apple SDK is available on the authorized Pop!_OS, so local source checks and
portable projection tests do not imply actual Swift parse or native pass.
No new hosted qualification initiated by this held correction.

**Actual dual SDK Swift grammar pass and missing compiler diagnostic:**
exact #574 `17f0a7900f7b82674f197ca39e2dc8cb85e72f0e`, run `52524548607`,
native job `162503039173`: source projection/shared mixer passed and exact
payload verified, both device/Simulator actual Xcode Swift grammar preflights
passed all 15 files, native cache model passed, and appletvos CMake native
engine built. Actual ordinary `OCFTVProduct` Release device Xcode build then
exited 65; its summary names `OCFTVProduct.swift` and a four-file Swift
batch (`TVVisualPracticeView.swift`, `OCFTVProduct.swift`, `TVContent.swift`,
`TVPlayback.swift`). Native evidence artifact `18147045671` (4,684 bytes,
SHA-256 `b75cd429f22ac62773302e3575ca81f9bc0e7f186155ed79b36a9f2367c3f779`)
contains only the old 70-line per-log tail: no actual source-located compiler
error or warning, only a generic traditional-headermap warning and failed
command summary. The hosted step log likewise has no compiler diagnostic.
Prior native product, remote, guided model/Metal/remote gates remain failed
or unreached; neither grammar nor the source projection is a native pass.

No actual known type or API cause can be identified from that terminal
receipt, and this correction intentionally changes **no Swift product,
feature flags, source geometry, clock, or native build/test settings**.
The prior native product failure handler now scans the complete owned
configure/native/Xcode logs for recognized single-line compiler errors and
warnings (up to 64 errors and 24 warnings, max 600 characters per message),
prioritizes errors even if long warning/command tails follow, keeps
source-relative locations and strips external paths/URLs/credential-like
values. It records exact nonzero exit, counts and omitted/duplicate totals
in `compiler-diagnostics.json`; an empty diagnostic list is explicitly
not a fabricated error. The nested recording rehearsal keeps raw subprocess
stdout outside uploaded evidence, copying only the bounded receipt and fixed
prior-failure status; original nonzero exit is preserved and the original
actual product success marker is required on the success path. Existing native
product, cache, model, Metal, simulator, resource, signature absence and remote
gates are unchanged. Portable synthetic fixtures exercise early-error
retention, redaction, warning bounds, missing diagnostics, shell trap exit
65, nested receipt-only handoff and success marker; they are not actual
Apple compiler proof. The next authorized native run must provide the real
compiler diagnosis if it fails again. No rerun or remote action in this patch.

**Held native UI test source:** `Tests/TVRemoteTests.swift` includes `testHeldGuidedOriginalSceneRemoteSmoke` only with explicit `OCF_TV_GUIDED_TEST` test compilation flag. On a fresh unsigned simulator with exact staged payload, use real Siri Remote inputs across all 14 detailed manual body/field/box/Paths modes, require real scene crop pixels rather than missing-renderer labels, preserve pause/focus and independent clock, use synthetic-only personal design editor focus-exit/Save, and test Paths map return. Existing default/recording gate test count unchanged. Real selected recording cue/ring and true physical screen-awake/audio/runtime quality still require their own actual private-device evidence; the held UI smoke does not establish them.

**Serial native admission ordering:** keep prior exact #574 recording/cache and real remote gates intact; on authorized Mac source-model compile/tests first, then compile four native MSL source programs (three generated family files `Paths-Falls.metal`, `Paths-Sea.metal`, `Paths-Woods.metal` and source-inline Aurora string in `TVGuidedManual.swift`) under tvOS SDK, then unsigned native dev app with both `OCF_TV_RECORDING_DEV OCF_TV_GUIDED_DEV` Swift flags and development Clang `OCF_GUIDED_VISUAL_AUDIO` from exact shared #591. Run native mix regression with authorized synthetic fixtures before any real playback. Stage exact data only through `stage_guided_development_payload.py`; don't install/sign/publish automatically. Actual model checks use `TVGuidedNativeData.swift`, `TVRecordingCache.swift`, and `Tests/Guided/main.swift` on Apple host, then genuine tvOS simulator/physical device checks for every one of eight original landscapes, all three cosmos, original ring at actual reviewed jaw/neck 4:15 and every group, original resonant animation, actual exact body-comfort/Focus Ten, separate visual/audio clocks, scene/map/order/skin/stamp persistence, actual remote focus and true playback/seek/pause/mixer/lifecycle. Do not count existing synthetic silence as any verified guided recording. Owner-only local source and generated data remain held until coordinator admits serial run. See historical increments below for detailed provenance and gaps; they are snapshots, not current partial scope.

## Current Focus/Farfield acquisition increment (source; native proof pending)

The existing explicit Guided audio sheet now lists all 17 approved official
Focus/Farfield signal-bed choices (as well as local role-specific sources).
The pinned metadata identifiers, release tags and filenames are checked against
`assets/focus/official-beds.json` and `assets/focus/farfield-presets.json`; the
original schema-16 visual payload and hashes are unchanged. Selection alone
never makes a request. Download, cancel, remaining bounded partial, removal
and byte progress are explicit focused actions. The shared official HTTPS
identity-encoded range-transfer implementation is reused, while a separate
2 GiB disposable tvOS bed cache handles the larger FLAC sizes without
relaxing composite manifest or size checks. Promotion requires exact streamed
size and SHA-256, fresh regular file metadata and no symlink; absent/purged
files cannot be started. Playback remains the existing single independent
native mixer with all selected lanes verified before start. No audio has been
fetched or rendered for this increment. Native synthetic partial cancellation,
resume, cold hit, removal, digest corruption, capacity and symlink checks are
wired to the existing proof harness; actual Apple compilation and simulator
interaction remain pending. The remote smoke selects an official bed on the real
sheet and checks Download is enabled while Start audio remains disabled, then
closes the panel without making a media request. Managed/imported narration and ambience transfer,
Quick Play parity and distribution admission are not implemented by this
increment. No independent publication or release gate changed.

### Actual native compile diagnosis, exact run 53191758592

At `ace8ecd13508f961d4d3b482c5300a31080aad3d`, native job
`164719059074` passed the source projection and reached the actual Debug
arm64 tvOS device Swift build after its earlier native gates. Terminal evidence
artifact `18423491262` (27,299 bytes, SHA-256
`0010e721d30ba9c9fd9d86a8022995b38737478ebd65506ce6d9dec9dbbad19c`)
explicitly records PASS for the new pinned-bed synthetic resume, corruption,
capacity, symlink and cold cache model; prior recording product gates and real
TV Simulator synthetic offline cache/remote playback (1/1); and exact guided
cue-phase, seek, reduced-motion and source-box timeline model. Both grammar
preflights passed and the actual device Metal shader compile preceded the Swift
failure. Xcode 26.5
reported the three concrete errors in `TVGuidedManual.swift:659` and
`TVGuidedOverlay.swift:185`: adjacent `==.` was parsed as an invalid postfix
operator. The correction spaces all three enum comparisons, preserving their
exact branches, colors and error classification. A portable regression scans
all native TV Swift source/tests for that lexical form that the real grammar
preflight failed to diagnose. No actual guided device build, simulator smoke
or distribution success is implied until the next authorized native result.

## Exact admitted runtime inputs and actual implemented increment

- `project_guided_native.py` reads only the exact Git objects for the approved
  ordinary Stillwater runtime HTML, anchors, and independently reviewed cue
  receipts. It verifies source SHA-256 and each of the three original GLB
  hashes, validates the closed GLB layout, retains all position, normal,
  vertex-color, index and PBR material data, and projects native mesh buffers.
  There is no raw private kit, Blender scene, video, source recording,
  protected audio, external model, or inferred body geometry. The original
  OCF user-supplied model attribution/license and runtime provenance are in
  `docs/third-party/stillwater/INTEGRATION.md` and its bound receipt in the
  pinned #589 tree. Derived native buffers are not duplicated in this branch.
- Real detailed geometry: seated 92,112 triangles, standing 93,864 triangles,
  supine 93,936 triangles, 63 exact named anchors for each pose and four
  independent mesh/material groups retained. Native SceneKit source uses
  actual vertex colors, normals and PBR materials (not a lightweight figure).
  Source energy-ball envelope uses the exact heart seed/body-center anchors,
  original 78% surround + 22% further expansion and bound from the original
  sphere center; 88 rings × 108 segments, and 42 REBAL strands × 106 segments
  with original 12-second rotation and actual pose frame axes. These are
  **native geometry/phase ports**, not a claim of pixel-identical WebGL glow,
  shader, particle or full scene parity.
- All 60 #574 recording offers match the reviewed preparation cue source by
  exact asset ID, exact encoding SHA, publication manifest SHA and rounded
  duration. 1,161 measured phase rows projected (60 settle, 780 relaxation,
  19 Energy Ball, 180 conversion box, 120 Focus Ten and 2 resonant tuning).
  The source adapter covers settle/resting body, exact named body-region
  highlights, and body-bound Energy Ball + REBAL overlay for the 859 relevant
  rows. Remaining 302 rows are explicitly unavailable visual adapters, and
  gaps are not assigned a scene. No guessed sequence, title lookup, audio
  analysis or sibling encoding reuse. Verified cache result is the only
  possible recording identity; actual native elapsed time and duration must
  pass matching bounds. Seek and pause do not advance an independent timer.
- Remote overlay attaches to the existing native recording player and uses its
  actual pause/resume, ±10s seek, stop and master volume. Back returns to the
  recording without stopping/restarting it. Independent pose/orbit/zoom are
  saved locally and reduced motion controls respect the system. The default
  guided pose is the resting supine form for settle/relaxation and seated for
  Energy Ball, with an explicit saved pose override. Existing silent mode,
  verified cache, library, favorites and lesson remain separate. The audio
  in a verified completed recording is a composite stream; this adapter does
  not pretend to independently remix its already-mixed components. The
  existing master volume is not labeled as separate narration/bed mixing.

## Qualification procedure (held, credential-free, serial Mac capacity only)

1. Historical increment 1 qualification procedure; use current exact target above instead. Reconcile exact #574 and #589 source after previous native route gates.
   Fetch the exact #589 commit object to the isolated working repository (no
   private artifacts). On the development branch run
   `python3 tvos/product/project_guided_native.py --repo . --output /tmp/<owned>/GuidedNative`.
   Expected manifest digest `3a2759f35fbf42d038e67d44ec3ab28f13ed4e5690d142e8874a6fbddf3c6874`.
2. Run `PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tvos/product/Tests/Guided -p 'test_*.py'`.
   This requires the exact pinned source object already present; tests verify
   deterministic output, mesh cardinality, tamper rejection, exact encoding
   rejection, and fresh unsigned-development-only staging. Four tests passed
   on the isolated Linux host. Swift/SceneKit/tvOS SDK is not installed on
   that host, so do not claim native compile or rendering from these tests.
3. When serial hosted Mac capacity is available, first re-run the prior
   #574 actual recording/cache and remote acceptance untouched. Then use its
   verified pinned engine + FLAC inputs to compile **unsigned development**
   OCFTVProduct with `OCF_TV_RECORDING_DEV OCF_TV_GUIDED_DEV` in active Swift
   compilation conditions. Compile and run `Tests/Guided/main.swift` along
   with native data/recording model sources for actual source-phase boundary,
   reduced-motion and backward-seek checks. Stage only into a fresh unsigned
   `OCFTVProduct.app` using `stage_guided_development_payload.py`; that
   script rejects other identities, signatures, payload tampering and
   overwrites. It is deliberately not part of the distribution build graph.
   Capture genuine detailed native pixels, first/second pose and retained
   remote focus, actual playing/paused native clock and seek; prove no extra
   audio or rendering while behind another screen. Use a valid authorized
   selected recording/cache to validate source-bound sync; do not label the
   existing synthetic silence as a reviewed guided recording. The synthetic
   recording has no matching identity and must not expose the guided route.
4. Verify actual tvOS device rendering, audio continuity, remote/VoiceOver,
   retained settings and frame/performance before a full release claim.

## Remaining scope (not complete guided parity)

Conversion box (hinge/layout/templates, labels, personal objects), full Paths
backgrounds and transitions, cosmos/Focus Ten, resonant tuning animation,
Energy Bar lesson, seven chakra vortices/labels, complete five-layer Living
Body Map (body-region highlights alone are not the Living Body Map), original
particle/shader appearance and manual/guided scene editor choices need their
own native adapters. Their exact existing assets/semantics are already
reviewed in #589 and must be used rather than invented replacements. Native
TV user-media/Focus Journey source assembly, independently adjustable
bed/narration/ambience via the shared main guided mixer, exact custom cue
serialization and follow-focus background options, full accessibility and
settings migration remain distinct gates. The native scene rendering source
here is not a claim that all these features work or that any tvOS installer is
signed, published or available publicly.

## Successor: detailed conversion-box geometry and timed placement

The next held increment projects the exact admitted Light and Box runtime
`4826431a67106b44db1de0187001afc1f6f6ed42fca7cc8549f390eaa9dbc952` from the
same source object. Original box and token GLB hashes are
`bd9e1152168f6a22d16442158bf186ac28fe4be5eaf82f80174d3508d787dd5c` and
`c3cad06e0987f357e7e79ab64fded1d503ffee5a935e6f9ca381b51b7ffbea41`; 12
body/lid groups and all 13 exact source symbolic meshes, materials, bounds
and 5-language labels are retained. No raw kit/duplicate GLB or picture data
is committed. Schema-2 resource manifest is
`ea6643001bbd755a04a543096feab6efe95d20d79c663a111e9d50a7556e95de` (supersedes
schema 1 above), exact development staging validates both new mesh buffers.

The actual source hinge at `(0,1.16,-1.01)` rotates by 105 degrees; source
`guidedRecordingBoxPosition`, `sequence`, `ease` and `chamber` placement
formulas preserve open/place/close phase extent, ordered token placement,
resting normalization, reduced motion, and default original four tokens.
Remote symbol selection keeps all 13 source IDs and labels individually
accessible, choices are saved independently; no picture or personal text is
read or inferred from narration. Native source now covers 1,039 of 1,161
measured cue rows, including all 180 conversion-box phases. Remaining 122
(Focus Ten and resonant tuning) remain explicit unavailable visual adapters.
The source box geometry port does not yet reproduce the exact original WebGL
shadow/texture/grain shader; native personal text-shape editor, 10 reusable
shape templates, editable inscriptions, picture input and design migration,
all visual option parity, and native device proof remain held. Four portable
projection/staging tests and 38 prior tvOS source guards pass (2 existing
skips), but no native compile or rendering is claimed.

## Successor: native detailed independent manual modules

Schema-3 payload supersedes prior resource manifests; exact manifest digest
`910b8ceca8d0ad073dc8b3831ed8cc1a7edebb708cbef157e8b403c680c8ccad`.
The projector extracts and evaluates only the source-pinned, reviewed pure
`systemArt` and `createEnergyBar` geometry/sample kernels from Stillwater
HTML, with no browser, network or personal media. Five anatomical layers
(nerves, circulation, muscles/bones, organs/glands, combined) × three actual
poses produce separately hashed source line/light data (469, 428, 423, 154,
415 paths per pose); native line geometry retains the path coordinates,
color and alpha, with native additive light markers. Each layer loads on
selection rather than decoding all 15. Seven named chakras use original
axis/display anchors and exact 13 × 39 selected funnel or 40-segment all
centers geometry; named controls are distinct from the Living Body Map.

The Energy Bar captures the original 80-second, 16-step independently authored
lesson, **not narration timestamps**. All three real pose/palm choices, both
hands, and static/moving variants yield 12 × 2,401 exact source-generated
frames (30 fps), each 27 float32 components. Original 880 capsule vertices and
1,680 indexed triangles/normals retained. Native visual source uses exact
frame center, axis, normal, extent, color, power, reference/flow clock and
camera mix, plus source-derived helical, charge and release filament paths.
The source resets to white between orange/yellow/green/blue/red; actual
portable samples verify all five source colors, white reset, selected hand,
charge acceleration and zero reduced-motion stream. Exact original English
lesson, existing es/pt/fr localized text and a newly authored zh-Hans full
lesson copy are carried; English unchanged. Source shader-driven interior
appearance and every original glow particle require additional native
qualification; scene uses native additive approximation, not pixel-identical
WebGL appearance. Body-region source labels retain actual anchor names.

`TVGuidedManualView` is a distinct held **independent** visual practice overlay
from Library and the existing audio lesson, with six detailed selectable
modules: REBAL, Energy Ball, Chakras, Living Body Map, Energy Bar, Conversion
Box. Actual source geometry, posture selection, layer/region/center/hand,
close-up, rotate/zoom, box symbol IDs, time/start/pause/seek/stop/repeat and
reduced motion. The 80-second Energy Bar uses its own authored source clock;
other manual modes use user-selected 5/10/20/30-minute clock. Remote play/pause
in this overlay changes only the visual clock; background pauses it. It
never starts, seeks or changes existing lesson audio; Back restores the
underlying native screen. It is not a claim of source-recording synchronization
for these manual studies. Saved local preferences are independent from the
old silent visual mode. Existing standard/distribution targets unchanged.

Portable source projection and package tests (4 plus existing 38 with 2
expected skips) pass, but native Swift compilation, real frame/couch tests,
physical device and full detailed cross-platform shader parity remain held.
Actual guided recording parity remains 1,039/1,161 phase rows; Focus Ten and
Resonant Tuning adapters, detailed Paths/cosmos, full personalized box editor,
all granular visual options and layered audio/TV Journey assembly are still
outstanding. Full source-defined feature admission requires real native proof.

### Native preparation painter source adapter (increment 4)

Schema 4 payload manifest `9193107bb2716f0b9417f164676d32cec49f209ec939b2119987104f21934b12` stages the exact approved runtime seated WebP (`5bd6a26e9fe5f1ef6bb9ee71740ce0df23b6e632afba7bf7e1e54d420b09c058`) and pins the original Dart painter, pose anchors and playback source. The native Canvas ports the real Focus Ten receding arches, luminous horizon, beam and paced motes; resonant tuning rings, twelve sampled pressure-wave strands, source interpolation, seat rings and motes use the actual original symbolic effects and clock. It uses the original seated plate, not an alternate avatar. Hold freezes at cue duration and reduced motion uses zero time plus midpoint progress; clock is exact selected cue, not estimated narration. The original art explicitly says that its asymmetric swell is an illustration, **not a breathing timer**. No spoken breath instructions are inferred. Fixed source pose controls are disabled in these two scenes. Missing original sky/background map integration, special shader blending, device visual parity, decoder and Canvas availability remain explicit.

Source adapters now cover all 1,161 exact reviewed preparation cue rows (60 selected recordings). This is **source coverage only**, not runtime parity: actual native compile, on-device focus, audio transport, pause, seek, timed hold, art quality, locale and persistence must still be proved. Paths/cosmos background, full independent mix, personalized box editing, full guided Journey authoring/import/export and all release gates remain held; no Apple distribution target change.

### Detailed native Paths Aurora lake (increment 5)

Schema 5 manifest `506311fa04aad4acda0a8f14ff59b72fbc3be943011f1b43f57acf0ce8654b8d`, exact Paths ordinary runtime SHA `0ef8fbdf70c0021f4c28a32ed061848efcc1b02af9894229ab06a1b049ba65f4`, original `renderSky` kernel SHA `b57f658598111c748e6636cecb132232ef02c5f44852337314ec80191600879e` and exact 512×512 RGBA source noise SHA `35ba68f5db0b37852260816eb037cfe6ea316828050c290190f15348af0e819a`. Native Metal source ports actual detailed aurora ribbons, sampled stars, lake reflection/ripple, moon and three mountain layers; uses original source shader equations and mipmapped repeating noise. No still image or alternate generated landscape. Manual independent Aurora mode has flow, named source light swatches/rainbow, camera center and bounded pan, pause/seek and reduced motion. Exact source clock preserves accumulated wind across loop; seek re-anchors using active flow. Saved view controls, native drawable cap matching original normal-resolution cap. Native Metal shader compile and image/performance/transition/device proof remain **unverified**, and UI uses 30Hz manual timer rather than source normal 60Hz, discrete couch flow choices and no full user-authored recipe map. The seven other Paths scenes (surf, beach, forest, meadow, cave, passage, falls), foreground/background combination and original crossfade, Paths map import/export and focus/Journey progression remain explicit gaps. No claim to equivalent full Paths or cosmos.

### Native source Cosmos ambient and gaps (increment 6)

Schema 6 manifest `e9218dd8f51d8d33cf4227f4f84229645b2b2334b8faf86fb21f0f9f381c501d`. Actual pinned `cosmic_art.dart` SHA `4c32edf3f40747cf3d7d9da714da56c671e04c14d0da041d95bb08757ae68825`, all three approved runtime original WebP plates and exact seed geometry. The projector executes only the actual source `_Dust`, `_Star`, `_Field` constructors with preinstalled Dart SDK 3.14.0 (Flutter 3.50.1 exact git `ae9b586f34a8443573f82ef57c3bf914a908cbf7`), no package or network. Each field retains exact 1330 + 440 + 220 dust points, 385 depth stars and source base hue, source seeds 7331/3017/9135. All source exact geometry hashes and plates verified, no alternate PRNG. Native Canvas ports drift/roll/overscan, far dust layers, near projection, source trail arcs and depth fainting, diffraction rays, portal and vignette. Automatic reviewed cue gaps display the original star sky but stay explicitly *no reviewed cue*; explicit stars/nebula/light tunnel are ambient and clearly not narration synchronized. Uses verified recording native position, pauses/seeks with source time and snapshots reduced motion at zero. Native decoder/Canvas/performance are not device-proved. Full map/foreground background combinations, preparation illustrative user-plan mode and transition/crossfade remain held, as do other seven Paths scenes and independent mixer/Journey. No release gate or ordinary target changed. Projector requires an existing Dart 3.14.0 executable (`--dart` or `OCF_GUIDED_DART`) for exact geometry.

### Exact native cave, passage and waterfall grotto (increment 7)

Schema 7 manifest `33f33e95a52a55ceafde955feaa266d773b3b3bd65be4f46ff2251cbf5369502`. Source `renderFalls` family kernel SHA `560027cca9cfcc995d0c216004df077e86a2c554be6e179bf6c990342c3e5e6d` bound to approved runtime. Pure original geometry generator only is evaluated in an isolated Node VM, retaining actual source triangle order and packed 48-byte source layouts: cave 196,608/6,912/720 vertices; passage 211,620/6,912/720; falls 174,720/6,912/720 across opaque, veil and mist layers. Mechanical source-bound Metal shader translation preserves exact material branches for rock, moss, crystal, path, water, filament veil, mist, reflection/ripple and original background; translated shader SHA `51e93bba98b0e4048cabd0717e254e40369567cc432f11a500f25888ae45b5c7`. Native passes retain original depth test/write order and alpha/additive blend, source path travel (64m wrap), original trail, source bob/sway and pan bounds, source camera/fov, source noise, wind/speed integration over loop/seek and reduced motion. Asset and shader stage integrity verified. Original CPU frustum optimization not yet ported: GPU clips full exact mesh and performance remains unproved; native compiler/shader validation, real rendering, device remote and full scene quality remain gates. Paths source adapter now covers four of eight actual scenes (Aurora, cave, passage, falls); surf/beach and forest/meadow and all composition/blend/custom map/Journey gaps remain held. No ordinary target/release change.

### Exact native ocean surf and beach walk (increment 8)

Schema 8 manifest `a0699b410f2f5330519ec3f022f09539dcc76cc59d2002b35d800ab6e34bca69`. Original exact `renderSea` kernel SHA `7d2c8b30c096b25f470cb7db1d3662568105c8e5bafe76d0f9320333c6b90971`; mechanically translated four source Metal programs preserve detailed actual sky/clouds, solar disk, headlands and moving birds; original indexed 170×188 lattice (32,319 vertices / 191,760 indices) source wave/shore/foam/sand/reflectance and continuous swash; exact shadow/flora layers of seeded palms, tufts, stones, shells and coral. Shader SHA `3749f57ac15539aa123ca4e240378fdecfd36be8feee9b15e8c31c8c3a2f31fb`. Original pure `buildCoast` dynamic geometry constructor projected without WebGL, bounded immutable JavaScriptCore script SHA `2117225c1772c6c5081c41f6d9363613de9f8031c27ebd2e20d1b2f319e3ed3d`; no native bridge, network, external script or DOM. The exact world seed algorithm, 21m sections, seven-segment window and distant mesh count remain; projector checks initial, late (137) and backward revisit (0), and native known-index hashes fail closed when sampled. Native pass order, original multiply contact shadows and depth/cull settings and ocean/beach camera/clock/reduced-motion are preserved. Dynamic JSCore, shader compile, native frame/quality and runtime pacing must still be verified, not claimed. Source scene adapters now six of eight; forest/meadow, full composition/map/crossfade/Journey and independent mix remain. No published target change.

### Exact native source forest and meadow (increment 9)

Schema 9 manifest `4333d81f399f36a004489faf0f33de04d57f89e0bfd9e6a1250aefefbe5ae18b`, reviewed original `renderWoods` SHA `a1d59a131ebb6b34b6c1bc29d74915f6a440ad1a8598f80b1f5a67ad6d4ea4b0`. Original pure source 192m periodic generator evaluated in bounded isolated VM; three exact layers forest 77,184 / 173,088 / 148,224 vertices, meadow 75,714 / 38,880 / 169,920, original 48×4m section offsets, draw ranges and near limits, exact packed 32-byte mesh layout. The original authored botanical atlas drawing procedure records all 87,743 source operations (15 painted tiles in 1536-square atlas, exact original RNG and controls) and native CoreGraphics replays them in order; no alternate image or simplified static tile. Atlas instruction SHA `ec74efdc62710d7303a205d074aa8f4972871d27fc74205752f5f90b2b932e3f`. Mechanical Metal source translation SHA `d0d0b567fbe08423e0da892a6caaf0f495a67739ee21fe0364d7cec3785e701f` preserves actual sky/ridgelines, soil/trail/bark/plant alpha/real terrain shading, directional shadows, world-space motes and additive rays. Original wrap, camera curvature/grade, section range culling, multisample alpha coverage when supported, seek/loop/motion/flow/clock and reduced motion. CoreGraphics and WebGL rasterization can differ; native shader/atlas rendering, actual target performance, remote/input/save, device verification remain gates, not claimed. All eight original detailed Paths scene families now have **source adapters**; source map, crossfade, synchronized foreground/background layering, full Journey plan/authoring/import/export, independent audio mixing and customized box remain explicit. No ordinary distribution release changed.

### Source Paths full scene map studio / regular source reconciliation (increment 10)

Schema 10 manifest `385a414002fc23d1466f81ced8dcc6b5b3db2f369a188db1b32317e710e42582`. Owner-approved sanitized regular shared source `ba04111c766a362b9075165db6119d0afa85c87f` (#591) fetched read-only and all 17 exact source pins proven byte-identical to reviewed draft `20f97a09b816f167647a574cba9b3d7e72f18d5f` (#589); both provenance IDs retained and exact #574 recording catalog unchanged. No unrelated merge. Source `paths_model.dart` SHA `a7f5f638d609c4bcb17484574bf5ab45022aefdc324c2b69990ae3f919869302`, complete original five-language `paths_copy.dart` SHA `024c4e3c5ababba2e6b716dd6a47f720880607a431c69ba4fab4d2603ce75aa5`. Actual closed source v1 map and private envelope with exact 56 slots, 2 trajectory modes, weights, source per-slot defaults/pins/Off, foreground settings, recipe/color/custom hex/speed/flow/reduced/guide/duration/resolution/loop/sway, 64KiB bounded validation and exact native local settings persistence. Source clock keeps cumulative time distinct from loop position and Journey Focus 15→21 / weighted six-step independent preview — never narration evidence. Native studio uses all eight exact scene adapters, source localized labels/hints, real remote buttons, source quality caps and 850ms ease crossfade (SwiftUI retained-surface transition, not exact WebGL snapshot proof). Source map foreground chooser is persisted; full personalized foreground composition remains unverified. Actual original Focus Ten and resonant tuning source prep Canvas can now layer on source Paths background with authored navy transparency wash and verified recording position; other body/energy/box foreground combinations intentionally held. Source original relaxation ring geometry/motion remains owner-identified missing part — current body-anchor highlight is *not* approved parity and must not substitute; await independently recovered exact shipped ring source, root serial authorization and exact cue boundaries. Device import/export UI/file transport, full audio mixer/independent tracks and all native compiler/performance/device/release gates remain held.

### Owner-required original animated relaxation ring restored (increment 11)

Schema 11 manifest `55d2cdb55d20adef0b9950f952002cfd0797df446d644e672b55b30761e7aad3`. Exact recovered descendant `0efa7a698eb68bc7c48fa24be1044db1a5a9fa8e` and original pre-.30 `ef10646b1c5ca598677c5988609e955d74872234`. Verified recovery `preparation_art.dart` SHA `fa74ada5aa466278e5b5b0506fb41cf0af44aa128f35adb2cc19585bfd2c695e`; original painter `678eef2d1d277220c07d2661ca8a78e1ad2a6fc0d6fa6f1ee31458134c1e107e`; per-reviewed-cue key reanchor `guided_playback.dart` SHA `8b091bf3fa3db523c68e7184082f5510ed891fdcea3f77b1d73827a6a4882447`. Original whole-body enclosure and far/near five arcs, glow and sparks section is byte-identical to restored original motion (SHA `c34abd4688e4973a494c7e86b9bacdc2b3f40012e0c5cb18f20573b026860298`). The projector runs the actual original and recovered Dart unwind methods on a trace Canvas, verifies every arc/enclosure/glow/side/landmark spark operation equal at four exact times × eight reviewed groups (32 pairs); four neutral overview traces contain only full-body enclosure and no invented narrow ring. Actual approved source supine runtime WebP SHA `dff6b96fd7d2fc97d42c99f1b7f41ae98683c833946ae0eb6bc0e64a611e1081`, decoded target 896 as original. Native Canvas ports exact normalized transform, original five far arcs behind original resting plate and five near arcs in front, source breathing swell/reach/arc oscillation, side warm sparks/heart glow and original neutral full-body enclosure. 780 verified relaxation rows use cue-local time and actual source fixed depth values 70/138/190/363/238/368/565/839, no old green anchor highlight or fabricated body-point cue. At 4:15 known exact recording asset `asset-6f093329c04d5da66924438f083d7fe68ef4a1496ae0125c7e58e2a176426e7e` is reviewed jaw/neck depth 138; other recordings use their own exact boundaries, not a shared guessed timestamp. Source native model tests compare ring reach, all wave heights/depths and spark counts against 36 actual Dart trace references (native tests pending authorized Mac). No original resonant tuning method or source cue changed, exact source approved. Native actual pixel equivalence, real target visible animation, playback/seek/remote and device qualification remain held.

### Shared actual guided visual audio mixer / native TV independent controls (increments 12–13)

Exact approved regular #591 native engine mixer changes carried byte-identically from `ba04111c766a362b9075165db6119d0afa85c87f`, six files `native/engine.cpp`, `engine.h`, `timeline.hpp`, `pcm_queue.hpp`, `CMakeLists.txt`, `tests/labs_visual_mix_test.cpp` (no unrelated merge). New native TV adapter uses the precise source `ocf_play_guided_visual_mix_v1` and `ocf_guided_visual_mix_gain_v1`, existing one app-owned engine/output, one absolute 48kHz timeline, repeated bed, naturally ending single narration, source ambience lane and live independent bounded lane gains plus explicit saved master. No second output, no implicit audio on visual entry, no stopping other active playback. Paths and detailed practice settings separate audio start/pause/resume/stop from visual clock, preserve source preference schema 1/2 and source minimum/duration rules. Schema 12 exact payload manifest `2935b777fbc3110dac72f008ec46f9c2aeea1823208a4238cf033126fde4785b` includes *metadata only* for original 5 numbered and 12 Farfield source Focus beds and existing source bundled rain asset (12 s / exact SHA `df1e6d350dd101459c99c73d18f8e1d2b3d36ca3e993f75d30ed725490c0dd4e`), no downloaded or newly generated audio. Closed app-owned local source receipt resolver checks typed roles, standalone/not scripted, exact safe key, official identity, size, SHA on explicit start, non-symlink, duration, no duplicate role claim. Existing native 60 composite catalog records are not treated as separate bed or narration. The only presently available source in normal TV bundle for the independent mixer is the already-authorized rain asset; actual official Focus and separate narration managed imports/transfer are not admitted, no external audio fetched and no misleading availability. Native managed importer UI/file transfer, actual ABI compile and hardware audio/mix/role/seek/transport/screen-awake gates remain held. Existing development bridging header compiler define is private development project only; distribution project unchanged. Exact source shared native mixer regression carried but not run locally owing no heavy/native allocation.

### Exact original body-comfort flower and remaining preparation sky (increment 14)

Schema 13 `1197bb1876690c9720ac08814687d1d564bbcb08f74e8490581772962272c5db`. Verified original pre-.30 vs recovered source body-comfort flower/petal/descending motes method byte-equal SHA `c0a50f1b3a316a4e49a77b6377c5817502cea35bd688eb29d3d35d7a7f2117c9`, physically owner-approved resonant source method byte-equal SHA `f6814fbe20a6cd8b3782250dce4e7cb6070d7cb95231b93b2b1744fec20fc4d5`, original Focus Ten threshold byte-equal SHA `8e6126acbf221026d41f09b080519c5fc645fa2c9116dd3462e406e3110f24df`. All 60 body-comfort verified rows now use original seated runtime image, native translation of original golden lotus front/back cubic petals, halo, exact settle easing, breath, arcs and descending motes instead of a static posed-body scene. Source `lightweight_art.dart` detailed practiceSky 86 source stars, gradients/mists and actual poseLight _mist shape now rendered when source Paths background Off; all four prep scenes preserve source foreground art and exact map reduced-motion setting. Native real render quality/compile/device proof still held; no change to original source art or verified cue receipt.

### Guided native TV screen awake ownership (increment 15)

Mirrors owner-approved current guided route + actual active/playing policy confirmed by independent shared screen-awake agent: reduced-motion/static content and controls transitions do not invalidate playback ownership; pause/end/cover/dispose/real background release; transient inactive focus is not genuine background. Parent `TVProductView` remains sole UIKit idle-timer owner, combining unchanged old ordinary lesson/silent visual policy with guided verified recording ownership and manual Paths/other visible visual clock callbacks. Hidden audio settings, box/scene editor and closed routes release independent visual hold, opening audio settings pauses independent visual clock (audio can continue separately). No extra global wake owners or audio-only screen lock. Genuine background pauses and releases; transient .inactive guided visible recording playback is retained, ordinary audio policy unchanged. Native lifecycle/device screen proof remains held.

### Actual original conversion-box personal design and source template shapes (increment 16)

Schema 14 exact manifest `fe7f8b4eebdf3f9f692f7124dc7a3156f69c68d9694b7251d7cf83eb341b2dcf`. Original approved source Light Box geometry builders `makeCoin` SHA `bea034f98c2f1dcadf340aa0d34bd1a41a05d47f1aab1a343d8aa8d54ba2f35f`, `contour/buildObject` SHA `bce18ed78402cad06d36481be9a458fb9aff7fd7269a5408492f7c05ed677565`; exact ten personal template geometry binary 112,400 bytes SHA `9d6d8cd2a64744c4701ce31694fab3f4874e12796fa243777f5a66bead5e5745` (coin 831, card 448, stone 896, tag 98, cube 448, chat 210, list 448, wall 448, ember 210, night 896 triangles). Exact source base 13 built-ins + personal capacity 12, tray 13; future shape source fallback card; original localized shape names, 14 suggestions and six authored skins. Original source `importDesign` SHA `62f3c68a1dd2dffb4151ca8064b279266dd9b5d961f9673408e95843b9653edb` executed against five synthetic-only fixtures: v2 chosen order, v1 slot 12→13 expectation migration, duplicate indices rejected, control inscription rejected, unknown future template retained. Synthetic 1px PNG fixture only; no real personal designs accessed. Native version1/2 checked private design schema, source text/grapheme/label constraints, bounded explicit data-image PNG/WebP validation, app-private atomic Save/restore, exact source geometry and tray sequence for personal items. Native original object stamp semantics (source 512-square motifs, safe label rect, whole-word/grapheme wrap, ink contrast, shadow, explicit image crop, source UV), color tint and custom skin projection, source lapis/wood/marble `finish()` albedo equations sampled on native material UV using exact original source noise SHA `35ba68f5db0b37852260816eb037cfe6ea316828050c290190f15348af0e819a`. Native CPU level-zero sample grid and SceneKit PBR shading differ from original WebGL full shadow/environment/pattern/mipmap shaders and need real-device art verification; no shader parity claim. Native editor source includes personal/new/duplicate/remove/reset, chosen order, source shape/suggestions, text/glyph/hex controls, explicit Done/Exit keyboard focus, source paint skins and grain/color; actual device image/file import/export transfer not yet admitted, model serialization/import exists and image removal/rendering possible only for explicit supplied design. No existing real private data opened or logged. Native source tests compare synthetic fixture semantics on serial Apple host pending; Linux exact projection tests check source importer, geometry, texture identity and tamper rejection. Existing native and release gates unchanged.

### Exact frame-anchored cues and explicit source illustration choice (increment 17)

Schema 15 `f561eaa5adfe0dc2648d9492fa5acafc459348ca5ad12ef5ed742967d15305b7`. Original source `GuidedPlaybackPlan.at` explicitly rounds native elapsed back to 48kHz frames instead of flooring floating-point milliseconds; native recorded cue membership now does exactly that (receipt ms endpoints ×48), continuous cue fraction preserved. Exact original `EnergyBallCycle` source SHA `2387ed863352172e14b6d6c6145dd7e8c76a8694cd5326e0971d805fdef84835`, integer-cycle source positions/rounding and withdrawn motion anchor, optional REBAL source default off, explicit native choice; no automatic extra field when not selected. Also adds actual original source `GuidedSceneChoice.preparation` explicit independent visual illustration across six exact source-weighted preparation slots, starts at user's explicit choice/restart transport origin, source 48kHz weighted integer endpoints, source box 20/55/25 illustration phases, original relaxation illustrated sweep landmarks, separate cue label clearly *not synchronized to narration*, never creates recording cues. Source map and exact reviewed recording mode remain separate. Native source fixture tests cover every known cue-start frame boundary and synthetic weighted illustration transitions; real native Apple tests pending. No new audio or native release.

### Reachable exact-head native proof routing (increment 18)

Current schema16 uses remotely reachable current #591 head `e6ab991f6f7e77339f2645d4cd07ebf8e4290fce`; 23/25 prior source pins match byte-for-byte and two exact expected source changes: owner-restored original ring painter SHA `fa74ada5aa466278e5b5b0506fb41cf0af44aa128f35adb2cc19585bfd2c695e` (exact recovered original) and `guided_playback.dart` SHA `5e641cbe181a97cb2960235b382be198b4251f19bba0e0bc0932682e34c71237` (approved viewport/current visible awake policy, original per-cue reanchor unchanged). Historical source `0efa7a...` and pre-.30 `ef106...` not remotely reachable; the minimal verified original source-only unwind fixture is pinned and compared to local original object when present, and every projection executes actual original/current source traces. Shared six native mixer source inputs equal current #591; #574 catalog unchanged. Native workflow source `.github/workflows/apple-tvos-guided-native-rehearsal.yml` enters only for same-repo open draft existing #574 branch targeting main and body marker `<!-- ocf-tvos-guided-proof: queue <exact-current-head-sha> -->`, excludes existing independent marker `ocf-tvos-recording-proof: queue`. Parent must allocate serial Mac; no dispatch in this source task. Linux pinned Node 16.14.2/Dart 3.14.0 source projection and exact original shared native synthetic mixer test then one-run 1-day approved source-derived runtime data-only handoff to Mac (no audio/private saved designs/installer). Mac exact Xcode 26.5 17F42, prior untouched recording/product proof first and failure terminal, Apple host Swift model, actual four MSL modules with both tvOS SDKs and framework membership checks, unsigned device+simulator dev build, exact resource staging into actual build-for-testing xctestrun host app and test-without-building opt-in native remote source smoke. Script exports private evidence logs and attachments only, never app binaries/installers. Physical device/real verified recording cue and owner-preview art quality remain held. Prior existing #574 actual run 52285171449 had cancelled job with zero steps; subsequent marker absent/skipped, neither is pass. Previous draft workflow remains unchanged.


### Exact native executable proof correction

Run 53195835876 at e16847b, artifact 18424228394 (SHA-256 1436d41755c1e54aad00363e287242fdd27e69fddd52771cf99b31b53655567f), passed the prior actual recording/product gates, Apple-host cue and pinned-bed model, native Metal compilation, unsigned device build, and simulator TEST BUILD SUCCEEDED. Native guided XCTest did not start. The simulator build linked OCFTVProduct.debug.dylib and a separate executable stub; the first symbol grep against that stub failed, leaving the simulator export receipt empty. The held proof now explicitly builds both SDK targets with ENABLE_DEBUG_DYLIB=NO and validates the nonempty actual executable, rejects split debug/preview bundles, records all four required exports with diagnostics, and still invokes the original xctestrun remote smoke. Positive/negative shell guard tests validate admission with synthetic nm outputs only; actual native execution and distribution acceptance remain pending. No product code, resource, signing policy or production build number changed.
