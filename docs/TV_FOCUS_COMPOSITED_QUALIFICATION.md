# Held TV composited focus contrast witness (not device proof)

Michael's physical TV report concerns the regular fullscreen Visualizer: rendered
imagery was visible but focused controls were not discernible/selectable. The
regular #588 Flutter regression checks the actual focused widget, accessible
tooltip, selection and renderer state, not composited device pixels.
The separate guided detailed WebView adapter has a single yellow active outline;
its CSS contrast against a hypothetical white background is about 1.32:1, not
evidence that any actual renderer control has that background. Do not alter
either design based on these synthetic fixtures.

The existing hosted Android guided runtime workflow uses a Pixel phone system
image and taps; it cannot produce an Android TV qualification. The existing
offline DOM fixture and Flutter widget tests also cannot attest real
composited device focus. Do not run a second phone proof or spoof TV mode.
This test-only reader can analyze future actual screenshot artifacts without
ADB. No capture wiring, emulator job, native runtime change or release admission
is included in this increment.

## Disposable capture protocol (future separately approved TV lane)

Use an actual TV system image, native TV detection, exact package/ABI/source,
synthetic clean profile, and exclusively owned serial/signer. Record the exact
display resolution, density, safe area and screenshot coordinates, package,
source hash and device type; retain original PNGs and timestamped fresh
accessibility hierarchy for every frame, key event, and state transition.
No pointer injection, developer repositioning, external renderer changes,
account, personal recordings/design or screenshot of an owner device.

For each eligible control, reach it only by D-pad. Use actual supported
pause/still controls and existing scene/preset/appearance choices to obtain
representative naturally bright and dark stationary frames. Do not assume an
available preset is bright/dark; inspect measured crop and retain it. If no
such existing scene/state is reachable, that required case remains blocked.
Keep controls and scene fixed. Move focus to a neighboring actual control,
capture two unfocused target frames with fresh XML; return focus with D-pad
and capture two focused target frames with fresh XML. Bounds, viewport,
control state and surrounding still pixels must match except the focus
indicators. Capture at least one edge/scrolled control after remote scrolling
settles, and repeat at actual TV overscan/large-text layout. If the target
moves, disappears, is obscured, or XML has ambiguous/missing focus, fail
rather than select by pixel guess. Preserve raw artifacts (not cropped only).

Run offline with distribution Python/Pillow, for each target:
```
python3 packaging/tv_focus_contrast_witness.py --surface regular \
  --package <exact-package> --label <exact-accessible-label> --band-px <calibrated> \
  --unfocused before1.png before2.png --unfocused-xml before1.xml before2.xml \
  --focused after1.png after2.png --focused-xml after1.xml after2.xml
```
Use --surface guided-webview for the detailed renderer; requires native
WebView ancestry, versus no WebView ancestor for regular Flutter controls.
Predeclare physical pixel band from density and existing stroke/offset geometry
(2–32 px, never tune per screenshot to achieve a pass). Small controls outside
geometry constraints are not passed; require a separately reviewed measurement
method. The scorer checks 3:1 actual luminance contrast change at two neighboring
pixels and local adjacent contrast within the band, at least 70% coverage
and 50% continuous length on at least three sides, and <=1% same-state
instability within measured region. A clipped edge may leave three discernible
sides, but other clipping/occlusion must be reviewed against the raw image.
These are conservative screening thresholds, not a claim of WCAG
certification or human recognition. Rounded/nonrectangular nodes or mismatch
between accessibility and painted geometry may need a reviewed separate
measurement; never widen the band until unrelated pixels pass. In particular a
bright equal-luminance hue change fails this contrast check even if perceptible
to some users.

XML `focused` is Android input focus, **not** the distinct accessibility
focus property. A successful gate must also capture the actual
AccessibilityNodeInfo identity (class, label/resource ID, window, bounds,
isFocused, isAccessibilityFocused, available click/selection actions) using
the disposable test runner's existing authorized UiAutomation accessibility
connection if available. Resolve target uniquely and retain fresh state before
and after each key. Never request accessibility focus merely to fabricate a
pass. If Android exposes D-pad input focus but no accessibility focus without
a screen reader, record that distinction and run a separate accessibility
navigation case with the actual enabled service. Missing accessibility witness
is unqualified, not a substitute with a Flutter debug label or DOM attribute.

## Separate actual paths and motion cases

* Regular: open full Visualizer, wait for controls to hide, first D-pad reveal
  must not activate anything; actual focus on exit/pause and visible ring.
  Pair a stationary bright/dark representative control; repeat on near-edge
  scrolled controls including Hide. While normal motion is running, capture
  timestamped successive frames and fresh focus identities after D-pad
  directions without activation; do not apply stationary subtraction to
  moving backgrounds. Inspect actual overlay visibility in multiple frames
  and retain representative key transitions. Select Pause/Resume and confirm
  actual transport/renderer state and label change; enter actual preset menu,
  select a distinct existing preset, confirm visible selected value and
  scene/state change; verify focus restoration, Hide/reveal and Back. No
  claim from mocked texture or semantic label alone.
* Guided WebView: existing qualification matrix in
  GUIDED_ANDROID_TV_REMOTE_QUALIFICATION.md remains binding. Enter Viewer controls
  by Center and check exact native WebView control identity, stationary bright
  and dark actual cases, and a lower scrollable panel control. Confirm D-pad
  motion navigation while scene animation runs, actual selection/appearance
  (e.g. posture or field) changes in renderer, not just host toolbar label;
  use Back and verify original Flutter entry receives focus. Compare native
  element label and clickability, selected/checked property or observable
  result as relevant; synthetic DOM receipt is not enough.

For each motion and selection event preserve before/after screenshots, fresh
hierarchies, exact input sequence/timing and observable actual result. Require
representative repeated focus transitions without lost focus, unrelated
activation, hidden controls or premature route exit. A motion screenshot pair
cannot establish stationary contrast; retain both kinds independently.
An offline scorer pass is necessary screening for eligible stationary cases,
never a sufficient end-to-end result. Actual physical TV retest and native
regular/guided compositor receipts remain outstanding.
