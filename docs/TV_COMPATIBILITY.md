# Television compatibility

The Android TV candidate provides the existing native Android OCF experience
with TV-safe spacing, larger readable text, initial visible navigation focus,
and a four-way remote. It does not create another app ID, a separate audio
player, or a new account requirement.

## Android TV and Google TV

For a compatible approved build, open OCF from the TV’s Apps list. Use the
direction keys on the remote to highlight Play, Library, Create, or Settings.
OK/Select opens a highlighted control, and Back returns to the previous screen.
For volume and playback-position sliders, Left/Right change the value and
Up/Down move to another control.
On long help or Quick Tour reading surfaces, Up/Down scrolls the highlighted
reading area without needing a touch screen. If the optional fullscreen Visualizer hides
its controls, an arrow or Select reveals the controls without activating them.

Download the desired recordings and Focus beds while connected; listen to saved
audio offline. Some Android TV devices expose a system document placeholder,
not a working file picker. OCF reports that limitation instead of silently
cancelling an audio import. A real system/OEM picker remains available on a
device that supports one. File import, choosing backup/export destinations and
recording can depend on the TV’s file picker and microphone. Existing saved
media and official downloads remain available for listening. Use stereo
headphones or earbuds supported by the TV, and Stereo check before practice.

The ordinary Android package retains its existing phone launcher, minimum API,
and distribution identities. Android TV/Google TV availability is limited to
the operating-system and CPU architectures supported by the actual installer
(e.g. ARM64 and x86-64 in current ordinary published Android packages). A 32-bit
TV is not implied to be compatible. Actual Play Console TV distribution,
physical television remote/headphone acceptance and approved signed package
availability remain release gates.

## Proof boundary

Source tests verify Android TV and phone launcher declarations; the branded
opaque 320×180 xhdpi TV banner; reliable directional slider navigation; TV-only
overscan margin and accessibility text floor; initial navigation focus and
traversal; a clear localized error for the known stock Android TV document
placeholder; fullscreen visualizer control reveal; and unaffected existing
adaptive shell and Welcome paths. This is separate from actual installed-device
verification and physical audio output.

See the [test matrix](APP_TEST_MATRIX.md). The TV evidence is a candidate QA
run, not a claim that a public version or store listing provides TV support.

### Installed Android TV QA evidence (2026-12-27 UTC)

The actual app was built with Flutter 3.50.1 as a disposable x86_64 debug
candidate based on public main `381ee2b2069c47e81d4df0384acaf037a624846c`
plus the product source changes in this draft. The temporary version label
`0.1.0-alpha.299`, code 299, is **QA-only** and does not identify a public TV
release. The exact final APK SHA-256 is
`9908355e6b8c49b84782404b9cc81cc76ae726a079dc69b814ebdb7900359b80`.
The official Android TV API 36 x86_64 image ran as a 1920×1080 virtual
television with software graphics. No real account, personal media, production
signing key or host audio output was used.

- Built manifest and installed package resolved both the ordinary and Leanback
  launcher intents to MainActivity. Touchscreen, microphone and Leanback
  features are optional; the application contains its TV banner.
- The OS package firewall was explicitly in deny mode throughout the final app
  test, not merely Wi-Fi disabled. A cold Leanback launch focused Play.
  D-pad navigation entered Library/Create/Settings and into their controls in
  candidate iterations; a Light appearance choice and two SHA-addressed
  synthetic saved files survived the final update.
- The focused reading surface scrolled the actual offline TV guide with
  remote arrows; Back returned to the prior Help control on the Play page.
- The stock Android TV system placeholder does not implement document
  selection. The actual Add Audio → role selection route presented the entire
  localized explanation inside a focused, remote-dismissible dialog. Select
  on Done returned focus to Add Audio; the existing saved media remained.
