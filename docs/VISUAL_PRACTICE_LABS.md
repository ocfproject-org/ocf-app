# Visual practice Labs — independent Android rehearsal

This branch starts at current App main and carries forward the existing
`org.ocfproject.ocf.labs` application identity and ProjectM native renderer.
It does not modify an installed Preview/Play app or its app-private data. It
is not a new production release. The initial **Visual practice (Labs)** button
on Play opens a silent, interactive, schematic two-dimensional Energy Ball
study. It illustrates a small sun at the heart and its expansion into a
surrounding sphere; gently turning, keeping it, or withdrawing it through the
heart are separate choices. No synchronized narration, breath, therapeutic
claim, physiological detector, actual render-provider admission, or live
playback integration is implemented. The four-second expansion is a preview
transition only, not a lesson duration. No visual image is required.

Appearance choices persist locally in `visual-practice-labs-v1.json`. Their
bounded `selection` subset follows the visual engine's `AppearanceSelection`
contract at `4d1d450f0e8bfed573e75c07e40bca71a099646c`; stable logical object
identity is independent from the actions. `size`, `motion` and no-image are
local practice choices; this file is not a cross-app import format. The
source mapping for the actual practice lives separately in the visual engine
and the owner-reviewed OCF Core Energy Ball material. Guided two-round lesson
timing, box materials, REBAL circulation/direction, chakra sequences, scenic
waterfall-to-cave and procedural render assets remain separate future modules.

The screen respects the device Reduce Motion setting, allows turning off
motion in the app, does not begin motion automatically, and stops on background.
All new copy includes EN, ES, PT-BR and provisional FR. Existing locale
admission remains unchanged: actual ordinary-language payload authorization
must not be fabricated for a Labs package. This first unmarked Labs rehearsal
uses the existing English default; source translations are not an assertion
of installed multilingual parity. Rebase and stage an admitted Labs-specific
locale package when the independently reviewed locale release is complete.

## Build and verification

Use the pinned Flutter/Gradle/NDK environment and stage both measured renderer
ABIs from the already verified projectM checkout using
`packaging/stage-android-projectm.sh NEW_DIR arm64-x64 PINNED_CHECKOUT --measured-regular`.
Set `ANDROID_HOME`, `FLUTTER_SDK`, `GRADLE_BIN`, `SOURCE_DATE_EPOCH`, `PUB_CACHE`
and `GRADLE_USER_HOME` to the prepared development environment. In an isolated
worktree run `bash packaging/build-android-visual-labs-rehearsal.sh NEW_DIR`.
It checks the pinned renderer receipts, ABI libraries, manifest package,
label, installer capability, notices, ZIP and unsigned status. Its output is
an **unsigned** rehearsal APK only; use an isolated emulator/test key for a
side-by-side runtime check. Do not overwrite an existing signed Labs build or
reuse production signing credentials without authorization. Do not attach a
private key or sign/publish Preview or Play with Labs inputs.

`flutter test test/visual_practice_labs_test.dart test/widget_test.dart`
checks strict local preferences, isolation, symlink refusal, reduced motion,
explicit retention/withdrawal, no-image, localized label, save/reload and
ordinary shell default. This is separate from actual Android install/launch
and physical device performance evidence. Future integrations must keep
the public package entry guard and ordinary release gates intact.

## Versioned physical-device candidate: signing hold

The latest delivered private Labs APK is `0.1.0-labs.9` (5009, package
`org.ocfproject.ocf.labs`, ARM64, SHA-256
`356e08435c8c96a87cd62a7c6bf2e6697a813da7c98a8632d1c712f661310864`).
Its APK v2/v3 signer is the same public certificate as the prior Labs .8 and
public Preview Alpha.283 (`768a3401447d67b780010c0b2cd14b12cd294fd5f4fe9a3c3935b6894672e88c`).
This is **not a distinct dedicated Labs certificate**. A new independent
certificate cannot update that installed Labs package in place. Confirm
scoped historical signer reuse with the owner before any signing. Never sign
or publish Preview, Google Play or any unrelated package as part of this
work. Do not remove or weaken either identity guard.

To produce only an unsigned ARM64 candidate `0.1.0-labs.10` (5010), use the
same build recipe with `--previous-labs VERIFIED_LABS_9_APK`. Its exact base
APK SHA, package, version, historical signer, monotonic new version, unsigned
status, native ABI, notices and installer restriction are checked. No signing
material is read by this recipe. The new version is private to Labs and is
not a Preview release version. The historical .9 is the latest delivered
base; a physical phone's currently installed version is not inferred.

