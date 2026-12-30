# Held standalone disposable Android TV replay

The exact guided ordinary source d14db337d8c117aa99fe9d03f8dab61387a3a227
retains the prior 1fbb product, regular TV input and fullscreen widgets and
the separate Guided WebView route. Existing native Android hosted proof is a
Pixel phone touchscreen AVD; neither that proof nor mocked widget textures
qualify TV. The existing phone job remains byte-identical. A separate held TV-only
reconnaissance job now selects only a fresh exclusive android-tv marker;
no release gate, existing phone receipt or production behavior changes.
The reviewed plan replay driver remains standalone and unexecuted.

## Next safe run (requires separate parent authorization and TV image capacity)

On a dedicated hosted ephemeral runner, inspect installed SDK manager listing
for a real Android TV x86_64 system image and matching TV hardware profile
(not a phone with directional mode spoofed). Pin the reviewed image version,
license and package identity. Do not use a guessed SDK package. Reuse the exact
non-release synthetic ordinary APK build contract and verify source/archive,
ABI, package ID, synthetic signer and SHA-256; no release key or owner data.
Create fresh offline TV AVD named ocf_tv_disposable_qa, port 5570, on dedicated
ADB server port 5051, with no other devices; ensure boot complete and verify
TV build characteristics and leanback feature. Install only that exact
verified disposable synthetic APK (Android cannot install unsigned APK).
No owner/production device, account, real recordings, microphone or network.
Retain the exact source and QA package provenance independently of this
driver. Native proof of the original TV preset assets requires the existing
authorized exact offline catalog pack; if unavailable, stop rather than
invent or download a substitute. Native preset names must come from its
actual on-screen catalog; synthetic audio only.

Use a bounded reconnaissance pass in that same disposable environment to
record the actual English launch route and exact accessible control labels;
navigate by D-pad only, no tap/coordinates/direct form injection or fallback
to a different screen. Reset synthetic profile and replay the reviewed plan.
The source names include Search presets, Original MilkDrop presets,
Visualizer, Choose a visual preset, Automatic preset rotation, Exit full
screen, Pause visuals, Resume visuals, Hide visualizer controls. Treat these
as source references, not proof of native labels. If the actual hierarchy
does not uniquely expose the target input focus, stop and diagnose its
accessibility contract rather than select an unrelated label. Actual
AccessibilityNodeInfo accessibility focus is separate from input focus;
retain separate authorized runner UiAutomation proof as described by
TV_FOCUS_COMPOSITED_QUALIFICATION.md. No claim of screen-reader parity here.

Create JSON plan with exact `source` (40 hex), `package`, `apk_sha256`
(64 hex installed synthetic base APK), `band_px` (predeclared density and
stroke geometry), and `steps` (max120). Each step has unique `name`, bounded
`keys` (max12 actual D-pad UP/DOWN/LEFT/RIGHT/CENTER, BACK, SEARCH, ENTER,
letter/digit keys, DEL or SPACE), exact `focused` label, nonempty `visible`
and `absent` exact label lists (absent may be empty), and explicit `ime`
boolean. No arbitrary commands. Optional `awake` checks actual WindowManager
hold-screen owner; if unavailable/ambiguous, fail closed. Required named
steps (additional transit steps allowed, use unique names):
- browse-search: focus Search presets without opening IME.
- pass-search: Down to a genuine result or adjacent control without editing.
- select-search: return to search, Center enters real editor/IME; type a
  short prefix from the actual catalog by hardware letters (no injected text).
- back-editor: Back dismisses keyboard, stays on catalog; verify query and
  focus. Re-enter and separately test actual Search-key and Enter transitions
  (search-key-exit, enter-editor-exit); no forced editing while traversing.
- result-focus: Down to actual filtered row; result-select Center, verify
  catalog closes and selected exact preset identity/renderer observation.
- fullscreen-reveal: actual hidden controls revealed by first direction or
  Select, no activation; fullscreen-focus: real control and visible focus;
  fullscreen-select: remote Center selects a distinct actual setting with
  old/new exact state labels. Pair stationary focus on representative
  dark/bright actual surrounding pixels and at a near-edge scrolled control.
