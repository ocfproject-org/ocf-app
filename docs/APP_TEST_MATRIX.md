# App UI and platform test matrix

This is the regression map for maintainers. The [installed acceptance record](milestones/M1_ACCEPTANCE.md) is evidence for the particular builds listed there, not a pass badge for every release. A unit test, a successful compile, a simulated device, and a physical device are four different claims.

## Feature paths

| Feature | Existing shared checks (examples in `test/`) | Installed coverage to maintain or add |
| --- | --- | --- |
| First launch, navigation, Settings, Help, diagnostics | `welcome_test.dart`, `adaptive_shell_test.dart`, `app_context_help_test.dart`, `diagnostics_test.dart` | Cold start; back/escape, resizing, keyboard and screen reader. Verify diagnostics off after fresh install and upgrade, enable explicitly, restart, disable, clear, and review sanitized post-consent event/exit data only; cancel without sending. |
| Startup and save feedback in English, Spanish and Brazilian Portuguese | `app_shell_localized_feedback_test.dart`, `welcome_test.dart`, `desktop_data_root_test.dart` | Inject startup failures and a failed dismissal; check locale switch, literal data paths, save retry, and learned-progress storage failure routing. |
| Localized working mix, Quick Tour and About | `working_mix_feedback_localizations_test.dart`, `welcome_test.dart`, `about_test.dart` | Retain errors while switching app languages, inspect all Quick Tour sections and completion, and copy exact build details in English, Spanish and Brazilian Portuguese. |
| Browse, cue, guide, function stacks and learning | `official_browse_accessibility_test.dart`, `official_cue_contrast_test.dart`, `personal_learning_clear_ui_test.dart` | Search by cue, finish a saved Personal Function, see the canonical function’s learned badge, verify official playback history stays distinct. Check partial and complete stack progress. |
| Player, Smart Play, stereo, timers and audio quality | `now_playing_accessibility_test.dart`, `smart_offline_test.dart`, `stereo_check_test.dart`, native mixer/clock fixtures | Start, pause, seek, finish, interrupt and restore; check channel isolation and route effects on real hardware. |
| Official audio, edition download and export | `official_download_progress_test.dart`, `offline_edition_page_test.dart`, `offline_edition_reopen_test.dart`, `official_audio_export_test.dart` | Tablet and short window: progress stays visible; background/interruption, resume, no duplicate bytes; replay and customize with the network off. |
| Android playback interruptions | Native track test verifies focus recovery, including explicit pause and stop. | While playing with the screen locked, take and release transient Android audio focus, then confirm the same track advances from its paused position. Repeat with Call Screen and Do Not Disturb on a real Pixel; verify an ordinary duckable notification leaves playback running, and headset removal, permanent focus loss and timer expiry do not restart playback. |
| iPhone/iPad playback interruptions | Shared native playback recovery test; unsigned iPhone and Simulator compile. | Lock screen during playback; test incoming banner (unanswered), answered and full-screen calls, Focus on/off, and headset loss. An interruption may resume only after Apple recommends it and the original session is still eligible. |
| Android download notification ownership | `tool/check-android-download-leases.sh` (JDK and Kotlin CLI), `official_focus_beds_test.dart`, `official_save_download_test.dart`, `offline_edition_page_test.dart` | Start a Focus bed and a whole edition or individual save; press Home, verify each named progress line, cancel one, and check that the other keeps progressing. While active, switch English → Spanish → Brazilian Portuguese → English and verify the existing notification token, titles, status, percentage, and queue survive without restarting transfers. Repeat with notifications disabled to distinguish Android permission from transfer ownership. |
| Android native notification language | `packaging/tests/test_android_notification_locale_stage.py`; ordinary Android locale receipt/compiled resource inventory; [installed test scope](android-notification-locale-staging.md) | Play-format Alpha.274 synthetic splits on English Android verified Spanish and Brazilian Portuguese daily affirmation reminders after ordinary background process death, permission denial/retry and stable notification channel identity. Signed Preview Alpha.277 verified Spanish backup-completion wording. Keep inverse app/device language mismatch, mute/user-locked channel preservation, playback and backup wording, public/private reality-check notifications, English override and signed current Preview/Play runtime coverage separate; physical phone and Store acceptance remain separate. |
| Audio gain staging | `native/tests/mixer_test.cpp`; `native/tests/recording_gain_test.py` through the marked hosted DEB fixture | Compare decoded stereo peaks from an actual isolated Pulse sink and exported FLAC at 100% master: direct/Quick Play single-source unity; quieter layer/master settings retained; combined sources and overlapping timelines share a fixed safe gain budget. Verify physical Android, Apple, Linux and Windows system mixer/route separately. |
| Timeline bed transitions | `timeline_bed_transition_ui_test.dart`, `timeline_bed_transition_test.dart`, `timeline_join_duration_test.cpp` | Choose Auto/custom in the real editor; save, reopen, and verify the exact transition in playback, FLAC export, and a portable backup on the tested target. |
| Timeline end fade and bed duration, community backgrounds | `timeline_end_fade_test.dart`, `timeline_end_fade_ui_test.dart`, `sweeping_pink_noise_test.dart`, native v7 PCM and independent decoded FLAC fixtures | Verify the actual optional fade and new loop default, old loop choices and duration guidance; combine fade/sweeping pink/stereo field rain and ocean/mono sea across v11–13, pause/resume, save/reopen and portable restore. Check localized controls and Settings → Open-source licenses on the actual package. |
| Main Play favorites | `play_favorites_test.dart`, `play_favorites_native_route_test.dart` via isolated paced-null native route | Open official and saved timeline details with no autoplay or working draft mutation; rename/delete/import, save/reopen and selective backups preserve stable references. First-visit Quick Tour remains tappable at the compact and wide layouts. |
| Linked timeline definitions, placements and joins | `timeline_reusable_blocks_test.dart`, `timeline_linked_editor_test.dart`, `timeline_linked_native_test.dart`, `timeline_placement_join_test.cpp`, `timeline_placement_flac_test.py` | Convert only explicitly, edit shared content, independent lengths, reorder/cancel, clone, save/reopen and portable import; compare exact v8 stereo PCM and decoded export. Verify installed compact layouts, localized copy, physical route and exported audio on every target. |
| Create, recording, timelines and saved sessions | `personal_recording_ui_test.dart`, `timeline_page_test.dart`, `saved_bed_replacement_page_test.dart`, `working_timeline_reset_widget_test.dart` | Deny and grant microphone access; record, save, reopen, replace all matching uses, copy or delete with correct references. |
| Imports, backups, local storage and upgrades | `native_backup_page_test.dart`, `native_backup_selective_restore_test.dart`, `recording_removal_test.dart`, `storage_page_test.dart` | Choose categories before preparing; verify settings coverage, progress, and cancellation. Save with the OS picker; import selected data, reopen, compare retained recording hashes and verify a full restore can play the same My Morning pin; upgrade without losing data. |
| My Morning, affirmations and reminders | `morning_audio_ui_test.dart`, `practice_custom_affirmations_test.dart`, `practice_followthrough_locale_test.dart`, `morning_locale_presentation_test.dart`, `reminder_settings_page_test.dart`, `reminder_backup_test.dart` | Record from a chosen script; reorder after reopen; verify an enabled reminder fires and disabled reminders stay off. |
| Reality checks, sleep cues and journals where shipped | `custom_reality_check_test.dart`, `reminder_schedule_test.dart`, `practice_followthrough_locale_test.dart`; journal coverage to inventory separately | Preview custom and built-in tones, check lock-screen privacy, and exercise journal creation/edit/restore where available. Do not count unshipped features as passing. |
| Locale and accessibility | `app_localization_test.dart`, `official_browse_locales_test.dart`, `long_screen_layout_test.dart` | Follow OS locale, override then restart; check large text, small screens, landscape and translated assets offline without changing English. |
| Ordinary Android provisional locale package | `regular_locale_admission_test.dart`, `packaging/tests/test_android_regular_locale_payload.py`, `packaging/tests/test_android_regular_locale_runtime_pins.py`, `listening_help_test.dart` | Verify the exact Preview and Play identities and full language package; reject partial or corrupt packages. Test language choices, Preparation Learning and guides, My Morning official/historical/personal rows, affirmations and a localized Personal Function recording offline; export and restore a synthetic session and pin. Capture both themes for all three languages on the actual Android candidate. |
| Provisional translation feedback | `translation_report_test.dart`, `regular_locale_admission_test.dart` | General Guide index and Help directory, individual guide, script and Help article use stable public references only. English, unadmitted and mismatched locales expose no correction action; rejected Help reference data hides the directory action. Email, Discord and clipboard open only on explicit taps. |
| Install, version and updates | `direct_release_selection_test.dart`, `about_test.dart`, packaging contracts | Verify exact release identity and signer, launch installer output, check in-place upgrade and changelog, distinguish direct and store channels. |
| GitHub Android Preview update help | `direct_update_settings_test.dart`, `direct_update_foreground_test.dart`, `app_context_help_test.dart` | Clean profile: both options off; verify manual check, exact-version notes and release-history links. Confirm that the CTA opens GitHub and that Play installs do not show Preview controls. |

