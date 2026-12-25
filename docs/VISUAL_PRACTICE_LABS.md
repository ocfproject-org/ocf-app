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
