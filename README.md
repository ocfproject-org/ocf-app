# OCF App

Open Consciousness Functions is a free, open-source app for guided audio, focus practice, and making sessions with your own recordings. Download recordings to listen offline, or build a session and keep it on your device. No account, ads, or telemetry.

[Install OCF on your device](https://ocfproject.org/native-apps/) · [GitHub releases](https://github.com/ocfproject-org/ocf-app/releases) · [Project website](https://ocfproject.org/) · [Changelog](CHANGELOG.md) · [Report an issue](https://github.com/ocfproject-org/ocf-app/issues)

### Updates for Linux GitHub previews

On supported Ubuntu or Pop!_OS 24.04 x86-64 installations of the marked
GitHub Debian preview, open **Settings → About OCF** to check for a newer
preview. Read that exact version's release notes and confirm the download
before OCF verifies the file and hands it to your system installer.
If it does not open, use the verified file path or the exact GitHub release
link. Use the installer or package manager for authorization. OCF does not
authorize or perform the install itself. After restarting OCF during the same
login, use Settings to recheck the original release and reopen the same package
without downloading it again. Remove the temporary copy only after closing the installer. Older unmarked packages must first update from
the appropriate GitHub release manually; use your normal package source if
you installed outside this channel.

## What you can do

- **Personal audio Sources (Android ARM64 direct Preview, API 28+).** Open Sources from a compatible audio picker, paste your own MEGA folder link, review it, then browse its folders by name. Select a file to preview, use in a session, or add to Library. Assign a signal bed's Focus level and title, and optionally trim on save. The app keeps folder details local; browsing does not download audio. Other builds do not yet have released MEGA browsing. The iOS/macOS native Sources provider is being prepared and remains subject to actual host/device and selected-transfer qualification. [Sources browser documentation capture](docs/screenshots/audio-sources-arm64-source.png).

- **Guided visual meditation (held ordinary qualification, not yet released).** The separate Labs .30 visual scene, reviewed recording cues, interactive preparation, energy practices, detailed Android viewer, independent audio and saved preferences are being integrated into the ordinary app. Full cross-platform detailed scenes, TV remote navigation, playback, upgrade and release checks remain required. [Qualification scope and test gates](docs/GUIDED_VISUAL_MAIN_QUALIFICATION.md). [Cross-repository regeneration and cue-sync engineering contract](docs/GUIDED_VISUAL_SYNC_CONTRACT.md).

- **Android TV and Google TV remote navigation (candidate, not yet released).** Compatible Android TV builds use the app launcher, readable landscape spacing and directional focus for a four-way remote. Select opens a highlighted control; Back returns to the previous page. Use Left/Right to adjust focused sliders and Up/Down to move on. Some TVs lack a system document picker or microphone; saved and downloaded OCF media remain available. [TV compatibility, actual test scope and remaining Apple TV work](docs/TV_COMPATIBILITY.md).

- **Windows Setup updates.** Per-user Setup installs can manually check for a newer version under **Settings → About OCF**. Portable ZIP and store installs update separately.

- **Browse and listen.** Find official recordings by function, see the cue and how it’s used, read transcripts, and browse suggested function stacks. Favorites and learned status help you pick up where you left off.
- **Play favorites.** Open **Play → Favorites** to review official recording shortcuts, saved custom timelines and Quick Play configurations together; nothing starts until you choose Play. Use the heart in official recording details or **Create → Saved sessions**, or Save to Favorites in Quick Play, to add a favorite. Remove it with the heart on Favorites.
- **Customize eligible official sessions with Smart Play.** Open Smart Play settings from a recording’s details to adjust its supported preparation and playback choices. Save choices for that recording or as the app default for future eligible recordings; individual choices take priority. The original Play button remains available and unchanged.
- **Play a Focus bed or your own audio without building a session.** Open **Play → Quick Play**. Choose **Presets** for a Focus bed or Farfield variant, **Library** for an existing track, or **Choose file** on Android, Linux, Windows, macOS or iOS to play WAV, FLAC, MP3 or compatible M4A without adding it to the Library. Compatible OGG files are also accepted on Linux and Android; compressed M4A/OGG decode locally to temporary WAV and may need more storage. Play once, loop for a duration or to a clock time, or choose **Until stopped**. In the separate background chooser, use **Presets** for pink, brown or white noise, slow stereo-sweeping pink noise, rain or ocean surf; use **Library** or **Choose file** for custom audio. Loop the custom background (on by default), or let it play once and finish independently while the main audio continues. Clear or reselect it before starting. Both layers are temporary and no directly selected file is added to the Library unless you explicitly save a Quick Play favorite. With a background selected, independently adjust the **Focus bed level** (or **Source audio level**) directly below its source choice and **Background volume** directly below the background choice in setup, or adjust both in Now playing while the master volume controls the whole mix. New Quick Play setups start the main source at 100%; lowering it keeps the stereo balance and does not boost the background. Without a background, the source plays at its usual full level. Ordinary Quick Play remains temporary. To reuse a setup, choose **Save to Favorites** or the heart in **Now playing** to capture your current layer levels, name it, and open **Play → Favorites** to review and start it. The favorite retains the source, background, both levels, looping, and timer; a clock-time stop resolves to its next occurrence. Save confirms copying any external audio into the Library without changing the original files. Favorites and available referenced media travel in saved-session backups. Now playing shows the chosen background alongside the source. For custom backgrounds, the file or Library title remains inside the app; system playback metadata and notifications show the generic background label. Numbered Focus presets are grouped with their variants, including MSS. Download a preset once to use it offline. Use **Download missing presets** to fill in the rest without getting another copy of the ones you have. Keep browsing or play a saved preset while downloads run. A brief on-screen message confirms completion, even if you leave the picker.
- **Take recordings offline.** Keep a recording or download a whole edition. Choose FLAC or MP3 where available; include Smart Play assets only if you want them. Follow named progress, leave the screen while a save continues, and retry an interrupted save without fetching files already verified. On Android, expand the download notification to see overlapping transfers. [Queue editions and resume after a restart](localization/offline-edition-queue.md).
- **App language for personal practice.** Current marked GitHub Preview Alpha.294 (Android, Linux and Windows) and Google Play Closed Alpha.289 offer **Settings → App language** with Follow device, English, Spanish, Brazilian Portuguese, French and Simplified Chinese. Translated guides, Preparation Learning, cues, affirmations, and Personal Function scripts are provisional text; choose your own voice to record a localized session. My Morning uses the selected language for official cues and affirmations, preserves your own text, and shows original historical cue wording alongside a provisional translation. Official recordings remain in their original language. Older English-only builds do not gain these choices automatically. In admitted Android Preview and Play packages, built-in playback and reminder notifications follow the app language, with English fallback; personal text is unchanged. Google Play availability depends on the current testing rollout. Apple language admission is separate: native macOS and iOS Simulator rehearsals passed, and the exact signed iPhone Alpha.294 archive passed the native locale checks. Signing does not establish physical-device installation or public App Store availability. See [desktop locale packaging](docs/DESKTOP_LOCALE_PAYLOAD.md) and [Apple locale packaging](docs/APPLE_LOCALE_PAYLOAD.md) for marked-build requirements.
- **Read help and app information offline.** Open **Settings → Listening help** or the help icon on the screen you are using. The guides, Quick Tour, and app information follow the selected admitted English, Spanish, Brazilian Portuguese, French or Simplified Chinese language; official recordings remain in English.
- **Report a translation problem.** In an admitted Spanish, Brazilian Portuguese, French or Simplified Chinese build, open the correction form from the Function Guide index, a provisional translated guide or reading script, or from **Settings → Listening help** (including its App language article). Review a template identifying the language, public reference, app version and section; copy it or choose to open your email or the official Discord. The app sends nothing automatically. [Help with translations (even just a word correction)](localization/TRANSLATION_GUIDE.md).
- **Play natural background sounds anywhere applicable.** Choose rain or ocean surf alongside the noise colors in Quick Play, local playback, custom mixes (including saved mix editing), and timelines. Mixes keep the independent background level and mute controls, and the bundled clips work offline. Original synthetic rain/ocean choices are unchanged; new field-recording rain, ocean and sea choices are separately labeled and credited. Slow stereo-sweeping pink noise is available in the same menus; only the generated noise moves gently left and right (one 20-second cycle), not the recording or voice.
- **Import compatible compressed audio.** M4A is a container: AAC is supported through the platform decoder; ALAC depends on the system codec (Apple AudioToolbox and Linux FFmpeg support it). Linux and Android also accept compatible OGG Vorbis/Opus; Apple and Windows OGG imports are not currently offered. Selected mono/stereo M4A/OGG files decode offline to app-private PCM WAV at their decoded sample rate without downmixing; it can require more disk space. The original file remains untouched. The Library retains the decoded WAV and original display name; temporary playback releases its WAV without creating a Library or backup entry. Other formats/unsupported variants, multichannel files and unavailable system codecs fail without changing an existing selection. [Audio import notes](docs/COMPRESSED_AUDIO_IMPORT.md).
- **Build your own sessions.** Record affirmations or Personal Function scripts in your voice on platforms with recording support. Combine them with Focus audio or imported WAV, FLAC, MP3 and M4A files, then save, replay, or export a session. Completing an eligible Personal Function built from the recording template can mark its underlying function learned without counting an official recording as played.
- **Create shareable custom OCF functions.** In **Create → Create a custom OCF function**, fill the name, opener, body, closer and cue fields, review standard blocks and record the required words using exact shared or local recordings. Choose sound beds and ending, or explicitly customize the preparation for the assembled session. The saved text recipe can be imported/exported independently of audio and official learning. [Custom function guide](docs/milestones/CUSTOM_FUNCTION_APP_INTEGRATION.md).
- **Build editable Focus journeys.** In **Create → Build a Focus journey**, start with full guided preparation; new guided components preselect the exact Focus 10 bed, preferring the numbered source or the sole exact locally available Focus 10 variant, which you may remove or replace, and choose ordered unguided Focus holds and their independent durations. A pinned preparation bed retains its verified Focus level; choose narration or a local preparation bed directly from a file or the Library. Directly selected preparation files are copied into the Library for durable saved-session playback. Record local narration with actual OCF words in the selected language and separate pacing guidance. Energy Ball is the OCF heart-centered exercise, not REBAL, and journey recordings are ordinary narration, not affirmations. Guided preparation fits the narration length by default; select a fixed duration explicitly, or turn Fit duration to voice back on. Silent and omitted preparation remains unchanged. Choose an exact locally available bed or explicitly select your own for unsupported levels; no alternative level is substituted. Library choices are role-aware: ordinary narration or exact shared takes, signal beds for Focus holds, ambience for optional preparation sound beds. Existing explicit selections can be replaced or removed without retagging files. Matching downloaded catalog beds are identified by exact content, not names. Optional user-directed stereo motion works with any selected bed and sufficient join time; it does not verify the audio’s Focus frequency. On an ascending hold, optionally record or select a count-up narration, followed by quiet counting time before the transition or sweep. The editable text contains the spoken numbers rather than an instruction to improvise, and does not generate audio; count-up and interval reminder are mutually exclusive on the same hold. Save, reopen or share the editable journey recipe with optional continuous background from Library, Presets or Choose file and natural end fade, then review in Timeline. The shared source chooser uses the same accessible Library, Presets and Choose file actions wherever that audio role permits. The background continues through a source-free preparation interval. [Focus journey guide](docs/milestones/FOCUS_JOURNEY_FOUNDATION.md).
- **Add optional timeline sounds.** In **Create → Timeline**, choose continuous white, pink, or brown noise, slow stereo-sweeping pink noise, rain, or ocean surf, and separately choose a gentle chime or gong for block transitions. Rain and ocean use the same bundled sounds as Quick Play and run offline across block boundaries, including timed silent blocks. Both are off by default. Fixed-length blocks can be silent, and each block shows In, Out, and duration. Field recordings are separate stereo rain, stereo ocean and mono sea choices; [creator credits and CC0 provenance](assets/ambience/FIELD_RECORDINGS.md) are also available in Settings → Open-source licenses. Choose a background from Library, Presets, or Choose file; direct files are imported into managed storage for this reusable timeline. Building-block beds also offer official Focus presets, while voice clips accept narration and affirmations. The same sounds carry into FLAC export; saved timelines and portable backups retain bundled selections without copying the bundled sound and preserve references to custom managed audio. Leave a new block unnamed and OCF gives it the next available Block number; custom names are still supported.
- **Interval reminders.** Off by default, enable a gentle gong, chime, or a short (up to 8 seconds) Library/file sound in a bed-backed timeline block, reusable definition or individual occurrence, Focus journey hold, or Quick Play. Choose an interval of 1–60 minutes and its own level. Reminders follow elapsed playback, stop while paused, and do not replay missed sounds when seeking. A reminder is skipped if it cannot fit before the block or timer ends, a final fade, or an explicit transition/waking cue. Custom reminder files are explicitly added to the Library; saved sessions, favorites, portable packs and backups retain their references. Official recordings are unchanged. [Interval reminder guide](docs/INTERVAL_REMINDERS.md).
- **Preview saved Focus beds.** A saved bed's picker row offers a separate **Preview saved bed** control, playing up to 30 seconds of the actual local audio at the current OCF volume with pause, resume and stop. Tap the bed itself to select it without starting a session. Leaving the picker stops the sample; an existing session is never replaced. Cached selection shows verification progress and checks the exact managed recording without scanning unrelated Library files or blocking the interface with the checksum. Missing beds still require an explicit download.
- **Consistent audio source choices.** Quick Play, Personal and Custom Function setup, timeline and journey editors, working and named mixes, affirmation tracks, audio replacement and Local playback use the shared Library, Presets and Choose file buttons wherever the source is eligible. Choose an explicit source; durable managed imports remain in Library even if editing is cancelled, while directly selected Local playback files remain temporary. Generated background levels remain independent. [Audio source picker guide](docs/milestones/AUDIO_SOURCE_PICKER_MIX_LOCAL.md). Long compressed audio is decoded locally to managed float WAV when explicitly imported; a one-hour 48 kHz stereo file can need about 1.38 GB plus the original input while processing. The picker shows the current processing stage and decoded bytes, and Cancel retains the previous choice. Once imported, select the copy from Library immediately; selecting the same original bytes and role again verifies and reuses the saved copy instead of repeating the decode. Temporary direct playback remains temporary.
- **Continuous custom timeline and journey backgrounds.** Choose a single custom continuous background from Library or a file in Timeline and Focus journeys; it loops underneath even timed source-free blocks and is preserved in saved sessions and portable ZIPs. Preset backgrounds remain available.
- **Blend timeline backgrounds.** In **Create → Timeline**, choose **Bed transition fade** to adjust the transition between adjacent background beds. Auto keeps the previous behavior; short blocks or limited audio can shorten longer fades. [Timeline bed transitions](docs/timeline-bed-transitions.md). Choose an optional **End-of-timeline fade** for the complete mix at natural completion; early time limits retain their existing fade. Newly created bed-backed blocks loop by default and show the included audio duration and available time from the selected start. Existing saved loop choices are unchanged. Duration and voice-fit tail fields keep keyboard focus and the cursor while the measured bed-length guidance updates.
- **Reuse linked timeline blocks.** Open **Create → Timeline → Linked block editor**. Keep content in one definition and use it at multiple positions with independent lengths, exits and per-pair transitions, fades or Focus sweeps. Existing timelines are not automatically linked. [Linked timeline guide](docs/timeline-reusable-placement-model.md).
- **Manage your saved work.** Edit saved sessions, replace a background bed throughout a working timeline from Library, or reset just the working timeline without deleting saved sessions, reusable blocks or recordings.
- **Keep a personal practice.** Use focus timers and check your headphone channels.
- **Practice reminders on supported platforms.** Optional local daily affirmations, My Morning, reality checks, bedtime cues and a one-time dream reminder are available in supported native builds. New schedules start off; turn on what you want and explicitly save. Android continues its native notification support; iOS/iPadOS and macOS use Apple local notifications, and eligible Linux/Windows installations use native user timers/toasts. Notifications never start practice audio, and personal scripted text is not exposed in general desktop/Apple messages. Actual Apple public distribution and physical-device acceptance remain separate. See the [native reminder capability and verification matrix](docs/milestones/CROSS_PLATFORM_NATIVE_REMINDERS.md).
- **Native reminder platform limits.** Linux enrollment requires the conventional same-user systemd notification bus in a running local desktop session. Owned helper units bind only to that user’s runtime bus, never changing the manager-wide environment or enabling linger. If the session bus is unavailable, existing OCF timers can still be disabled and saved when the user manager is reachable. Windows Setup uses the system notification sound and a finite dated queue (up to 18 days, or 30 days for a one-time dream); open OCF regularly to refresh. Portable Linux/Windows copies do not register timers. Apple/Linux offer bundled preset tones only; actual OS delivery and sound depend on the platform settings.
- **Bedtime tone sources.** In Android practice reminders, use Library for an eligible standalone ambience or complete recording (0.05–8 seconds, up to 2 MiB), Presets for bundled tones, or Choose file for compatible WAV, MP3, FLAC, M4A or OGG. The gentle normalized cue is a local copy; the Library original is unchanged, and preview does not schedule a reminder. Save to apply it. Prompt-bound takes, Focus beds, long recordings, packed media and unsupported sources are excluded from the bedtime Library chooser. Apple and Linux offer only bundled tones; Windows uses the system notification sound.
- **Keep your data under your control.** On Android, Linux, and Windows, back up and restore settings, sessions, recordings, and practice data without an account. Diagnostic reports stay local unless you choose to share them.
- **App updates for Android Preview.** Check for a compatible build in **Settings → About OCF → App updates**. Optional foreground checks and in-app notices are off by default. Check the exact offered version. If Android has not allowed OCF as an installation source, the offer shows **Open Android install settings** before download. Grant or decline, return to OCF, and recheck if needed. The app never begins installing automatically; explicitly choose **Download verified update**, or on Android 10+ save the verified APK to Downloads and open it in Files. Android still requires your confirmation; Google Play uses its own updater. [How Preview updates work](docs/ANDROID_PREVIEW_UPDATES.md).

- **Optional Visualizer.** In current Android Preview and Play builds that include the Visualizer, start any audio in OCF and choose **Visualizer** from **Now Playing**. Watch inline or full screen; it is an optional display while listening, not a separate practice mode. The first open explains that some Original MilkDrop presets flash rapidly and lets you keep listening without visuals. If you start, OCF downloads the catalog from projectM on GitHub once; the verified cache works offline, and the presets keep their original motion. [Visualizer help](docs/LABS_MILKDROP_GALLERY.md). [Marked Linux Preview builds](docs/LINUX_EYES_OPEN.md) use the same searchable Gallery. In supported packages, choose Audio, Independent signal, Focus profile reference (manual, not phase-synced), Measured stereo, or Smooth flow from Visual source. Smooth flow uses its own animation. Measured stereo follows a single reliable pair automatically, or lets you explicitly select one measured layer when several distinct pairs are available. When measurements are uncertain or the chosen layer disappears, it uses clearly labeled independent visual motion instead. None of these sources changes audio playback.

For developers testing optional visual sources, see the [isolated Visualizer build and test plan](docs/milestones/EXPERIMENTAL_VISUAL_SOURCES.md). The [ordinary release capability plan](docs/ORDINARY_RELEASE_CAPABILITIES.md) describes package admission for Android Preview, Play signing inputs and pinned-renderer Linux. Older builds do not gain these options automatically; physical-device and Store rollout validation remain separate.

## Release and channel status

[Alpha.294 GitHub Preview](https://github.com/ocfproject-org/ocf-app/releases/tag/v0.1.0-alpha.294) includes signed ARM64 and x64 Android APKs, the Linux DEB and Windows ZIP/Setup. [Alpha.289 Google Play Closed Alpha](https://ocfproject.org/native-apps/#closed-alpha-on-google-play) includes the shared session features listed above; direct GitHub installer permission changes do not apply to Play. The first signed Apple iPhone build (.294) passed native packaging and Apple TestFlight processing for internal testing. At the verified processing checkpoint, France export-compliance documentation remained outstanding before internal tester eligibility. Public App Store distribution is separate; a processed build is not a public listing. The separate [Android Labs](https://github.com/ocfproject-org/ocf-app-labs/releases) is deliberately more experimental than the ordinary Preview; its Stillwater 3D and Energy Bar lessons are **not** part of the ordinary Preview or Play builds.

## Screenshots

### Personal audio Sources

Actual source-widget capture with a synthetic in-memory folder, no remote file download or private links. This illustrates the current ARM64 direct Preview browser layout, not installed-device evidence.

<img src="docs/screenshots/audio-sources-arm64-source.png" alt="Sources breadcrumb, selected file and available import actions" width="280">

The earlier Linux Browse, function detail, Create and language examples below are from the installed Alpha.277 Debian package on Pop!_OS 24.04, in an isolated 1280×720 session. Updated Android screenshots use verified signed Preview builds on a clean API 36 x86-64 emulator. Older captures and development tests are labeled separately.

### Held ordinary guided visual qualification (source captures only)

Actual ordinary OCF Preview production Flutter widgets, in an isolated 490×950 dark-theme Pop!_OS widget test, showing Play → Visual practice → Energy Ball. These debug source captures exercise the shared lightweight visual path, not the installed Android detailed renderer, physical playback or TV hardware. The [qualification record](docs/GUIDED_VISUAL_MAIN_QUALIFICATION.md) identifies the remaining gates.

<img src="docs/screenshots/guided-visual-play-source.png" alt="Ordinary Play source widget with Visual practice entry" width="280"> <img src="docs/screenshots/guided-visual-modules-source.png" alt="Actual source visual practice menu with four study modules" width="280"> <img src="docs/screenshots/guided-visual-energy-ball-source.png" alt="Actual source Energy Ball lightweight visual scene and appearance controls" width="280">

### Current installed Android Preview (.294)

The following are actual, unmodified screenshots of the exact signed public x64 APK (Alpha.294, build 2294, source `fd978bed52fbdbac6a346a3dc77d45a62331663f`) installed on a disposable offline Android 36 emulator, with original synthetic test audio only. No physical phone/audio-device or Apple install claim. Older source capture and platform images below are intentionally retained and labeled by their original evidence.

<img src="docs/screenshots/alpha294-play-home.png" alt="Installed .294 Play home with Browse official recordings, Favorites and Quick Play" width="280"> <img src="docs/screenshots/alpha294-create.png" alt="Installed .294 Create home with custom mix, timeline, Focus journey, and custom OCF function entry points" width="280"> <img src="docs/screenshots/alpha294-custom-function-authoring.png" alt="Installed .294 custom OCF function form, clearly labeled community rather than official" width="280">

<img src="docs/screenshots/alpha294-focus-journey-preparation.png" alt="Installed .294 Focus journey preparation begins Full with guided narration and explicit local sound bed choices" width="280"> <img src="docs/screenshots/alpha294-journey-preparation-scrolled.png" alt="Installed .294 Focus journey preparation cards and additional editable controls" width="280">

<img src="docs/screenshots/alpha294-quick-play-levels.png" alt="Installed .294 Quick Play with a synthetic file, Ocean surf, source 100 percent and background 25 percent" width="280"> <img src="docs/screenshots/alpha294-background-presets.png" alt="Installed .294 shows only eligible continuous background presets including sweeping pink and credited field sounds" width="280"> <img src="docs/screenshots/alpha294-quick-play-favorite.png" alt="Installed .294 favorite confirmation explains copying a temporary external file to Library without changing the original" width="280">

<img src="docs/screenshots/alpha294-journey-count.png" alt="Installed dark .294 Focus journey count-up narration with editable 10 to 12 wording, file or recording choice, and a quiet counting time" width="280"> <img src="docs/screenshots/alpha294-journey-progression.png" alt="Installed dark .294 adjacent Focus 10 and 12 holds with independent bed, level, reminder and stereo motion controls" width="280"> <img src="docs/screenshots/alpha294-focus-journey-dark.png" alt="Installed .294 Focus journey preparation in dark appearance" width="280">

<img src="docs/screenshots/journey-count-narration-source.png" alt="Current source recorder showing the actual twelve through fifteen words, separate pacing guidance, automatic clip name and narration-only save controls" width="280">

Current Flutter source recorder captured with an isolated synthetic PCM recording fixture; not an installed release or real microphone test.


<img src="docs/screenshots/alpha294-interval-reminder-controls.png" alt="Installed .294 optional Gong interval reminder with 5-minute period and 35 percent level" width="280"> <img src="docs/screenshots/alpha294-favorites.png" alt="Installed .294 Favorites contains a saved synthetic Quick Play configuration and a remove action" width="280"> <img src="docs/screenshots/alpha294-play-dark.png" alt="Installed .294 Play home in dark appearance" width="280">

<img src="docs/screenshots/alpha294-settings.png" alt="Installed .294 About shows exact version 0.1.0-alpha.294, build number 2294 and Preview update controls" width="280"> <img src="docs/screenshots/alpha294-languages.png" alt="Installed .294 App language menu offers Follow device, English, Spanish, Brazilian Portuguese, French and Simplified Chinese" width="280">

### Current packaged Linux Preview (.294)

Actual Alpha.294 release DEB, extracted without installing or changing the host's existing OCF session, launched in a disposable offline 1280×720 Xvfb window on Pop!_OS. The same ordinary Create and Focus journey screens are available in the desktop layout.

<img src="docs/screenshots/alpha294-linux-home.png" alt="Packaged Linux .294 Play home in wide layout with Favorites and Quick Play" width="760">
<img src="docs/screenshots/alpha294-linux-create.png" alt="Packaged Linux .294 Create home in wide layout with Focus journey and custom function choices" width="760">
<img src="docs/screenshots/alpha294-linux-journey-preparation.png" alt="Packaged Linux .294 guided Focus journey preparation with explicit sound source choices and default Fit duration to voice" width="760">

[Exact capture provenance and SHA-256 checksums](docs/screenshots/ALPHA294_CAPTURES.md).

### Official recordings
<img src="docs/screenshots/official-library-linux.png" alt="The OCF official recording library with search, filters, and function cue previews" width="760">

### Play favorites
Actual source-widget captures in a clean synthetic local profile, not installed-device evidence. The collection combines official recording details and saved timelines without starting playback.

<img src="docs/screenshots/community-favorites-widget-light.png" alt="Favorites lists an official recording and a saved custom timeline with independent remove-favorite actions" width="300"> <img src="docs/screenshots/community-favorites-widget-dark.png" alt="The same Favorites collection in dark appearance" width="300">

### Function detail
<img src="docs/screenshots/function-detail-linux.png" alt="Access to Energy function detail with its cue, guidance, Play and Keep offline actions" width="760">

### Create
<img src="docs/screenshots/create-linux.png" alt="Create tab with options to build a mix or timeline, record audio, and open saved sessions" width="760">

<img src="docs/screenshots/create-android-277.png" alt="Earlier Alpha.277 Android Create tab with custom mix, session timeline and recording tools" width="300">

Alpha.277 Android timeline: choose a bed transition fade, optional continuous noise and a transition cue, or create a timed block with no sound bed or voice. The play order shows each block’s In, Out and duration.

<img src="docs/screenshots/timeline-bed-transition-android-277.png" alt="Installed Alpha.277 timeline with four-second bed transition selected" width="300"> <img src="docs/screenshots/timeline-optional-sounds-android-277.png" alt="Installed timeline with continuous pink noise and gentle chime selected" width="300">

<img src="docs/screenshots/timeline-silent-block-android-277.png" alt="Timed silent building block with no bed, no voice, exit signal off and 60-second fixed duration" width="300"> <img src="docs/screenshots/timeline-block-clock-android-277.png" alt="Actual play order with automatic block names and separate In, Out and duration times" width="300">

Actual Linux candidate natural-sound choices in timelines, standalone local playback, and custom mixes (all reuse the bundled Quick Play clips):

<img src="docs/screenshots/timeline-natural-backgrounds-linux.png" alt="Timeline continuous background menu with Rain and Ocean surf" width="280"> <img src="docs/screenshots/local-natural-backgrounds-linux.png" alt="Local playback sound type menu with Rain and Ocean surf" width="280"> <img src="docs/screenshots/mix-natural-backgrounds-linux.png" alt="Custom mix background sound layer menu with Rain and Ocean surf" width="280">

Community playback controls (actual light and dark source-widget captures; installed-device verification is separate):

<img src="docs/screenshots/community-timeline-fade-widget-light.png" alt="Timeline editor with a five-second natural end fade and slow stereo-sweeping pink noise selected" width="300"> <img src="docs/screenshots/community-background-menu-widget-dark.png" alt="Timeline background picker in dark appearance with the original synthetic and new stereo rain/ocean, mono sea field recordings" width="300">

Linked blocks and per-join controls (actual source widgets in a clean synthetic Flutter test profile, not installed-device screenshots):

<img src="docs/screenshots/timeline-linked-editor-widget.png" alt="Linked block editor with one Focus 10 definition used at two independent durations, plus a Focus 12 block and different transition settings" width="390"> <img src="docs/screenshots/timeline-linked-join-widget.png" alt="Edit join with a stereo sweep, gentle chime and specific two-second bed transition fade" width="300">

Custom OCF function authoring and review (actual source widgets, clean synthetic English test profile, not a public installed release):

<img src="docs/screenshots/custom-function-authoring-widget-light.png" alt="Custom function authoring with name, opener, body, closer, separate display and spoken cue, and explicit cue usage" width="300"> <img src="docs/screenshots/custom-function-review-widget-dark.png" alt="Reviewed standard ordered custom function blocks, exact text and cue, and save recipe action in dark appearance" width="300">

Shared role-aware source choices and a selected continuous custom journey background (actual source-widget capture, not installed-device proof):

<img src="docs/screenshots/mix-source-chooser-widget-light.png" alt="Shared source chooser across ambience, recorded bed, spoken and generated mix lanes" width="280"> <img src="docs/screenshots/journey-custom-background-widget-dark.png" alt="Custom continuous background selected from Library in Focus journey with other source choices" width="280">

<img src="docs/screenshots/bedtime-library-tone-widget.png" alt="Actual bedtime tone chooser widget with Library, Presets and Choose file; selected synthetic Library cue and reminders disabled" width="280">

*Bedtime chooser widget rehearsal with a synthetic short Library clip; device notification delivery is a separate acceptance test.*

<img src="docs/screenshots/apple-practice-reminders-widget-dark.png" alt="Synthetic Apple reminder Settings showing off-by-default bedtime cues and bundled Presets only" width="280"> <img src="docs/screenshots/linux-reminder-session-unavailable-widget-dark.png" alt="Actual synthetic Linux reminder Settings warning of unavailable standard user session while all new reminders are off" width="280"> <img src="docs/screenshots/windows-practice-reminders-widget-light.png" alt="Actual synthetic Windows reminder Settings showing system notification sound and finite queue limits" width="280">

*Platform Settings widget rehearsals with synthetic state. Apple physical notification permission/delivery, Linux human desktop interaction and Windows Action Center taps are separate acceptance checks.*

Focus journey preparation, progression and end settings (same source-widget capture, with the unresolved Focus 18 choice explicitly visible):

<img src="docs/screenshots/focus-journey-preparation-widget-light.png" alt="Focus journey full guided preparation with selected narration, optional sound bed, verified level, independent gain and direct file choices" width="280"> <img src="docs/screenshots/focus-journey-progression-widget-dark.png" alt="Suggested progression toward Focus 18 with independent Focus 10, 12 and 15 holds and bed selection" width="280"> <img src="docs/screenshots/focus-journey-sounds-widget-dark.png" alt="Unresolved Focus 18 bed prompts explicit selection; natural end fade and credited stereo field rain selection are visible" width="280">

Earlier Flutter test captures: [four-second bed transition](docs/screenshots/timeline-bed-transition.png), [optional sounds and two timed blocks](docs/screenshots/timeline-optional-sounds.png).

### App language

Choose the app language in Settings. Alpha.277 Linux includes the full Spanish and Brazilian Portuguese personal-practice text and cues while preserving the original recording language.

<img src="docs/screenshots/settings-language-linux-277.png" alt="Linux Alpha.277 About and App language settings" width="760">
<img src="docs/screenshots/settings-spanish-linux-277.png" alt="Linux Settings localized in Spanish with Español selected" width="375"> <img src="docs/screenshots/settings-portuguese-linux-277.png" alt="Linux Settings localized in Brazilian Portuguese with Português selected" width="375">
<img src="docs/screenshots/browse-spanish-linux-277.png" alt="Spanish recording catalog with translated function titles, descriptions and cues" width="375"> <img src="docs/screenshots/browse-portuguese-linux-277.png" alt="Brazilian Portuguese recording catalog with translated function titles, descriptions and cues" width="375">

Android Preview Alpha.277 offers the same locale choices and uses the selected language for built-in notifications.

<img src="docs/screenshots/settings-language-android-277.png" alt="Android Preview App language dropdown with device language, English, Spanish and Brazilian Portuguese" width="300"> <img src="docs/screenshots/settings-spanish-android-277.png" alt="Android Settings in Spanish with app language set to Español" width="300">

Current admitted regular releases offer Français (provisoire) and Simplified Chinese alongside English, Spanish and Brazilian Portuguese. All official audio keeps its original recording language. The historical example below is from the actual isolated packaged French rehearsal.

<img src="docs/screenshots/listen-french-linux-rehearsal.png" alt="OCF Listen home and side navigation in provisional French, after reopening the private Linux test package" width="375">

The localized correction form prepares a reference template without sending anything.

<img src="docs/screenshots/translation-report-android-277.png" alt="Spanish translation-report template with language, reference, app version and optional copy or draft actions" width="300">

### Interval reminders

Actual 490×950 Flutter block editor source capture from the isolated development candidate based on b45fb55, with the actual OCF dark theme, synthetic local audio metadata and bundled Roboto fonts. Not installed or physical-device evidence.

<img src="docs/screenshots/interval-reminder-source-block.png" alt="Source block editor with its optional interval reminder enabled and a short Library reminder selected" width="300">

### Quick Play

Named Quick Play favorites in the actual isolated Linux source-candidate app. The setup retains both audio levels and repeat choices; saving a temporary file explicitly asks to copy it to the Library. The heart in Now playing captures adjusted live levels. A saved favorite opens for review, without automatically playing. These are synthetic non-musical fixture captures, based on Alpha.285 source 7a03636a35942230899973713f9f9b57202d04ad plus this feature, not signed installed or physical-device captures.

<img src="docs/screenshots/quick-favorite-setup-dark.png" alt="Dark Quick Play setup includes a Save to Favorites button, independent source and background levels, and a duration timer" width="300"> <img src="docs/screenshots/quick-favorite-setup-light.png" alt="The same Quick Play favorite controls in light appearance" width="300"> <img src="docs/screenshots/quick-favorite-confirm-dark.png" alt="Save to Favorites dialog names the configuration and clearly explains copying the temporary external audio into the Library" width="300"> <img src="docs/screenshots/quick-favorite-list-light.png" alt="Play Favorites shows the named Evening Quick Play configuration with an independent remove-favorite action" width="300">

<img src="docs/screenshots/quick-favorite-player-dark.png" alt="Now playing has a heart to save the current Quick Play setup, including adjusted source level 55 percent and background volume 72 percent" width="300">

<img src="docs/screenshots/quick-play-android.png" alt="Quick Play with a synthetic WAV selected, Ocean surf added, and the loop set to Until stopped" width="300"> <img src="docs/screenshots/quick-play-presets-android.png" alt="The Focus picker places the Focus 10 MSS variant beside Focus 10, groups Focus 11 variants, and has a Download missing presets action" width="300">

Focus downloads show the active preset and progress. The bulk picker displays the download size before starting.

<img src="docs/screenshots/quick-play-download-android.png" alt="Android Focus picker shows Focus 10 MSS downloading, with a progress bar and Cancel download" width="300"> <img src="docs/screenshots/quick-play-missing-presets-android.png" alt="Android asks before downloading missing presets and lists the remaining transfer size" width="300">

<img src="docs/screenshots/focus-bed-audition-picker.png" alt="The actual source-candidate Focus picker offers a separate Preview saved bed control" width="280"> <img src="docs/screenshots/focus-bed-audition-playing.png" alt="The actual Focus bed picker has pause and stop audition controls while the saved row remains separately selectable" width="280">

Source-candidate Pop!_OS Flutter app route with one-minute synthetic stereo FLAC test tone, checksum-pinned test catalog and actual paced-null native engine; these are development captures, not physical-device or official recording captures.

Quick Play and preset picker: signed Alpha.277 Preview on API 36. Download-progress screenshots: clean API 36 emulator, development build from Focus download source 848e17f.

Earlier source capture: shared Library, Presets and Choose file controls with independent Focus bed and background levels in setup and Now playing. These are actual Pop!_OS Linux Flutter application route captures using a checksum-verified synthetic test bed and synthetic background, with paced-null native playback; not installed Android or physical audio-device screenshots.

<img src="docs/screenshots/quick-play-levels-source-setup.png" alt="Quick Play setup shows the Focus bed level at 25 percent and background volume at 80 percent, with Ocean surf selected" width="300"> <img src="docs/screenshots/quick-play-levels-source-player.png" alt="Now playing controls show master volume 70 percent, Focus bed level 35 percent and background volume 80 percent" width="300">

Custom background audio in the actual source-candidate Quick Play app: select a separate local file or Library track, optionally loop the background, and adjust both levels. Linux Flutter source-route captures with synthetic non-musical markers and native paced-null PCM verification; not installed device captures.

<img src="docs/screenshots/quick-play-custom-background-source-setup.png" alt="Quick Play custom background setup with an external background file, looping enabled and independent levels" width="300"> <img src="docs/screenshots/quick-play-custom-background-source-player.png" alt="Now Playing shows the custom background filename beside the Focus source and independent volume levels" width="300"> <img src="docs/screenshots/quick-play-custom-background-source-desktop.png" alt="Desktop Quick Play selects a Library background and turns off background looping independently of the main audio loop" width="490">

Actual installed Android API 36 disposable debug QA build (not a signed public release), using only synthetic WAV selections. This verifies the system document picker, custom background at 100%, independent source level, and Library background looping off.

<img src="docs/screenshots/quick-play-custom-background-android-qa-setup.png" alt="Installed Android debug Quick Play setup, external primary WAV and custom background WAV with source 25 percent and background 100 percent" width="300"> <img src="docs/screenshots/quick-play-custom-background-android-qa-player.png" alt="Installed Android debug Now Playing shows selected custom WAV, source 25 percent and background 100 percent" width="300"> <img src="docs/screenshots/quick-play-custom-background-android-qa-library.png" alt="Installed Android debug Quick Play with explicit Library background and background repeat switched off, while the primary repeats" width="300">

### Visualizer (Android Preview)

<img src="docs/screenshots/visualizer-player-android.png" alt="Alpha.277 Now Playing shows a synthetic WAV, the Volume slider and the Visualizer button" width="300"> <img src="docs/screenshots/visualizer-inline-android.png" alt="Alpha.277 Now Playing with an Original MilkDrop preset inline and fullscreen, pause, visual source, preset and rotation controls underneath" width="300">

<img src="docs/screenshots/visualizer-first-use-android.png" alt="First-use Visualizer notice explains that original presets can flash rapidly and prompts before starting them" width="300"> <img src="docs/screenshots/visualizer-source-options-android.png" alt="Visual source menu with Audio, Independent signal, Focus profile reference, Measured stereo and Smooth flow" width="300">

<img src="docs/screenshots/visualizer-focus-reference-android.png" alt="Manual Focus profile reference picker showing Focus 10, 11, 12, 15 and 21 profiles" width="300"> <img src="docs/screenshots/visualizer-smooth-flow-android.png" alt="Smooth flow uses a separate wave-strand animation and has no MilkDrop preset controls" width="300">

<img src="docs/screenshots/visualizer-fullscreen-android.png" alt="An original MilkDrop preset fills the Android screen with application controls and system bars hidden" width="300"> <img src="docs/screenshots/labs-milkdrop-gallery-android.png" alt="Cached original MilkDrop preset gallery, available offline" width="300">

The Android Visualizer screenshots are actual signed Alpha.277 Preview on a clean API 36 emulator, with a synthetic WAV.

<img src="docs/screenshots/linux-visual-source-278.png" alt="Actual Linux Alpha.278 Visualizer source selector offering Audio, Independent signal, Focus profile reference, Measured stereo and Smooth flow" width="760">

Linux source selector: actual Alpha.278 Debian package on Pop!_OS 24.04 in a clean isolated 1280×720 session, synthetic WAV and null audio output. Tap the artwork in fullscreen to reveal OCF controls, or swipe from an edge to reveal Android controls temporarily.

<img src="docs/screenshots/visualizer-measured-fallback-android.png" alt="Android Now Playing shows the independent visual motion fallback while waiting for a measured stereo reading; audio remains playing" width="300">

Measured fallback: actual API 36 x86-64 disposable Android candidate, 1080×1920, using the compiled measured-layer Dart code and unchanged Alpha.278 native engine. The native tap remained in its waiting state in this emulator. The screenshot verifies the independent fallback, not a selected measured layer or a distributed release.

<img src="docs/screenshots/linux-measured-layer-picker.png" alt="Actual Linux candidate showing two distinct measured layer choices for the released Focus 11 older Farfield bed" width="450"> <img src="docs/screenshots/linux-measured-layer-selected.png" alt="Actual Linux candidate following the explicitly selected 7.40 Hz stereo layer while Quick Play continues" width="450">

Measured layers: actual Linux candidate running the checksum-verified released Focus 11 older FLAC via the official Quick Play catalog, using the existing paced-null native test backend. Both distinct carrier pairs appeared; the chosen 7.40 Hz layer remained selected on a subsequent measurement. This demonstrates the candidate UI and audio-analysis path in isolated QA, not a physical audio-device check.

### Android Preview app updates

<img src="docs/screenshots/android-preview-app-update-settings.png" alt="Android Preview About screen shows separate switches for automatic checks and update notices, both off" width="300"> <img src="docs/screenshots/android-preview-app-update-available.png" alt="Android Preview shows notes for the exact version, a link to release history, and Open GitHub release" width="300">

The verified signed Alpha.273 Preview discovers the actual public Alpha.277 release on a clean API 36 emulator.

<img src="docs/screenshots/android-preview-update-permission-fallback.png" alt="Update dialog offers Android install settings and Save verified APK to Downloads when permission has not been granted" width="300">

### Backup and restore (Android Preview)

Alpha.277 shows the category review before you select a destination. After the verified save, the completion screen and optional silent notification show the actual filename and provider. The following clean Android screenshots use Spanish and only synthetic practice data.

<img src="docs/screenshots/backup-categories-android-277.png" alt="Spanish backup category review with all portable data selected by default" width="300"> <img src="docs/screenshots/backup-completed-android-277.png" alt="Spanish backup completion screen shows the verified filename and Downloads provider" width="300">

<img src="docs/screenshots/backup-notification-android-277.png" alt="Silent Spanish backup completion notification contains the verified filename and Downloads provider when unlocked" width="300">

### Android TV candidate QA

These are unmodified 1920×1080 captures of the disposable Android TV API 36
debug candidate, not public store screenshots or a physical TV test. They show
the actual TV navigation surface, readable offline guide, and playback
transport; only synthetic test media was used. See the
[precise TV candidate evidence](docs/TV_COMPATIBILITY.md).

[TV Play layout and initial remote focus](docs/screenshots/android-tv-qa-play-1080p.png) ·
[TV guide scrolled with the remote](docs/screenshots/android-tv-qa-guide-1080p.png) ·
[No-system-picker explanation with focused Done button](docs/screenshots/android-tv-qa-picker-1080p.png) ·
[Paused remote seek](docs/screenshots/android-tv-qa-seek-1080p.png)

## Download

Start with the [official installation guide](https://ocfproject.org/native-apps/) for your device. For direct downloads, open [GitHub releases](https://github.com/ocfproject-org/ocf-app/releases) and choose a preview that lists your package under **Assets**. Not every preview includes every platform; the newest portable desktop package may not have a matching Setup, Android APK or Apple IPA. Choose the newest suitable release that actually lists the installer you need. Check its install notes and SHA-256 checksum. You don’t need Flutter or a compiler to run a downloaded build.

| Platform | How to install |
| --- | --- |
| [Android](https://ocfproject.org/native-apps/#android) | The signed **OCF Preview** APK requires Android 7 or later; choose the ARM64 APK for most physical phones or x64 for a compatible emulator/device. It installs separately from the [Google Play Closed Alpha](https://ocfproject.org/native-apps/#closed-alpha-on-google-play), which requires opting in with a tester account and is not a public production listing. An F-Droid listing is not yet available. |
| [Linux](https://ocfproject.org/native-apps/#linux) | DEB for Ubuntu or Pop!_OS 24.04, x86-64. Open it in your software installer, or run `sudo apt install ./<downloaded-file>.deb` from the download folder. |
| [Windows](https://ocfproject.org/native-apps/#windows) | Unsigned Setup EXE (when listed) or portable ZIP for Windows 11 x64. Setup installs for your Windows user and may show an unknown-publisher warning. Check the published SHA-256 before opening it. For the ZIP, extract the entire archive to a new folder and open `ocf_preview.exe` there. Keep the old copy and your app data until you’ve checked the update. There’s no Microsoft Store listing yet. |
| [iPhone and iPad](https://ocfproject.org/native-apps/#iphone-and-ipad) | Some releases include an ARM64 device IPA for iOS or iPadOS 15 or later. This is an advanced preview: it requires your own Apple development signing identity and separate install tooling. No one-tap Safari installation. Signed TestFlight delivery and public App Store submission are separate; do not treat a personal-signing IPA as a Store download. Physical-device installation hasn’t been verified. |
| [macOS](https://ocfproject.org/native-apps/#macos) | No public macOS installer or Mac App Store listing yet. |

In Setup builds that include the updater, use **Settings → About OCF → Check for Windows updates** when a newer Setup is published. Review its release notes and Windows warnings; OCF does not bypass security prompts. [Windows Setup update details](docs/milestones/WINDOWS_SETUP_UPDATES.md) · [See Settings in the older Windows test fixture](docs/screenshots/windows-setup-updates-settings.png).

**Android, Linux, and Windows:** Back up and verify your local data before switching install channels or signing identities. Don’t uninstall your current copy first.

In **Settings → App backup and restore**, tap **Prepare an app backup** to review the categories before any preparation starts. All portable data is selected by default; uncheck anything you do not want. Choose **Choose save location** before preparation. The suggested filename includes the local date and time. OCF prepares, saves, and verifies the copy at the chosen destination without opening another picker, then shows the saved name and location. Android shows the document provider if available rather than guessing a folder path; if notifications are already allowed, it also posts a silent completion notification. Tap it to reopen the verified filename and location, even after restarting OCF. Private lock-screen notifications hide the filename and provider. Denied or disabled notifications do not prevent saving the backup. OCF does not resume a save after its process is stopped. If a document provider leaves an empty or incomplete file, do not use it to restore. Saved sessions include the recordings they use when available. On the receiving device, use **Choose what to restore**, select the categories, and open the backup. Choose **All portable data** to keep My Morning pins and links from a full backup. If an older backup has your voice file but no pin, use **My Morning → Add a saved session** if the session is listed, or pick the recording in **Record affirmations** and save it with **Pin this track to My Morning** enabled. OCF keeps conflicting existing items and does not apply additions until you tap **Restore reviewed data**. On Android, you can opt in to a notification when the review is ready.

The **Appearance and Smart Play settings** category can include appearance, the welcome prompt, Smart Play defaults and choices for individual recordings, and compatible website preferences. It does not include app language, visualizer preferences, or system settings. Reminders and their custom bedtime sound are a separate category. In Android bedtime cues, Library accepts standalone ambience or complete recordings of 0.05–8 seconds and up to 2 MiB; Presets offers the bundled tones and Choose file accepts compatible short WAV, MP3, FLAC, M4A or OGG. An explicit selection creates a gentle normalized local cue copy without changing the Library source. Saving applies the cue; the backup carries the normalized copy rather than a source path. Apple/Linux custom file tones are not supported in the native reminder draft; Windows uses its system notification sound. Update the receiving app first if it does not recognize the Smart Play default.

Completed-listen counts start on in new local libraries. They count complete original recordings and stay on the device unless you export a backup. Turn them off in **Settings → Practice history**. Updating does not turn counts on for an existing library that had them off.

**iPhone and iPad:** This preview does not have portable OCF backup. To update in place, use the same Apple account, signing tool, and app identity. If the tool cannot update the existing app in place, stop rather than uninstalling or replacing it. Data retention across signing identities or distribution channels is unverified.

## Privacy and licenses

The app does not require an account or send diagnostic reports automatically. Diagnostics are off by default, including on upgrades without explicit prior consent. Enable them in Settings → App diagnostics, and disable them or clear saved events at any time. On Android 11 or later, a user-reviewed issue report can include up to three recent system-reported abnormal exits of OCF only since the latest explicit opt-in (reason, approximate age, and signal when applicable). It does not include raw traces or other apps; nothing is sent without the user choosing to share. Official catalog and audio downloads use the network; downloaded and imported audio can be played offline. The optional Visualizer fetches its verified preset catalog on first open if it is not already cached. Personal media and settings are kept on the device unless you export or share them.

<img src="docs/screenshots/android-diagnostics-optin.png" alt="Actual Android diagnostics page with Enable diagnostics switched off by default and Review issue report disabled" width="300"> <img src="docs/screenshots/android-diagnostic-exit-report.png" alt="Actual Android candidate report with system-reported abnormal exit reasons since explicit opt-in, without raw traces" width="300">

Diagnostics default-off and exit-reason review: actual API 36 disposable candidate. A controlled crash before opt-in was omitted, after opt-in a controlled crash was included, and disabling persisted across relaunch. A new opt-in did not expose earlier exits. Android reported an additional resource-limit exit while dismissing the controlled crash dialog. These screenshots demonstrate local review, not a physical-device crash diagnosis or a distributed release.

App source and original synthetic fixtures are Apache-2.0. See the [license](LICENSE) and [third-party notices](native/third_party/README.md). Official OCF audio is distributed separately under its own terms.

<details>
<summary><strong>Contributing and building from source</strong></summary>

### Start here

- Open an [issue](https://github.com/ocfproject-org/ocf-app/issues) for a bug or feature idea. For bugs, include your platform, app version, and what you did before the issue. Remove private data from attachments.
- New features need matching [app guide, README, and screenshot evidence](docs/FEATURE_COVERAGE.md) before merge.
- See the [milestone plan](docs/milestones/M1_PLAN.md), [acceptance checks](docs/milestones/M1_ACCEPTANCE.md), and [portable session format](docs/SESSION_PACKS.md).
- Translating? Start with [Help translate the app](localization/TRANSLATION_GUIDE.md) for a no-code correction form, copyable AI prompt, source file map and developer workflow. See the [technical contributor guide](localization/CONTRIBUTING.md) for worksheets and review. Keep existing English wording and behavior unchanged.
- Preparing ordinary Android or desktop release inputs? See the [source-local package capabilities and signing boundaries](docs/ORDINARY_RELEASE_CAPABILITIES.md).

### Set up and test

Use Flutter 3.50.1 (Dart 3.14.0). The checked-in lockfile pins Dart dependencies.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --concurrency=2
```

Run `tool/check-native.sh` for deterministic native audio checks. Its developer fixtures need FFmpeg. On Linux, the installed app also uses the distribution’s FFmpeg executables for selected M4A/OGG decoding, installed by the DEB dependency. Test the platform and interaction you changed as well as running the suite. See the [app test matrix](docs/APP_TEST_MATRIX.md) for feature coverage and installed checks.

### Linux

On Ubuntu/Pop!_OS 24.04 amd64, install Clang, a GNU C++ development toolchain, GTK 3 development headers, pkg-config, CMake, Ninja and FFmpeg (from the distribution package repository).

```sh
packaging/build-linux-preview.sh /tmp/ocf-preview_amd64.deb
```

### Android

Use JDK 21, Android SDK 36, NDK 27.1.12297006, and SDK CMake 3.22.1. Use a local preview signing identity, never a production key. The release configuration reads `test-identity.p12` and a password file named `secret` from a private `OCF_ANDROID_SIGNING_DIR`. Use alias `ocf-preview`, protect both files, and never commit or upload them. Keep the same identity for in-place preview upgrades.

```sh
flutter build apk --release --no-pub --split-per-abi --target-platform android-arm64
packaging/check-apk.sh build/app/outputs/flutter-apk/app-arm64-v8a-release.apk \
  "$ANDROID_HOME/build-tools/36.0.0" EXPECTED_CERT_SHA256
```

### Windows

Build on Windows 11 x64 with Visual Studio’s Desktop development with C++ workload and Windows SDK. Check the toolchain with `flutter doctor -v`, then run:

```powershell
.\packaging\build-windows-preview.ps1 -SmokeLaunch -SmokeNativeAudio
```

The portable ZIP needs the [Microsoft Visual C++ x64 runtime](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist). Keep the executable, DLLs, and data folder together.

### Apple

See the [Apple build and TestFlight guide](docs/milestones/APPLE_TESTFLIGHT.md) for unsigned macOS and iPhone builds, Simulator checks, and signing requirements. Building and Simulator testing do not provision an iPhone or publish an app. Source-only work and evidence for scoped Apple file transfer, recording, privacy, backup and export parity are tracked in the [Apple native parity rehearsals](docs/milestones/APPLE_NATIVE_PARITY.md); these drafts are not a published Apple distribution.

</details>

Optional field-recording backgrounds are available in Quick Play, custom
mixes and timelines alongside the original synthesized rain and ocean.
See [field recording credits](assets/ambience/FIELD_RECORDINGS.md) and
[provenance](assets/ambience/field-recordings.json); credits are also in
Settings → Open-source licenses.