Use generated catalog inputs to check all stable function IDs, cue mappings and available assets in one pass. Use representative UI journeys for different function shapes (single cue, multi-cue, a shared preparation, a stack and a Personal Function) rather than launching the same screen for every ID.

## Native gates

| Target | Covered baseline | Remaining acceptance to automate/retain |
| --- | --- | --- |
| Android (phone/tablet) | Alpha.214 offline emulator in-place upgrade and launch; native input/package checks | ARM64 phone and tablet layouts, lifecycle/background downloads, picker permissions/low-space, notification privacy/timing and hardware audio. |
| iPhone/iPad | Hosted device and Simulator compile, separate exact-tag IPA package | Run real installed Simulator lifecycle/play/save/reopen flow; physical iPhone capture, audio route, personal-signing install, verified upgrade. |
| Linux | Verified DEB identity, launcher and release-package smoke | Installed short-window and keyboard interaction, audio route changes, offline export/restore, launch after upgrade. |
| Windows | Verified ZIP, hosted software native-audio probe | Actual packaged app at short window/200% scale, file picker, audio device selection, portable data retention and upgrade. |
| macOS | Hosted unsigned build | Installed runtime smoke, large text/VoiceOver, sandbox picker and capture/playback. Direct release signing/notarization is a separate gate. |

