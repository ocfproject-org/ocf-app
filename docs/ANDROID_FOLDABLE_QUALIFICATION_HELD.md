# Held Android foldable layout correction and native qualification

Source audit of #591 e8d597ade8bafce579803f755cbd30f184e01cbd (tree
b49db79e0230b975a49809eee15fd47a637665ce). GitHub exact comparison from
1fbb2cb0db48dbdc91c2c3d146ff5545bf2dc3d6 shows no product/lib, Android
manifest, widget-test, public asset or Flutter dependency changes in the
five intervening commits. This source rehearsal uses those identical
app/test blobs; no main/PR edit or release admission.

Before correction the ordinary MaterialApp builder handled only television
presentation. AdaptiveShell uses available constraints for rail/bottom
navigation, but no ancestor removed a separating fold or hinge. Guided
fullscreen stages fill their entire assigned window; their existing
safe/gesture inset logic protects edge controls, not a central occlusion.
A synthetic 880x800 logical display with a 20-pixel central hinge reproduced
the shell and guided fullscreen's extent reaching x=880 rather than
x=430, crossing the actual simulated physical gap. This is a concrete
source/widget problem, not reproduction of the owner's as-yet unspecified
foldable report.

The narrow root correction chooses the largest contiguous usable pane only
when a reported hinge or half-opened fold actually separates the window.
Equal area chooses top/leading. Flat unobstructed displays—including ordinary
cover and fully unfolded phones/tablets—retain full width and existing
responsive navigation. Cutouts alone are not a fold. Scoped MediaQuery size,
insets and remaining feature coordinates match pane, so nested routes,
dialogs and fullscreen controls use actual width/height. A stable parent
tree preserves Navigator, focus, query, playback ownership and route
instances; no new engine, setting, native channel or Activity flag.
This is a conservative single-pane fallback for separating postures, not a
designed dual-pane media experience. The remaining display area uses theme
background; intentional tabletop two-pane layout is a future design task,
not silently claimed here. Platform-view composition and Android WindowManager
actual feature reporting still require native proof.

Existing MainActivity configChanges includes orientation, screenSize,
smallestScreenSize, screenLayout and density, soft input adjusts resize; no
orientation lock or resize restriction added. Genuine recreation upon screen
transition remains independent from Flutter in-place resize and must be
tested; no inference of playback continuity from manifest alone.

## Separate future native qualification (not executed)

Official Android guidance: [Learn about foldables](https://developer.android.com/develop/adaptive-apps/guides/foldables/learn-about-foldables),
[fold-aware apps](https://developer.android.com/develop/adaptive-apps/guides/foldables/make-your-app-fold-aware),
[foldable quality scenarios](https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/experiences/foldables).
Select a genuine supported foldable emulator profile (official CLI profiles
foldable_1_1 and foldable_4_3, availability must be verified on approved runner)
with actual device state/hinge sensor and window feature observation. Do not
substitute arbitrary wm size changes or mocked Flutter MediaQuery for hardware
posture. Require exact installed synthetic ordinary APK source/package/ABI/SHA,
isolated ADB/runner and synthetic fixture per existing native proof rules.
No current migration marker change or user device use; schedule only after
approved native priorities, with no release signer/user data.

Observe actual reported window dimensions, density, orientation and hinge
bounds/state before and after cover→flat→book/half-open tabletop→flat→cover
and portrait/landscape. Use supported emulator posture actions only after
live SDK/profile capabilities verified. Record actual OS window-layout feature
and physical posture, screenshot/hierarchy crop and lifecycle/Activity
identity, not inference from a screen size. If runner cannot expose these,
do not claim foldable qualification. Flat full-screen and hinge separating
cases must be distinguishable; actual dual-screen occluding hinge or approved
physical test separately required if emulator cannot represent it.

Exercise:
* Home and Play/Create/Library/Settings, selected tab, rail vs bottom nav,
  list and scrolling. Cover narrow and unfolded wide, font scaling,
  portrait/landscape. Verify no inaccessible off-pane control or clipping.
* Quick Play and actual Now Playing synthetic audio: change posture while
  playback advances; actual source/position and native PCM/transport continuity,
  pause/resume, seek, volume, Stop and mini-player. No unintended restart,
  duplicate engine, source substitution or saved setting loss. Check app
  recreation/reconnect if system performs it; source widget state alone
  cannot qualify actual native playback continuity.
* From the actual Now Playing button open Guided visualization; verify
  inline/fullscreen, hidden/show controls, renderer bounds and phase/clock
  across fold and rotation, Back and resumed same session. Independent
  wake-state/timeout protocol remains separate; do not infer hardware display
  retention from the mocked Flutter claim. Test native foreground/WebView
  actual compositor, not lightweight stand-in.
* Standalone Visual practice separate timer and optional audio, Energy
  Ball/REBAL/Energy Bar/Paths/conversion-box actual rendering and controls.
  Change posture while playing; verify retained preferences, clock and
  renderer interaction, actual save/reopen. Test fullscreen, keyboard/modal
  interaction and native document picker; no protected recordings or private
  designs.
* Real search/pickers/catalog, query and keyboard, dropdown/menu, dialogs,
  native document choose/cancel. Cover and hinge postures, focus/tab/keyboard
  and touch; no obscured buttons or lost selection. Timeline editor and
  Library source options, save/reopen synthetic content; no unrelated
  navigation, deletion or edit. Observe actual accessibility bounds/actions.

Compare all agreed routes with existing slab phone, tablet, desktop and TV
regressions. The Flutter root uses actual feature geometry rather than
device-name inference; source tests inject synthetic displayFeatures and
verify in-place state only. Device output and physical foldable UX remain
unverified; wait for owner/user's detailed report before claiming its cause
or completeness. No remote/device/build/sign/install/publication in this
increment.