- An app-bundled one-second synthetic stereo reference was added using the
  genuine built-in UI and looped through actual native playback in an earlier
  candidate. The remote altered Volume 40%→45%→40%, moved Down off the slider,
  played, paused and resumed with actual Android MediaSession state transitions.
  A second, 180-second synthetic stereo WAV was seeded in the isolated debug
  Library only for seekable saved-file playback, **not** claimed as a successful
  stock TV system import. Its content digest was verified after update.
- The exact final run selected that long file through the existing Library/Local
  playback route, played offline, paused at 0:05, sought to 0:41 while paused
  using four Right presses, moved Down to Resume, resumed and advanced to 0:44,
  then stopped, using D-pad/Select only. Network denial was reconfirmed.
- Physical headphone sound/stereo channel balance, physical Siri/Android TV
  remote media-button keys, vendor TV system pickers, signed release packages,
  original native renderer on TV, and Google Play television eligibility remain
  unverified. Mocked fullscreen controls were tested in both visualizer feature
  modes; no Labs scene or protected release was brought into the ordinary APK.

Unmodified captures from the exact final debug package:
[initial Play focus](screenshots/android-tv-qa-play-1080p.png),
[offline TV help scrolled via D-pad](screenshots/android-tv-qa-guide-1080p.png),
[focused picker explanation](screenshots/android-tv-qa-picker-1080p.png),
and [paused real seek position](screenshots/android-tv-qa-seek-1080p.png).

Local regression evidence: 75 focused Flutter checks passed (9 optional skips),
27 marked visualizer/TV checks passed (2 optional skips), 85 Android packaging
contract tests passed (1 optional skip), clean Flutter analyzer, native help
translation parity and feature-document checks. Hosted PR CI is a separate gate.

## Guided visualization lessons on TV

A television is a useful screen for guided lessons. Future TV acceptance must
exercise the actual lessons in the experimental build, not substitute a static
image or independent demo. The Stillwater and Energy Bar source/assets remain
Labs-only; this ordinary TV foundation does not admit those assets or change
their distribution gates.

- On 720p, 1080p and 4K, the scene and large teaching captions must stay inside
  the safe area with readable contrast; retain reduced motion and the
  lightweight fallback.
- Use only a remote to select seated, standing or lying down, the relevant
  hand/target, manual and guided controls, seek, pause/resume, and return.
  Caption timing and scene position must follow the lesson clock.
- Keep narration optional and independently selectable from the background
  Focus bed, with separate source selection and volumes. A visual adjustment
  must not reset or replace the audio selection.
- Verify actual offline loading of the admitted models/effects/captions, touch
  independence, background/resume, and play/pause/seek on Android TV. Test the
  complete fullscreen hidden-controls → remote reveal → pause/resume → Back
  journey, restoring the prior focused control. A display/ambient wake hold must
  release when the visual is paused, stopped, backgrounded, static, or when
  playing audio only. Keep stereo-headphone Left/Right checks visible; verify
  physical stereo headphone routing separately from emulator state.
- Prove the animated pose-aligned REBAL, separate Energy Ball, Energy Bar,
  seven individually selectable chakra vortices and five body-map layers
  against the actual asset and lesson requirements before admitting a TV
  Labs candidate. Do not package experimental files into ordinary Preview,
  Google Play or production builds.

## Apple TV is a separate native platform