Run the shared PR suite with synthetic media, a temporary storage root, and no live service dependency. Test visible controls and persisted outcomes. Prefer fake time, one real widget tree per journey, bounded polling for actual asynchronous work, and short local audio fixtures. Keep release-specific installed tests separate; reuse package outputs rather than rebuilding them per scenario. Use physical runs for hardware, system UI and signing behaviors a simulator cannot establish. Never loosen release or data-preservation gates to make a check faster.

Record total wall time, the slowest test groups and opt-in skips before setting runner budgets. For app performance, measure cold/warm launch and long-list scrolling on the same target and build mode, plus first audio, export/restore memory, and resumed bytes. Keep repeatable structural checks on PRs; compare timing and memory to same-runner baselines in the longer lane rather than imposing timing cutoffs on noisy shared runners.

### Quick Play help and feature evidence

`official_focus_beds_test.dart` verifies that Back, search and checksum-verified saved presets stay usable during a background download, that completion follows navigation without a duplicate inline success message, and that a cache hit does not advertise a new download. `official_save_download_test.dart` checks the same completion rule for individual Keep Offline and preserves the cleanup interlock. The existing Quick Play screenshot still shows the unchanged setup controls; installed notification and concurrent-playback checks remain part of the platform runs.

The offline guide is available from **Play → Quick Play → Help** and from **Settings → Listening help**. The branch check verifies opening help from an active setup, its bundled screenshot and return without changing the timer. See [feature documentation coverage](FEATURE_COVERAGE.md) for the README and screenshot checks.

### Eyes Open preset download

On builds with Original presets enabled, consent and start a first download, then leave the gallery or close Eyes Open while audio continues. Expect one silent in-app ready notice only when the verified pack is usable. Confirm neither leaving nor completion starts the visuals, and that reopening uses the cached pack without another download or notice. Decline before fetching and keep ordinary playback available; failed or invalid pack status must not produce a ready notice. Run the focused gallery and viewer widget tests with Original presets enabled and disabled; native acceptance remains platform-specific.