After separately authorized signer use, verify the *separate* signed copy
against both the verified previous APK and original unsigned output using:

```
python3 packaging/check_android_visual_labs_lineage.py \
  --historical VERIFIED_LABS_9_APK --unsigned EXACT_UNSIGNED_CANDIDATE \
  --signed EXACT_SIGNED_COPY
```

This read-only verifier rejects a mismatched certificate, wrong package,
version, ABI, direct installer capability, and any changed ZIP payload member.
Successful signature compatibility is not a physical migration test; actual
upgrade with existing saved data still needs device acceptance. Keep the
previous Labs APK available for recovery planning; Android disallows a normal
version downgrade, so do not promise reinstall rollback without backup.

## Locale admission after the French integration

Do not copy a `github-preview` or `play` locale receipt into Labs. The
current ordinary verifier explicitly rejects `BuildConfig.OCF_PRIVATE_LABS`;
its accepted Android identities and `0.1.0-alpha.*` version patterns are
separate from Labs. The next locale work should start from the exact merged,
reviewed French main and reuse the approved locale *content pins*, not the
ordinary channel receipts.

The admission work is a separate source change:

- Introduce a narrowly named `private-labs` receipt channel in the revised
  `packaging/regular-locale-payload.py`, with exact package ID, a Labs-specific
  `0.1.0-labs.N` / `5000 + N` version rule, and approved full-locale pin set.
  Keep all other channel/version rules byte-for-byte equivalent. Register and
  stage verified assets and native notification copies via the existing
  register/stage helper boundaries, allowing Labs only for its exact package.
- In `android/app/build.gradle.kts` require that channel only for the explicit
  unsigned private-native Labs build with direct installer disabled; reject
  it for Play or Preview. In `AndroidRegularLocaleAdmission.kt`, require the
  actual installed release package, native Labs flag, receipt and source pin,
  expected public signer, and package version. Do not remove the existing
  ordinary private-Labs rejection for ordinary channels or admit a debug or
  test-signed package as production language evidence.
- In `lib/regular_locale_admission.dart`, bind the new channel to precisely
  `org.ocfproject.ocf.labs`, validate its version and the full updated receipt.
  In `main.dart`, resolve the independently verified installed Labs feature
  before locale admission and pass it into the admitted `OcfPreview` shell as
  well as its no-payload fallback; otherwise translated mode would omit the
  visual practice button. Normal unmarked/failing packages stay English-only.
- Rehearse rejection of crossed Labs/Preview/Play receipts, wrong signer,
  missing/corrupt asset, mismatched source/version, direct-installer marker,
  debug and unmarked builds. Run ordinary release gate regressions unchanged.
  Verify actual installed language selector, native notification language,
  guide/cue/session/affirmation assets, and new Visual Practice copy in every
  admitted locale including French; cold restart and English unchanged checks
  remain required. The exact signed Labs candidate must pass these checks
  before claiming multilingual parity. Existing signed private Labs help,
  release notes, and screenshots should accurately reflect the actual feature
  set rather than imply guided visual or localized audio support.

## Control refinement after actual Labs .10 feedback (draft)

The delivered .10 remains unchanged. The next source checkpoint uses a compact
responsive canvas and viewport-independent safe-area Play/Pause/Reset bar with
current stage, motion status and automatic appearance-save feedback; a visible
Save icon and scrollable backup Save control provide manual retry. Automatic
example expands from the heart and keeps the sphere established, turning only
when movement is allowed. Pause freezes current interpolation/rotation, and
backgrounding or system reduced motion holds the current visual. No automatic
withdrawal or forced breathing/timing. Manual steps are explicitly selectable;
withdrawal is always intentional. Appearance snapshots serialize locally, the
latest wins, and the existing v1 preference data remains compatible. The
heart marker is below the shoulder junction and the texture is a soft glow.
This is silent illustrative playback, not the authored guided lesson clock.

## Modular Box and REBAL studies (next draft)