An iPhone or iPad IPA does not install on Apple TV. The current Flutter
iOS project targets the iPhone/iPad SDK and device families, and
[Flutter’s official deployment guide](https://docs.flutter.dev/deployment/ios)
explicitly does not support tvOS. The separate
[Apple TV platform](https://developer.apple.com/tvos/get-started/) supports
native SwiftUI and a remote focus engine. Apple requires a
[separate Xcode platform build](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-platforms/)
when offering a tvOS version of an iOS app.

The supported path is a distinct native tvOS presentation, sharing OCF’s
versioned public catalog/guide/session data contracts and the existing native
stereo C ABI where the Apple TV SDK proves compatible. First verify the native
engine's actual tvOS simulator/device compilation and linkage. Then verify
a separate SwiftUI TV catalog and player with the existing audio/clock/mix
semantics and Siri Remote focus. Port the applicable offline cache/download
verification, retained settings, localized guide, session compatibility and
guided lesson controls without requiring a login or silently introducing
iCloud. Include one approved self-contained scene/cue/audio set for native
tvOS offline practice even after the OS clears purgeable media caches; label
optional downloads as re-downloadable, and test cache eviction and capability
limitations explicitly.
The [separate native development product](../tvos/product/README.md) advances
this path with one original caption-guided offline practice, independently
saved next-session rain and cue levels, live volume, reduced motion, native
transport and a selected five-language OCF guide. It is a scoped development
slice rather than full catalog parity or an Apple TV installer. Its exact
Xcode device/Simulator target and XCUIRemote tests must pass the actual hosted
native lane; physical Apple TV hardware, stereo routing and Store acceptance
remain distinct gates. A subsequent native offline catalog phase makes all 59
current public written function guides and 73 canonical cue procedures
remote-browsable in five source-pinned locales, with category/page navigation
and persisted local favorites. It deliberately does not label written guides
as recordings or pull private/remote audio into the TV application.
The next visual-practice stage adds a silent procedural horizon with
manual public Focus/Relax/Reset guide steps, 5/10/20/30-minute monotonic timer,
repeat, static/fullscreen modes and persisted options. It can overlay the
existing native audio player without changing its position, transport or gain;
no official cue timestamps or recordings are asserted. The prerequisite
catalog native acceptance passed; this reviewed source stage still requires
its own successful real Simulator verification.
Only after installed Simulator and physical Apple TV acceptance should a
separate signed TestFlight/App Store tvOS path be considered.

Neither landscape iOS nor a successful iPhone TestFlight build establishes
Apple TV compatibility. Screen mirroring is not a native app or a replacement
for this work.

## Draft release-note copy — bind to an actual future release

These translations are candidate copy, not published version history.
The reviewed version-neutral chapter in `release-notes/localized-chapters.json`
is bound to the exact English block fingerprint and the four translations.
The build-time gate must match the actual frozen English chapter and allocate
its real version only at packaging; no speculative alpha reservation is made.

- **EN:** Compatible Android TV/Google TV builds appear in Apps with TV-safe spacing and remote navigation. Left/Right adjust sliders; Up/Down leave them. Arrow or Select reveals fullscreen Visualizer controls. TVs without a file picker show a clear message.
- **ES:** Las versiones compatibles con Android TV/Google TV aparecen en Aplicaciones, con márgenes seguros y navegación por mando. Izquierda/Derecha ajustan los deslizadores; Arriba/Abajo salen de ellos. Una flecha o Seleccionar muestra los controles del visualizador a pantalla completa. Los televisores sin selector de archivos muestran un aviso claro.
- **PT-BR:** Versões compatíveis com Android TV/Google TV aparecem em Apps, com margens seguras e navegação pelo controle. Esquerda/Direita ajustam os controles deslizantes; Cima/Baixo saem deles. Uma seta ou Selecionar revela os controles do visualizador em tela cheia. TVs sem seletor de arquivos mostram um aviso claro.
- **FR:** Les versions Android TV/Google TV compatibles apparaissent dans Applications, avec marges adaptées et navigation à la télécommande. Gauche/Droite règle les curseurs ; Haut/Bas les quitte. Une flèche ou Sélectionner affiche les commandes du visualiseur en plein écran. Un téléviseur sans sélecteur de fichiers affiche un message clair.
- **ZH-Hans:** 兼容 Android TV/Google TV 的版本显示在应用列表中，采用电视安全边距和遥控器导航。左右键调整滑块，上下键离开滑块。方向键或选择键显示全屏可视化器控件。没有文件选择器的电视会显示明确提示。
