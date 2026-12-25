# macOS managed audio import acceptance

The scoped managed-import channel uses the App Sandbox's user-selected
read-only access to copy a single WAV, FLAC or MP3. A native `NSOpenPanel`
returns the selected URL; its security scope is held until the Dart managed
operation completes and released on success or error. Cancelling neither
creates a copy nor retains a selection. Quick Play external leases, recording,
file export, visualizers and locale admission are separate product surfaces.

## Source lineage

- [#210](https://github.com/ocfproject-org/ocf-app/pull/210) introduced this
  native picker on an older private Eyes Open stack. Its picker handler is
  byte-identical to the current scoped handler; that stack's visualizer and
  private entitlements are not part of this managed-import scope.
- [#358](https://github.com/ocfproject-org/ocf-app/pull/358) proved standard
  sandboxed Release launch with only outbound HTTPS; the exact client
  entitlement is already on main. Keep its old independent evidence.
- [#421](https://github.com/ocfproject-org/ocf-app/pull/421) forward-ported the
  scoped handler and Dart lifecycle test while preserving outbound HTTPS, the
  current locale channel and standard Release identity. The exact source
  `1a9416e6b900e59b96993c759dfd2b40c99b083a` passed standard signed ad hoc
  bundle inspection/launch and all its source CI. The current-main refresh
  `69952aff589d2426045e2248f66e3354039a0f5f` carries its seven product/test
  paths exactly; current frozen French source did not change these paths.
- [#423](https://github.com/ocfproject-org/ocf-app/pull/423) adds a native AX
  acceptance test for the real role prompt and Open panel. Its
  [failing job](https://github.com/ocfproject-org/ocf-app/actions/runs/51694604728/job/159801091858)
  reached a real native app window but did not expose the Flutter Listen
  heading. A [stock Flutter control](https://github.com/ocfproject-org/ocf-app/actions/runs/51711781211)
  also rendered its expected first frame but exposed no Flutter AX controls
  with VoiceOver unavailable. Therefore the existing gate is still open;
  do not claim that the application actually failed to render or that native
  import itself failed from these logs, or lower that AX gate.

## Independent keyboard and rendered-state witness

The no-publishing branch workflow `macos-managed-picker-keyboard-acceptance.yml`
uses the same standard Release build and XCTest test-bundle substitution
method as #423. The application binary, Info.plist, signing identity and exact
three entitlements are verified; the ordinary signed app is copied unchanged
into the test target's application path, compared before/after, and never
re-signed. The app bundle's ordinary Flutter semantics and OS accessibility
policy are not modified. Only the synthetic hosted runner is used.

When ordinary Flutter AX is absent, the test never clicks predicted positions:
normal Tab/Return must produce a stable rendered keyboard-focus witness on a
unique OCR-identified actual control, with the expected actual destination
rendered afterwards. Native sheet Cancel/Open and Go to Folder still require
real OS controls. The external fixture is a fixed 24-second repetition of the
repository's short nonmusical stereo-check asset; the app starts with empty
managed storage. Verify Cancel has no imported row; select the fixture through
the real native panel; move that exact source away; terminate and relaunch;
verify the retained row opens local playback and its native-backed displayed
clock advances. The hosted runner separately verifies the exact SHA-256 and
sidecar inside the real sandbox container, without inspecting unrelated data.

The first exact keyboard run [51851251905](https://github.com/ocfproject-org/ocf-app/actions/runs/51851251905/job/160304384084)
compiled both standard Release and XCTest, verified the ad hoc entitlement
dictionary, and opened a foreground window, but the rendered Listen/Browse
OCR gate timed out before any key action. The [second exact attempt](https://github.com/ocfproject-org/ocf-app/actions/runs/51852300261/job/160307761144)
calibrated the public CPU Vision route on native 24/14-point text, verified
103 unchanged signed bundle entries, used the actual keyboard to reach the
Library and Signal bed role, and passed native Open sheet cancellation and
selection with the imported row visible and exact original bytes unchanged.
It then failed at the XCTest runner's own attempted external rename with
`NSCocoaErrorDomain 513` / POSIX `EPERM`. The app's import had already passed;
this was a test-runner operation, not a failure of the picker. The next
attempt uses the ordinary CI shell that created the synthetic source to
move only that source between separately completed XCTest invocations.
It verifies managed bytes/metadata before and after the move and retains
the cold-launch/playback clock gate. Neither app nor XCTest sandbox/trust
settings change. The [third exact attempt](https://github.com/ocfproject-org/ocf-app/actions/runs/51853690834/job/160312210620)
passed the first real Cancel/Open import test, verified the actual managed bytes
and SHA/format, moved the source through the shell, and passed cold Library
retention in a separate fresh app. The combined title/role sidecar assertion
then required diagnosis; a static wait for the retained filename after
entering the real Local playback setup also hit the compact window's fold.
The next test independently prints only synthetic title-match and allowlisted
role metadata, requires the Signal bed badge, discriminates the focus change
from all other neighboring role choices before Return, and uses normal
keyboard traversal to bring the selected source into view before Play.
The [fourth exact attempt](https://github.com/ocfproject-org/ocf-app/actions/runs/51856071030/job/160319895947)
passed the actual native role selection (target focus change 0.9653, all rivals
zero), Cancel/Open import, both exact managed SHA/title/Signal bed role/24-second
duration checks, shell source move, and separate cold Library retention.
Playback navigation still hit a neighboring Add Audio action rather than the
cold retained row, so the next attempt requires the same competing-control
focus witness across the visible Library action buttons before activating the
retained row. Physical playback/AX and a progressing playback clock are still
separate until they pass.
OCR failure diagnostics retain only known-label booleans, coarse color bins
and line counts. The native AX gate remains independent. The narrow content focus
crop is independently verified by the actual Dart keyboard route regression:
prior contiguous role rows must not trigger its focus threshold, and Return
must reach the intended Signal bed choice.

OCR screenshots are processed only on the disposable runner and are not
saved, printed or uploaded. If a unique control or stable focus witness is
missing, the test fails, not blindly clicks. This is a separate keyboard and
rendered-state test, **not** proof that Flutter's native AX tree is available,
physical audio routing, personal signing or a notarized distribution. Retain
both the original native AX acceptance and separate hosted/physical checks.
