# Detailed Guided Visual Meditation: Windows and Linux held host proof

**Status: source qualification only.** Parent guided migration source
20f97a09b816f167647a574cba9b3d7e72f18d5f (#589). This is not an enabled desktop
feature, release, native compile, installed runtime, or performance claim. No
user settings, audio files, signing material, raw source kit or previews are
included. The ordinary lightweight route remains independently available; it is
not an equivalent substitute for Detailed 3D.

## Why external textures

Pinned Flutter's Windows/Linux runner APIs provide external textures, not the
Android native platform-view compositor. A windowed child WebView overlay would
obscure the foreground, top/bottom Flutter chrome, dialogs and accessibility
controls when the detailed background fills the stage. This candidate uses the
**same actual immutable, full WebGL HTML** (including the three authored pose
meshes, energy/bar/body/box/flight effects and Paths scenery) from the admitted
Android assets instead. WebKitGTK and WebView2 render the actual local page into
an offscreen native view; bounded asynchronous snapshots enter Flutter's pixel
texture interface. Flutter composes the result behind foreground and chrome.
No renderer is synthesized from a smaller visual demo.

- Linux: GTK3 offscreen window, WebKitGTK 4.1 (>=2.40) ephemeral context, custom
  secure local URI, per-view GDK input, Cairo snapshot to RGBA texture. Existing
  Flutter renderer and audio are not changed. The target dependency is distro
  WebKitGTK; no package download or system installation by the source/build
  helper.
- Windows: WebView2 Win32, ephemeral per-view profile (InPrivate), fixed synthetic
  HTTPS response, hidden off-desktop no-activate window and CapturePreview into
  WIC RGBA texture. The native input route exposes only two fixed WebView2
  DevTools input methods with bounded validated pointer/key data in the owned
  immutable page, not a caller-selectable browser, debug command, or script.
  Escape returns input to Flutter. The SDK archive is explicitly staged, not
  downloaded during a build; existing Evergreen Runtime must be installed.
- Both use distinct per-view channels with the existing Stillwater,
  LightBox/Energy Conversion Box and Paths command names. The input/command
  language is closed and JSON bytes are encoded as hex before passing a fixed
  script. All scene bounds are validated by the app-owned bridge; no arbitrary
  JavaScript method, URL, path, or external resource admission.
- The renderer never reads the player/mixer, controls the audio engine, opens
  network content or creates a second audio clock. Both native browsers are
  muted. Only the existing guided scene sends an absolute visual position;
  pause, suspend, resume and transport are independent of app audio.
- Existing Flutter file selector handles explicit document picks. Paths maps and
  LightBox designs use bounded exact schemas; images are decoded/re-encoded as
  bounded PNG and only data URL bytes/chunks cross the WebView boundary. Private
  design writes use the existing managed local root/portable store and atomic
  stage, and exported documents use the user-selected path and same-volume
  atomic replacement. Native hosts forward only closed design operations to
  the Dart service. No file chooser, browser persistence or remote URL is
  exposed to the embedded page.

## Local proof markers and dependency provenance

Both `OCF_MAIN_GUIDED_VISUALS=true` and `OCF_DESKTOP_GUIDED_HOST_PROOF=true`
Dart defines plus the separate native environment marker
`OCF_DESKTOP_GUIDED_HOST_PROOF=1` are required for this candidate. A one-sided
marker fails CMake configuration. Normal builds omit the native renderer and
assets, and retain neither an accidental stale proof folder nor an updater
change. This source adds **no** publication automation.

Runtime SHA256 pins are checked by CMake against the existing audited receipts,
and the native file reader independently hashes exact installed asset bytes.
Only the three runtime HTML and the app-authored bridge are copied, along with
the existing attribution and OFL notices. Any intentional change to a runtime
requires a separately reviewed receipt/pin update. WebGL documents are served
from one exact origin/path with restrictive CSP; native navigation, resource
routing, permission, popup, download and file-selection controls reject
unapproved content. A missing asset/dependency or unavailable WebGL is reported,
not represented by a ready texture.

Windows proof uses official Microsoft.Web.WebView2 SDK **1.0.2903.40**, x64
only in the current Windows product lane. For a later controlled native proof,
provide a local official `.nupkg` and independently recorded artifact SHA256
through `OCF_GUIDED_WEBVIEW2_NUPKG` and
`OCF_GUIDED_WEBVIEW2_NUPKG_SHA256`. Independently verify the official NuGet
signature (including trust/revocation as applicable) before supplying the
digest; the local staging helper verifies the exact archive hash, package
identity/version, regular unique member boundaries and staged header/static
loader/license bytes. Its receipt expressly records that it did **not**
authenticate the signature, approve redistribution or install a runtime.
Do not set these flags with an arbitrary unpacked SDK or package.

The native Windows runtime discovery checks Microsoft's documented Evergreen
registry identity and SDK version query; runtime absence or injected WebView2
environment overrides fail closed. No browser download, bootstrapper, runtime
installation, or system settings mutation occurs. Actual signed redistribution
rights, static loader package provenance, security/update/support policy and an
offline installer dependency for systems lacking the Evergreen Runtime are
separate admission tasks. Validate the WebView2 profile's lifecycle/cleanup
after normal exit, process loss, error, and restart; InPrivate mode is not proof
of zero residual profile data. Native browser service telemetry and external
network behavior must be checked on an isolated native runtime, not inferred
from Web page CSP.

Linux production install would require the reviewed distro runtime dependency
(`libwebkit2gtk-4.1-0` on supported Ubuntu/Pop versions), ABI and package
availability plus source/licenses/notices and offline installation guidance.
The development requirement is WebKitGTK 4.1 headers (>=2.40), GTK3 headers,
and normal Flutter Linux dependencies. Do not silently pull or ship a different
browser runtime. No dependence on the work GPUs or cloud backend.

Primary technical references (source architecture, not a runtime result):

- Flutter platform-view/texture architecture:
  https://docs.flutter.dev/resources/architectural-overview
- WebKitGTK 4.1 asynchronous snapshot:
  https://webkitgtk.org/reference/webkit2gtk/2.40.5/method.WebView.get_snapshot.html
- WebKitGTK context/ephemeral origin:
  https://webkitgtk.org/reference/webkit2gtk/2.36.8/WebKitWebContext.html
- Microsoft WebView2 Win32 CapturePreview and resource response API:
  https://learn.microsoft.com/en-us/microsoft-edge/webview2/reference/win32/icorewebview2
- WebView2 Runtime / offline distribution:
  https://learn.microsoft.com/en-us/microsoft-edge/webview2/concepts/distribution
- Official SDK package:
  https://www.nuget.org/packages/Microsoft.Web.WebView2/1.0.2903.40

## Verified source proof and explicit holds

The portable C++ protocol test, JavaScript closed-schema/command and exact
asset receipt tests, CMake matching-marker/exact asset and unmarked stale-asset
test, synthetic staged-SDK wrong-hash/identity/membership/retention tests,
pinned Dart analyzer and focused Flutter design/texture-channel widget tests
are locally runnable. They do not load either native browser.

Native detailed parity remains **held**. Before integrating the shared scene
entrypoints, wire `DesktopGuidedViewport` and `desktopGuidedHostAvailable()`
through the existing shared native viewport capability (including
`onUnavailable`, selected Paths document picker and proof build flags); do not
replace the Android or Apple implementations. Before enabling the ordinary
desktop build, require actual per-platform compiler/link/package validation
with the reviewed dependencies and all existing app gates. On actual installed
candidates prove:

1. WebGL1 and WebGL2 real changing native pixels for all three exact assets;
   distinguish actual texture frames from cold/blank/black/fallback states.
2. Seated, standing, lying poses, all seven symbolic centers, REBAL/ball,
   living-body layers, Energy Bar hand/lesson controls, conversion box and
   editable objects, flight colors, every Paths landscape, foreground/background,
   actual spoken/timeline cue synchronization, independent audio gain/control.
3. Fullscreen chrome and composition, pointer orbit/zoom, hover/buttons/text,
   tab and Escape, scrolling, saved preferences, private design & Paths
   migration and rollback; explicit cancel/success for texture/photo/file
   operations, no unexpected writes or provider requests. Test multi-language
   keyboard text and real IME composition, file dialog lifecycle and accessible
   HTML interaction; texture composition currently lacks a proven accessibility
   tree/IME bridge. Maintain five-language actual renderer controls; existing
   Stillwater detailed locale fallback must not be advertised as native parity.
4. Measured frame rate and latency on ordinary hardware, two simultaneous
   surfaces, low resources, reduced-motion mode, minimize/background/route
   transitions, WebGL process loss and controlled failure; audio clock remains
   continuous. Snapshot copies are intentionally bounded to at most one
   pending capture per view, two active views and 1920×1080 pixels per texture,
   but this is **not** a performance guarantee. If actual capture throughput
   misses the product requirements, implement a validated GPU texture path
   rather than reducing the content or calling a still frame equivalent.
5. Offline network isolation and negative resource/navigation/permission tests,
   ephemeral-profile cleanup, complete compiled UI, no hidden dependency fetch,
   retained settings/session data, signed installer upgrade/rollback, package
   notices/history, tested feature parity for each individually admitted ABI.

The available Pop!_OS host has the WebKitGTK runtime but not the GTK/WebKitGTK
development headers. No Windows SDK is present locally. No new dependency
downloads, runtime installation, native desktop compile/pixel or physical
acceptance claim is part of this source-only candidate; those are real gates
for follow-through once native resources and provenance are verified.

### Held native qualification workflow (not queued)

`.github/workflows/guided-desktop-native-proof.yml` is entered only by a
new exact body marker on existing same-repository draft #591 on
`supervisor/guided-visual-main-sanitized`, one platform per edit, for example
`<!-- ocf-guided-native-proof: linux:FULL_40_CHARACTER_PR_HEAD -->`.
The separate diagnostic `<!-- ocf-guided-native-proof: windows-sdk:FULL_40_CHARACTER_PR_HEAD -->`
runs only signature verification on an isolated hosted Windows runner. It
redownloads the fixed official 1.0.2903.40 archive, checks the independently
reviewed catalog SHA-512, exact SHA-256 and size, requires an existing
Microsoft-Authenticode-verified NuGet CLI, validates both author and repository
signatures and timestamps with online revocation, and retains only a bounded
public-safe signature receipt. It does not extract the archive, install
anything, build or run the product, or activate the Windows source pin. Any
error, warning, unsupported tool or missing chain/timestamp evidence holds.
The Windows form uses `windows` with the separate source-reviewed **held
native qualification only** official Microsoft.Web.WebView2 1.0.2903.40
archive SHA-256 in `WINDOWS_WEBVIEW2_SHA256` in the marker router. The
signature-only success and independent review are recorded below. The marker
never accepts a caller-supplied SDK digest, and protected production admission
remains unset. Stale/multiple/legacy or retained markers, other
PRs/forks, normal synchronizes and reruns cannot authorize a native job.
Credential-free live public PR metadata is verified before routing and again
before native prerequisite installation/build; unavailable metadata fails
closed. Root queues and clears one target at a time; native jobs share serial
concurrency with Apple. There is no separate direct dispatch route.
Checkout credentials are
not persisted; permissions are read-only, no signing/store secret or publishing
step; only bounded synthetic proof observations are retained. Linux runs on ephemeral Ubuntu 24.04 with official
GTK/WebKitGTK development packages, Mesa software rendering and Xvfb, then
launches the native app in a separate network namespace. Windows 2022 downloads
the exact pinned official SDK, verifies independent digest and NuGet signature,
and relies on an installed supported Evergreen WebView2 runtime. Missing
runtime, native build, WebGL, or texture proof is a failure, not a reason to
silently omit the detailed view. Runtime versions and receipt are synthetic.

The held proof-only executable runs the actual Flutter viewport and native
adapter over the three exact approved renderer HTMLs, including ordinary
Stillwater, Energy Bar, Light trip, Conversion Box and Paths modes. It waits
for native pixel evidence and JS readiness, applies typed visual settings/cue
commands with native renderer mode/state readback, dispatches pointer events to the native host, verifies a changing
nonblank RGBA capture and stops/restarts capture across visibility, exercises
physical texture resize and disposal, and reports only counters (no pixel
bytes or private source data). An immutable reserved invalid synthetic fetch
must be rejected by the renderer; Linux has OS-level network isolation as
well. Windows application-level denial is not independent packet capture.

This is not a successful hosted result yet. The source and portable counter
test have been checked; neither platform native compile/runtime has run here.
Even a passing native-host harness would not qualify ordinary application
navigation, independently verify actual on-screen Flutter compositor pixels,
prove pointer-caused DOM state changes beyond the explicit Paths camera readback, full
keyboard/IME, accessibility, saved native documents or settings, private
profile cleanup, physical GPU and device variants, multi-hour playback, or
packaging/install/update/uninstall behavior. Full real app route and
device/package validation remains mandatory, and ordinary builds remain gated.

### Shared viewport integration hold

The separately held union with Apple uses the same GuidedNativeViewport for
all existing scenes. The desktop capability is cached at existing startup
only after both Dart marks and native handshake, with a bounded timeout.
Desktop Paths files use the existing closed map validation and native picker
only for that admitted desktop host. The proof-only executable traverses
this shared viewport seam; ordinary route and native device checks remain
required. Unmarked Android/Apple behavior and original scene contracts are
unchanged.


### Held WebView2 trusted verifier preflight

Signature-only run 52466427952 / job 162307498539 on exact held a2c79092
stopped at trusted-preinstalled-verifier before archive download or signature
verification. Artifact 18122565091 is a bounded failure receipt, not a
vendor signature failure. The reported step elapsed 30.046 seconds, matching
the original 30-second aggregate trust probe. Timeout is an inference; the
old receipt did not identify the provider failure.

The actual runner image [win22/20261213.394 included software](https://github.com/actions/runner-images/blob/win22/20261213.394/images/windows/Windows2022-Readme.md)
lists NuGet 8.0.1.101; its [exact toolset](https://github.com/actions/runner-images/blob/win22/20261213.394/images/windows/toolsets/toolset-2022.json)
installs NuGet.CommandLine via Chocolatey. The held follow-up preflight
prefers its fixed preinstalled real package payload instead of the PATH
shim. It never executes a shim, downloads a verifier or installs/upgrades
tools. Separate bounded file metadata and Windows Authenticode trust probes
report only safe reason codes, candidate hash/version and verified signer
fingerprint. The longer 120-second Authenticode bound retains full Windows
trust policy; a timeout, unsigned/untrusted executable, mismatched Microsoft
NuGet metadata or unexpected output still fails before the SDK archive is
fetched. Actual SDK archive signature validation, online revocation, author
and repository timestamp/chain checks, source pin and native product
admission remain unchanged and held until a separately reviewed success.

Signature-only run 52478552497 / job 162347232656 at exact 7207e8e1 now
identified the failure as `metadata-probe-timeout`, not Authenticode: its
candidate SHA256 was 9d5477e6945035f9200391f20e42446590f8eab173a0fef5dd34c00e6f2e67b7,
location `runner-chocolatey-package-payload`, artifact 18127740009.
It stopped before any SDK fetch and before the actual Windows trust call.
The earlier 30-second timeout may have been the same legacy subprocess
startup problem; that is inference, not a verified cause or signer rejection.
The unchanged diagnostic job specifies windows-2022 and its own working
`shell: pwsh` PowerShell 7 host, but Python previously spawned Windows
PowerShell 5.1 instead (even for local version metadata).

The next held diagnostic selects the fixed preinstalled PowerShell 7 MSI
path, excludes PATH alternatives, disables profiles and explicitly closes
stdin. Microsoft's [installation documentation](https://learn.microsoft.com/en-us/powershell/scripting/install/installing-powershell-on-windows)
identifies this path; its [compatibility documentation](https://learn.microsoft.com/en-us/powershell/scripting/whats-new/migrating-from-windows-powershell-51-to-powershell-7)
explains the separate engines. A ten-second bounded startup marker checks
PowerShell Core major version 7 without candidate access or trust work; the
existing 20-second metadata deadline then uses .NET FileVersionInfo directly,
instead of Get-Item. The same strict Windows-only
[Get-AuthenticodeSignature](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.security/get-authenticodesignature)
cmdlet, explicitly qualified to the built-in module, retains its separate
120-second bound and requires Status=Valid, Microsoft Corporation signer and
valid SHA256 certificate fingerprint. No alternate trust provider or raised
metadata/trust timeout, no change to the exact archive SHA256/SHA512,
NuGet signer/timestamp/online revocation checks, route or held source pin.
Startup, metadata or trust uncertainty still stops before the package fetch.
Only a new independently reviewed actual hosted signature receipt can resolve
this diagnostic; portable synthetic tests do not establish native trust.

### Linux native runtime held failure observation

Run 52478809713 / job 162348061982 at exact 7207e8e1 built the native
runner with installed WebKitGTK 4.1 (2.52.6) and pinned Flutter. It launched
under the isolated Xvfb network namespace at 08:10:18 UTC, reported
AT-SPI/Atk warnings and six "No guided frame" texture warnings
08:11:09--08:11:24, then exited 1 at 08:11:54. No failure artifact
was retained. **The warnings alone are not a WebGL initialization result.**
In this exact host the message is emitted by the Flutter pixel texture
copy callback if there is not yet any pending or presented frame. It cannot
distinguish a custom URI load/init failure, suppressed visibility,
unreturned or errored WebKit snapshot, unallocated GTK surface, or the
first-frame gap of a subsequent scene. The Dart proof discarded all
exception stage information, and shell failure prevented reading the
checkpoint. No conclusion about a specific failed scene can be made.

The next held proof retains a bounded synthetic checkpoint at each
fixed phase, last numeric native evidence during actual pixel polling,
completed scenes and closed failure class. No raw exception, stack,
filesystem path, page content, cue text, screenshot or RGBA bytes leave
the runner. Linux proof now independently verifies source, process exit,
terminal success, exact five scene/mode sequence and existing pixel/input/
cue/offline/disposal evidence; only a validated bounded observation is
retained even when the native process fails or leaves a partial
checkpoint. Nonzero/missing exit, incomplete/invalid checkpoint or
failed assertion still fail CI. The Xvfb/unshare network namespace,
WebKit security policy, exact assets, snapshot producer and all real
five-scene assertions remain unchanged.

New numeric native observations distinguish custom origin served,
last WebKit load event, initialization attempt/result, mapped/realized
GTK allocation, visibility, requested/returned/pending/failed snapshots,
last Cairo surface status, consecutive capture errors, zero allocation,
and actual Flutter texture copy attempts/missing/presented. Failure code
0 means no recorded host failure, 1 load failure, 2 terminated web process,
3 rejected/failed bridge initialization, 4 consecutive snapshot error
threshold, 5 Cairo output allocation failure. These are diagnostic
observations, not proof of physical pixels or GPU parity. The proof's
existing pixel thresholds cannot be waived. Because WebKitGTK
[uses accelerated compositing for actual WebGL](https://www.webkitgtk.org/)
and upstream has [documented problems with WebGL under disabled compositing](https://bugs.webkit.org/show_bug.cgi?id=307149),
there is no justified blanket acceleration-disable or fake frame fallback.
Do not change host rendering until exact stage/evidence supports a
specific corrective change; the Linux product route remains held.

Signature-only run 52484083394 / job 162365698987 at exact 017cbeb6
(artifact 18128916504) confirms the prior PowerShell 7 correction advanced
through startup, actual NuGet 8.0.1.101 preinstalled executable identity
and Microsoft-valid Authenticode. The official package was downloaded
without extraction and its independently reviewed 8,769,233-byte SHA256
and catalog SHA512 matched. The actual NuGet command then exited 1 at
signature validation with the bounded diagnostic NU3034. No actual
package verification success, source-pin admission or product proof.

Microsoft's [NU3034 diagnosis](https://learn.microsoft.com/en-us/nuget/reference/errors-and-warnings/nu3034)
identifies a missing or mismatched trusted signer list. The exact prior
temporary configuration set require mode but provided no trustedSigners.
The official [NuGet configuration reference](https://learn.microsoft.com/en-us/nuget/reference/nuget-config-file#trustedsigners-section)
requires an explicit nonempty list in require mode and documents these
same exact already reviewed Microsoft author and nuget.org repository
SHA256 certificate fingerprints. The narrow successor keeps require
mode and clears package sources and trusted signers, supplies only these
two exact pins, official HTTPS service index and allowUntrustedRoot=false
for both. It exclusively creates and independently rechecks the fixed
temporary config bytes and records the config SHA256 in the bounded
receipt. The documented [NuGet verify command](https://learn.microsoft.com/en-us/nuget/reference/cli-reference/cli-ref-verify)
still uses that explicit ConfigFile, exact author fingerprint argument,
forced English output and noninteractive detailed verification. Online
revocation, all warning rejection, exact author/repository signer and
timestamp chains, and both official package digests remain mandatory.
No config synchronization, user/global config or OS trust store edits,
package install, source pin or native product activation. NU3034 alone
is not a vendor-signature verdict; only the actual next independently
reviewed hosted signature receipt can establish package trust.

Run 52484305619 / job 162366431555 at exact 017cbeb6 produced the first
bounded Linux observation artifact 18130025879. Actual Stillwater, Energy
Bar, Light trip and Conversion Box completed the native proof (real
pixels, cue, input, resize, dispose, synthetic offline rejection).
Fifth Paths failed in initial-pixels: the custom URI was served once,
loadEvent=3, initAttempts=1, initResult=0, failedCode=3, actual GTK
allocation 640x360 and realized=1, no snapshot attempted/returned/errored,
no frames. It was not a demonstrated generic GL or snapshot failure.

Exact source reveals a deterministic **proof payload** mismatch. The
ordinary PathsSurface already supplies a serialized kit JSON string for
creationParams.map; Paths bridge pathMap validates a bounded string and
rejects all objects. The previous proof supplied PathsMap().kitJson()
as a nested object. It is rejected before OCFPathsHost.init, consistent
with the actual observation. The corrected proof sends
jsonEncode(PathsMap().kitJson()), matching the ordinary product contract.
It shares the exact creation scene list with a pure-Dart portable test
that checks all five original scene/mode entries, exact default kit JSON
string, its bound and the same free-slot initial clock. The unchanged
real JS bridge is exercised with that emitted proof payload; the old
nested-object form is explicitly rejected before renderer init, the
string form invokes init with the exact validated map. The existing
three actual HTML SHA256 receipts are also checked. No product scene
source, native renderer, bridge, document asset, pixel or camera
assertion, cue, pointer, or offline gate changed. The next actual held
Linux run must still prove fifth-scene native pixels, camera response
and all original gates; a portable protocol fixture is not that proof.


### Independently reviewed held Windows native SDK input (not production)

Actual signature-only run 52486333349 / job 162373248038 on exact source
eb63bf1f088b0f378af5ce1a58dc50a61e094bcb, artifact 18130376575 (ZIP SHA256
a14f196ab6adda870aa178288252037229d727fda1a2591a8935f1f7570052a2,
raw receipt SHA256 5be940acfa7b7ce1d299fc453ce754a0897a365ae3840a35f5b4de6358b5fed5)
passed actual trusted preinstalled Microsoft Authenticode NuGet 8.0.1.101,
exact official 8,769,233-byte archive SHA256
ef128016dd1e51c59178c827ed5b8aa3322c57afa8675d930f8109505542ad74
and independent catalog SHA512. Required signer config SHA256
37dc13a58960ce2739ba7a4fd8eea91a301e3f2c078827c9f608bfa0020e4b41,
NuGet exit 0 and no diagnostic codes. Actual author and repository signer
pins match the reviewed Microsoft and official nuget.org certificates;
both actual chain and historical timestamp-chain fingerprints were
reported (author 11/10/2024 09:00:33, repository 11/18/2024 06:50:52, as
reported by the verifier). Independent Pop review rehashed retained
official archive bytes with both algorithms and matched original official
catalog and repository signing metadata and the exact actual receipt.
Local hash/metadata review is not another local cryptographic verifier run.

The reviewed source change pins this archive ONLY for the separate
`windows` held native qualification route. The historical receipt
explicitly leaves source-pin, product, native-build and distribution
authorization false. The protected production policy in
guided-desktop-production.py still has its independent signature receipt
pin, release controller key and verifier custody unset. No ordinary
installer or product feature flag is enabled.

A newly authorized exact current Windows marker must verify live first
attempt as before. The native job repeats the actual signature-only
verifier with fresh official bytes using the fixed signer config,
Microsoft-valid preinstalled NuGet, dual digests, both chains/timestamps,
online revocation and no-warning acceptance. Only after all those tests
pass may it exclusively retain the exact verified archive under the
fixed ephemeral runner path; source, hash, proof-only mark and first
attempt are cross-checked, both archive copies rehashed, and PowerShell
and the existing build-local staging script check SHA256 independently
before staging the allowlisted x64 SDK headers/static loader/license.
The diagnostic `windows-sdk` route never retains the archive. Only a
bounded signature-input receipt is retained as artifact, not SDK bytes.
Missing platform runtime, compile or actual WebGL/cue/input/lifecycle/
offline evidence still fails. No native Windows runner, actual package,
physical Windows device, release controller or normal distribution
admission is implied by this reviewed held pin.

### Held Windows checkout byte identity correction

Actual Windows held native run 52487841590 / job 162378298811 on exact
0684995 succeeded at strict official SDK input verification (bounded
artifact 18130502801), then failed before native compilation at
assets.cmake's reviewed runtime SHA256 gate. The exact original three
HTML Git blobs still match their original reviewed pins. There was no
repository path-specific Git EOL policy. A separate actual sparse
checkout of that exact source with repository-local core.autocrlf=true
reproduced the mismatch for all three reviewed HTMLs: the 1456, 2265
and 2738 original LF endings respectively materialized as CRLF.
A configure-only portable CMake fixture against that checkout failed
at the same reviewed-runtime hash gate. The original protocol.js
likewise changed its 188 LF endings to CRLF, which also defeats the
protected production bridge's exact LF byte anchors. The historical
runner did not retain its checkout hashes, so this is a reproduced
credible cause rather than an assertion of its unobserved exact bytes.

The successor uses only four exact-path Git attributes, `-text`, per
the [Git attributes check-in/checkout documentation](https://git-scm.com/docs/gitattributes#_checking_out_and_checking_in),
preventing format conversion for the immutable three runtime HTMLs
and app-owned protocol.js. No broad host/repo normalization, no
renderer byte, pin, CMake gate, product, source admission or CSP
change. Portable regression checks fresh real local sparse checkouts
with core.autocrlf=true and false plus Git source archives against the
original Git blob and reviewed HTML receipt hashes, and the held
Windows workflow checks these before native configure. Actual Windows
compile, real pixels, cue/input, offline, physical runtime and
installer qualification remain held.

### Held Windows C++/WinRT collection projection correction

Actual run 52491132912 / job 162389352277 at exact ff3c54 passed strict
verified SDK and reviewed runtime checkout/CMake gates, then failed in
native C++ compilation. The actual job log contained four primary C3779
diagnostics in guided_desktop_host.cpp: inherited IMap::Insert at 80:97,
428:66 and 429:54, and IVector::Append at 85:22. No other distinct primary
C++/CMake/MSBuild diagnostic was observed. Microsoft's
[C3779 documentation](https://learn.microsoft.com/en-us/cpp/error-messages/compiler-errors-2/compiler-error-c3779)
identifies missing corresponding C++/WinRT projection definitions;
[Windows.Data.Json](https://learn.microsoft.com/en-us/uwp/api/windows.data.json)
documents JsonObject and JsonArray's collection interfaces.
The exact source included Windows.Data.Json.h but not the corresponding
Foundation.Collections projection. The narrow successor includes the
explicit winrt/Windows.Foundation.Collections.h before the JSON header,
leaving original typed JSON conversion, bounds, renderer, input and
security contracts unchanged. A portable source regression against the
actual translation unit fails on the old missing include and passes on
the successor; the held Windows workflow checks it before actual native
build. No native MSVC rerun has occurred in this source test.
The next held Windows job still must compile the real application and
perform actual runtime proof; no package or product admission.

Actual Windows run 52493497913 / job 162397375010 on exact cac0ce7 passed
SDK input, reviewed checkout and CMake gates; previous C3779 collection
errors no longer appeared. The only fatal compiler diagnostic was C2220
at guided_desktop_host.cpp:450:78, caused by C4244 conversion from
int64_t to double for the pointer buttons JSON number. Other nonfatal
warnings were in existing audio/FLAC sources; they are not changed.
The value is already validated as an integer in the inclusive 0..7
mask domain before the DevTools event is constructed. The narrow
successor deliberately uses static_cast<double>(*down) at that one
JSON number call: all eight admitted values are exactly representable
and the original JSON number, mask guard and input methods are unchanged.
This follows Microsoft's
[C4244 guidance](https://learn.microsoft.com/en-us/cpp/error-messages/compiler-warnings/compiler-warning-levels-3-and-4-c4244)
for a validated intended conversion. No warning suppression or compiler
flag change. The portable source regression fails before and passes
after the correction; an actual next held MSVC native build and real
five-scene runtime are still required.

Actual Windows run 52495114468 / job 162402820597 on exact 4b4296d
advanced through the C++ compilation gate, then linked with LNK2019
(unresolved public flutter::PluginRegistrar constructor from
WindowsHost::Impl::Attach) and LNK1120 (one unresolved external).
The complete actual job log contained no additional distinct primary
compiler/linker failure. The pinned Flutter SDK
ae9b586f34a8443573f82ef57c3bf914a908cbf7 defines this constructor in
engine/src/flutter/shell/platform/common/client_wrapper/plugin_registrar.cc
(SHA256 253fe7fe1888557a92123c52b7e4382219819fe44afab597cd09e6c71e225b4c).
The exact existing Windows Flutter CMake wrapper defines the supported
static flutter_wrapper_plugin target with plugin_registrar.cc; the
flutter_wrapper_app target includes only the core and app wrapper
sources, not that implementation. The runner already links the app
wrapper. The narrow successor links the existing plugin wrapper
**only in the marked guided host block**. No manual source copying,
private engine handle, ABI shim, link flag, production marker or
ordinary unmarked target change. The actual WindowsHost still owns
its public registrar and its messenger/texture wrapper, closes views
before destruction, and FlutterWindow destroys the guided host before
the controller/engine. The source regression fails on the old missing
target and passes after the correction; actual native linking and
runtime remain a separate held proof.