### Visualizer source clocks during mixed playback

In an ordinary marked Android or Linux Preview, start Quick Play in **Until stopped** mode (no seekable track/timeline clock). Select Independent signal and Smooth flow. Verify the independent control samples and actual smooth-flow frames change while playing, freeze when playback or visuals pause, and resume without jumping through the paused interval. Switch to a manually selected Focus reference, measured stereo and Audio; audio transport, volume, preset and timer remain unchanged. A layered stereo bed can legitimately produce multiple measurement candidates; never drive measured visual control from an arbitrary pair. Check fullscreen and offline preset navigation. `labs_projectm_viewer_test.dart` includes an untimed mixed playback regression in both marked and unmarked widget runs. Actual installed rendering must also be checked.

### Quick Play queued Focus presets

While preset A downloads, play a cached preset without interrupting A. Queue a missing preset twice and confirm it appears once by name, then starts after A finishes or is canceled. Cancel affects the current transfer only; completed presets and partial bytes are preserved. Verify the remaining preset starts once, completion never changes the playback selection, and reopening Quick Play shows the same active queue.

### Playback locale paths

`playback_locale_surfaces_test.dart` opens the real Smart Play menu, reloads
after a failed catalog request, saves and reopens an app default, uses the
Quick Play time dialog and preset search, and opens Now Playing details in
Spanish and Brazilian Portuguese. It also checks every control and option
identity from the currently published Smart Play registry profile. Existing
English controls and canonical recording/preset IDs remain unchanged.
Installed notification, hardware playback and current signed Preview
acceptance still require platform runs; widget success does not replace them.


`local_playback_locales_test.dart` opens the same setup from a retained WAV
in Library and the Create menu at 200% text in English, Spanish, and
Brazilian Portuguese. It verifies timer and noise menus, the stored timer
choice across entry points, the app-only volume help, and localized slider
semantics. This suite uses the native engine without starting audio.

### Practice locale boundaries

The three-language `practice_followthrough_locale_test.dart` covers the Reality Check route and all three expanded guide tips, stable category labels/filter/editor state, stale My Morning save errors, exact selected recording script, and the partial-success message for a saved track with failed pinning. Unknown category labels, personal text and stored IDs stay unchanged. An installed microphone, picker and persistent pin/restore pass remains a separate gate.


### Source and regression reconciliation

These scopes were identified from historical development drafts. Widget
coverage is distinguished from installed-device acceptance. Keep the newer
implementation and existing English wording, and port only the unique
remaining behavior or regression before retiring a source draft:

- [#273](https://github.com/ocfproject-org/ocf-app/pull/273): the current localized synthesized Timeline default and one-time named save are covered. Retain the unique integrated Saved Sessions journey: select a different language, reopen/edit the saved item, migrate its pin to the new recipe ID, delete it, and verify the unrelated working draft and original audio bytes are unchanged.
- [#293](https://github.com/ocfproject-org/ocf-app/pull/293): represented by merged [#402](https://github.com/ocfproject-org/ocf-app/pull/402) and closed. All nine canonical EN/ES/PT-BR working-mix feedback values are preserved; the real widget test checks timing-error nonmutation, successful spoken ID/offset persistence, write-obstruction privacy/cleanup and live locale changes.
- [#275](https://github.com/ocfproject-org/ocf-app/pull/275) and [#278](https://github.com/ocfproject-org/ocf-app/pull/278): represented and closed. The [merged widget regression](https://github.com/ocfproject-org/ocf-app/actions/runs/51457742199/job/159014958390) verified one editable Listening Help search label, focus, typing and clearing in English, Spanish and Brazilian Portuguese, plus reference navigation. Physical TalkBack acceptance remains separate.
- [#192](https://github.com/ocfproject-org/ocf-app/pull/192) and [#193](https://github.com/ocfproject-org/ocf-app/pull/193): retain active Android download-progress notification language refresh for Quick Play presets, individual recording Keep offline and whole editions. This is not playback or reminder notification localization. A change of app language while a download is running (including after Back) must update title/status/progress on the existing foreground token, not start another transfer; late or cancelled events must not overwrite current state. Separate native notification resource admission and actual device checks still apply.