The private Play entry now opens a selector for Energy Ball, Energy
Conversion Box and REBAL circulation. Box and REBAL are low-cost, offline
procedural schematic canvases with accessible text and optional abstract or
no-image representation. Their independent bounded appearance snapshots use
stable `conversion-box-labs` and `rebal-labs` identities and the source
contract from Visual Engine [#7](https://github.com/ocfproject-org/open-consciousness-functions-video/pull/7)
`fe7bc644f4be14191e5dac2cb146719d6cb139d7`. They do not import arbitrary assets,
paths, executable code or external resources. The existing Energy Ball v1
preference file is untouched.

Select Wood/Stone/Metal/Neutral, classic chest/simple box/stone coffer,
texture (smooth, wood grain, stone grain, brushed or matte), and color for
one box. The same selected logical instance is held across user-triggered
open, symbolic placement, secure closure and turn away; reset makes a new
example using the same preferences. No actual concern content is recorded.
The texture and material finish are independently illustrated. REBAL uses a
distinct crown-out, outside-down spiral, feet return and inner-return path,
with purpose-guided suggested white/purple or manual color, direction from
an external front viewpoint, optional extent, static/abstract/no image, and
explicit start/stop. It is not the OCF heart-centered Energy Ball lesson.
Both study controls and save retry remain reachable in a bottom SafeArea
and top save icon; system reduce motion and background lifecycle stop motion.
No narration, medical claim, required color meaning or physical field is
implied. The 12-second REBAL cycle is a symbolic demonstration clock, not
an authored or measured lesson duration. Seven symbolic centers and guided
source/audio admission remain separate subsequent modules.

## Alpha.284 French baseline integration (new draft)

The new integration branch normally merges exact App main
`a0eb0d732fa7e0ae66e9a04dbb2458a790dc70e7` with the reviewed old Labs draft
`d1499e7ec008c517fa0a264c9b232c146080030a`, preserving both histories. It
supersedes the historical .9→.10 recipe only in this new draft; prior signed
.10 and its release evidence remain immutable. The next version is `.11`
(5011), based on delivered signed Labs `.10` SHA
`71cddf67575c13a230b84bdf5206eaa9e6578ceaa8011562e9ee6e3afb5215f9`.

The new `private-labs` receipt channel binds precisely `org.ocfproject.ocf.labs`,
`0.1.0-labs.N` and `5000+N`, using the exact French-merged content pins:
five English and 25 localized Spanish/PT-BR/French files. No ordinary receipt
is reused; no debug, mismatched package, direct installer or mismatched
signer may admit the private marker. The signed historical Labs certificate
is the same verified Preview certificate, but the package/channel/receipt
rules are separate. Prior ordinary channel rules stay unchanged. The startup
shell passes the independently verified native Labs route flag to both the
locale-admitted and English fallback app, so visual features do not disappear
when languages become available. The actual native signer check intentionally
rejects a disposable QA signer; source tests with injected native evidence are
not an installed-package multilingual acceptance claim.

For a versioned **unsigned** `.11` candidate, first stage the verified private
Labs receipt for the exact source SHA using the regular locale producer's new
explicit channel; the output uses exact reviewed content bytes. On a
**disposable source archive**, run the unsigned Labs build recipe with
`--previous-labs VERIFIED_LABS_10_APK --locale-payload EXACT_PRIVATE_LABS_PAYLOAD --source-revision EXACT_SHA`.
It registers the exact pack, stages native notification resources, verifies
built native renderer symbols, compiled resources, receipt, marker and all
pinned payload bytes, and produces only an unsigned ARM64 candidate. For a
future separately approved private signature, the read-only lineage checker
requires `--source-revision` and `--receipt-sha256` in addition to exact previous,
unsigned and signed APK paths. Actual four-language installed acceptance must
then verify every route and locale using the historical signature; a normal
English-only rehearsal remains intentionally unmarked and is not an admitted
regional build. Do not enable or distribute an unverified translation.

High-font limitation from the earlier actual Android experiment remains:
at 200% Android font, 320×640 and real three-button navigation, screenshot and
accessibility bounds showed Play/Reset entirely above the nav bar (bottom
592, screen 640) and the top Save control. The **host emulator process** exited
139, causing ADB transport failure, twice during high-font interaction with
software graphics and once with Vulkan disabled. No Android application
stack/exit-result was captured proving an app crash; no complete 200%-text
animation acceptance was obtained. Widget 200%-text layout and clock controls,
normal actual Android touch and pixel-held pause all passed. Retry on an
independent compatible disposable emulator after official French release QA
releases its emulator lane. Do not claim full device acceptance yet.

The state-hint follow-up corrects an audit finding: first entry and Reset are
**Ready**, not Paused; running expansion/withdrawal show the available Pause
action; a paused transition says Play resumes that specific action. Only an
established sphere offers Keep/Turn/Withdraw, with static-mode guidance when
turning is unavailable. Completed withdrawal says Finished and offers Reset.
The corresponding paused-expansion/paused-withdrawal/resume/reset and 200%
widget bounds are regression-tested; this does not change the unresolved
actual large-font emulator observation.

## Alpha.287 and seven symbolic centers (new independent draft)

This branch normally merges exact released Alpha.287 source
`0ff96ef496d6e9b6b640827aa9dcedfa9066f481` and the historical .11 Labs
source `c69ea0d4d7754c8958eefa644bb310ec8effa94b`. The old branches and
signed packages remain unchanged, as does ordinary Preview/Play/Apple
admission. The read-only inspection of the delivered .11 (5011) APK
confirmed ARM64, the private package/label, the single historical v2/v3
certificate, SHA-256
`65f7b2f1f53dd23fe1b34a14b892cf7bffd879d44554c13f03caa22a8e68c0c3`,
and its separate private locale receipt, source c69ea0d, SHA-256
`1c233a73b1bf24ca075478eec0526fff47c319587850b3211d19eef7a2f294ad`.
It is not evidence that this new source is installed.

The Labs selector adds **Seven chakra centers**, a silent manual symbolic
study. With local storage ready and no active audio or import, the Labs
selector works even when the native audio engine is unavailable. The seven source-bound logical IDs and normalized illustration anchors
(root, sacral, solar plexus, heart, throat, third eye and crown) match Visual
Engine source `f8338c2cd58526c6e999654ee5f667e83ee9eb0d`. They are conceptual references, not anatomical or
measured locations. Choose a single center or all seven in bottom-to-top
order. Previous/Next move explicitly; Start/Pause/Resume hold or run the
current view, and Reset returns to the first center without changing
appearance. There is no inferred duration or automatic progression. Optional
decorative 12-second ±3% size drift is off by default. It never flashes,
responds to audio, imposes breathing timing, or changes the selected object.
System reduced motion and app backgrounding stop movement, and returning to
the foreground does not resume automatically.

Independently choose every center's neutral or optional color, glow and
texture. Illustrated, abstract and text/no-image representations are
available; text names and reference labels remain visible and readable
without animation or color. The exact local appearance snapshots preserve
stable selection identities and are saved on request in a bounded separate
`visual-centers-labs-v1.json` file. No practice phase, personal experience,
recording, custom path, external graphics asset, executable shader or
diagnostic is stored. The app's four existing UI locales are represented.
New visual copy does not imply translated recordings or medically effective
energy. The independent Visual Engine's 3D/nature scenes and guided source
synchronization are not implemented by this schematic module.

### Future unsigned .12 package (5012) — not authorized to sign

Only after the independent release/build lane is free, stage a **new**
renderer from the exact reviewed Labs source rather than reuse the .284
renderer. The new export check rejects stale engines without Quick Play v2,
Timeline playback/export v9, and file normalization. This is an ABI floor,
not proof of runtime playback or a substitute for source-pinned staging.

Use the prepared personal development SDK and the following sequence in the
isolated exact clean Labs clone:

```sh
revision=$(git rev-parse HEAD)
export SOURCE_DATE_EPOCH=$(git show -s --format=%ct "$revision")
# From the exact clean source and known pinned ProjectM checkout:
bash packaging/stage-android-projectm.sh NEW_RENDERER arm64-x64 PINNED_PROJECTM --measured-regular
bash packaging/stage-regular-locale-payload.sh "$revision" private-labs 0.1.0-labs.12 5012 NEW_PRIVATE_PAYLOAD
# Alternatively use regular-locale-payload.py stage with the already
# verified localized data root. Its 5 English/25 localized pins must match.
# Create a new disposable source archive (not an existing checkout):
mkdir NEW_SOURCE_ARCHIVE
git archive "$revision" | tar -xf - -C NEW_SOURCE_ARCHIVE
cd NEW_SOURCE_ARCHIVE
bash packaging/build-android-visual-labs-rehearsal.sh NEW_RENDERER --previous-labs VERIFIED_LABS_11_APK --locale-payload NEW_PRIVATE_PAYLOAD --source-revision "$revision"
```

The renderer, payload, prior APK, and disposable archive arguments must resolve
to absolute, existing, separately verified paths. The script admits only the
verified .11 SHA and private .12 identity, refuses signatures on the output,
verifies the separate receipt and native notifications, and inspects the
actual staged and packaged engine exports. No signing credentials are needed
or accessed by it. Keep the unsigned APK private. Signing, distribution,
device upgrade, full four-language installed admission, real Android
high-font hardware interaction, and playback compatibility against the new
native engine are separate gates; do not infer them from Flutter widget or
raster tests. The ordinary source/locale assets and their release version
history have not been modified by this branch.