- pause / resume: actual selected control and old/new real state, not just
  inferred key response. Seek via focused actual playback-position slider,
  Left/Right and changed clock labels; separate guided audio clock vs visual
  pace where applicable. Do not assert synchronized clocks unless exact
  same duration is selected. screen-awake-active and screen-awake-release:
  guided visible active actual transport holds screen; exit/pause/background
  releases as appropriate. Also capture fullscreen/nonfullscreen and resume
  variants as extra steps. If actual focus/clock/window receipt not exposed,
  remain unqualified.
- For stationary control add `pair`: `case` bright/dark/edge (each once),
  exact `target` same as focused, `direction` and `return_direction`
  explicit D-pad directions. Pause actual animation through existing controls,
  select a still scene/preset by actual observed brightness, not assumed names.
  Two focused and two unfocused compositor frames; fresh exact input-focus
  hierarchy each time, same bounds, restoration asserted. Surrounding mean
  luminance >=.6 bright or <=.2 dark; edge case requires actual observed
  scrolling or safe-edge location in independently reviewed route. Real
  stationary contrast math and crops <=1024x768 retained, no full images
  persisted. Also independently capture representative motion transitions as
  described in existing contrast protocol; stationary subtraction is not
  valid in motion. Confirm actual rendered change and no unrelated
  activation before claiming selection. These manual/independent receipts
  remain required: plan names alone are not evidence for a complete route.

After exact setup and reviewed plan, invoke only in the dedicated hosted lane:
```
# SOURCE = exact held source; RUNNER_TEMP = owned ephemeral runner directory
# ANDROID_HOME = pinned SDK; GITHUB_ACTIONS=true
export ANDROID_ADB_SERVER_PORT=5051 ADB_SERVER_SOCKET=tcp:127.0.0.1:5051
/usr/bin/python3 packaging/tv_disposable_dpad_qa.py \
  "$RUNNER_TEMP/reviewed-tv-plan.json" "$RUNNER_TEMP/tv-disposable-evidence"
```
Driver rejects non-hosted scope, different serial/AVD/boot/image, different
installed APK SHA, unsafe/missing conditions, unknown IME/window receipt,
and focus/contrast failures. It does not start ADB, provision TV, install,
sign or launch: authorized setup must open actual app Home and establish fresh
synthetic state before replay. Every required label and actual input focus
must be freshly observed; no guessed geometry. Full PNGs only in memory;
bounded crop PNGs, XML and hashes/step observations retained in exact evidence
directory. Upload only verified synthetic observations; no APK or key.
Motion selection meaning, accessibility focus, actual physical stereo/remote
and TV compositor/display quality remain independent qualifications. Hosted
TV emulator proof would not certify the owner's physical TV. No actual run,
device access, provisioning, publication or product change in this increment.

## First separate hosted TV reconnaissance (held source only)

The existing Android native proof router now recognizes one exclusive fresh
exact-source android-tv marker in the same Android lane, while the original
android marker selects only its unchanged phone job. The separate
tv-reconnaissance job uses the same pinned exact ordinary synthetic guided
APK source/build version as the phone job and its own disposable TV image,
synthetic key and separately named observation artifact. It uses only the
reviewed Google SDK system-images;android-36;android-tv;x86_64 package,
revision 4, android-sdk-license, verified against actual installed SDK
metadata before AVD creation. Actual tv_1080p AVD configuration is checked;
owned ADB 5051/emulator-5570/ocf_tv_disposable_qa, only one connected owned
guest, boot complete, actual leanback feature/TV build characteristics,
API36 and x64 identity are mandatory. No landscape phone or spoofing.

The first run is reconnaissance only: verify actual synthetic signer,
ordinary non-direct package/version and exact APK SHA, fresh install in
the isolated offline guest, read actual installed APK SHA/version/ABI,
launch the exact app and wait boundedly for actual English Home Visual
practice semantics. Retain actual package-owned visible labels and input
focus nodes/bounds; then send only four bounded D-pad directions
Down/Up/Right/Left, no Center, Back, Search, text, taps, coordinates,
dialog dismissal or assumed control activation. Stop on unexpected Home
loss or absent actual Home, retaining bounded sanitized observations.
The resulting summary explicitly does NOT qualify actual D-pad control
activation, accessibility focus, physical TV, production signer or
publication. No APK/key or raw system logs are uploaded.

Use these actual labels and focus observations to independently review
the full closed replay plan above; that replay is NOT called by this
first route. Exact catalog assets, real selection changes, contrast pairs,
clock/transport, native accessibility focus, physical32/64-bit TV and
stereo outputs remain separate. No current marker edit, emulator build,
device or publication was performed for this source increment.
