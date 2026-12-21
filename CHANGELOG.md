# OCF app changelog

This changelog lists user-facing changes in the native OCF app. **Private
preview** means a home-network build, not Google Play or F-Droid publication.
Phone-specific verification is called out when it is still pending.

## Unreleased

- App backups ask where to save before preparing the archive, then save automatically and show the verified filename and destination. Android posts a silent completion notification when already allowed.

## 0.1.0-alpha.139 — public prerelease
Test release.

New features

- Function chains show learned steps when expanded and a learned icon once all required steps are known.

Fixes

- Official recording lists explain the learned and favorite symbols and show which functions are favorites.
- On Android, whole-edition downloads can keep running when you switch apps. If interrupted, Resume keeps completed recordings and requests only missing bytes of a partial recording when supported by the server.
- Resume remembers the interrupted edition, audio format and Smart Play choice after reopening OCF. It checks your connection again without carrying forward permission to use mobile data.
- Whole-edition downloads keep progress and Pause visible while the options scroll. If a connection is metered and mobile data is not allowed, the reason is highlighted beside Download.

## 0.1.0-alpha.135 — public prerelease
Test release.

Fixes

- Function details show Play and Keep offline, both using the audio format selected in Settings. Removed alternate-format buttons and duplicate download text; existing downloads are kept.
- Recording details now lead with the cue, purpose, and playback, show short documented instructions and recommended first functions without digging, and move file information into More recording details.

## 0.1.0-alpha.133 — public prerelease
Test release.

New features

- When recording affirmations, read your saved My Morning lines in order, enter your own script, or record without one. With a script, the reading text scrolls while recording controls stay visible.

Fixes

- The in-app changelog shows the installed version and restores missing entries from earlier OCF previews.
- Official recording cards show their cues and a short description at a glance. The detail page keeps cues and purpose visible and groups recording metadata and release notes under More recording details.
- Find and play named timelines and mixes in Create → Saved sessions without pinning them in My Morning.
- Stereo check now matches the other Settings menu buttons. Its Left and Right tests work the same way.

## 0.1.0-alpha.128 — private preview

- Find and play named timelines and mixes in Create → Saved sessions without pinning them in My Morning. The timeline save confirmation also links there.

## 0.1.0-alpha.127 — private preview

- When recording an affirmation track, read your ordered My Morning affirmations, enter your own script, or record without one. The script scrolls while recording controls stay visible.

## 0.1.0-alpha.126 — private preview

- Settings → App language can follow your device or use English. Spanish and Brazilian Portuguese are not selectable in this build. Create uses the standard Personal Function flow without the Nutricia test shortcut.

## 0.1.0-alpha.121 — GitHub Linux prerelease

- A downloadable Linux x86-64 Debian package is available on GitHub Releases with a SHA-256 checksum. This release did not include public Windows, Android or Apple installers.

## 0.1.0-alpha.120 — private preview

- Desktop download progress and Cancel stay directly under Play and Keep, even when the rest of the recording detail page scrolls.

## 0.1.0-alpha.119 — private preview

- Refines the stereo check into a compact Left/Right row with matching buttons and narrower help text.

## 0.1.0-alpha.118 — private preview

- Desktop preview of the side-by-side stereo-check controls.

## 0.1.0-alpha.117 — private preview · 2026-12-09

- **See downloads without scrolling.** Download progress, cancellation and
  final status stay under the heading while browsing an official recording.
- **Stereo check is easier to hear.** Left and Right sit side by side; each
  still plays only in the matching channel. OCF respects mute and caps both
  test tones at a modest level.

## 0.1.0-alpha.116 — private preview · 2026-12-09

- **Play finished recordings at the intended level.** Official originals,
  imported audio and finished Smart Play now follow OCF volume directly,
  with no second reduction for mix headroom. At 100% there is no app gain
  or attenuation. Custom mixing and test-tone headroom are unchanged.
  Start with low device volume on first playback; recordings can be louder
  than before at the same OCF setting.

- **Choose whether to include Smart Play in an offline edition.** The
  checkbox is off to start. Originals and transcripts stay downloadable
  and copyable; adding Smart Play later reuses your verified FLACs.

- **Download a smaller FLAC edition.** The complete 0.3.0 pack is 4.71 GiB
  with Smart Play and transcripts. Smart Play reuses verified identical
  FLAC originals instead of downloading them twice. Existing packs are
  left in place. MP3 downloads still exclude FLAC Smart Play.

## 0.1.0-alpha.115 — private preview

- Adds a Safe Graphics option for the Linux first-click freeze and local stall diagnostics. Logs are not sent automatically.

## 0.1.0-alpha.113 — private preview

- Smart Play is optional when downloading a whole offline edition. Leave it unchecked for just the originals and transcripts, or add it later without redownloading verified FLAC originals.

## 0.1.0-alpha.112 — private preview

- Whole-edition FLAC downloads reuse identical originals for Smart Play instead of storing them twice. The 0.3.0 FLAC package with Smart Play and transcripts is about 4.71 GiB.

## 0.1.0-alpha.111 — private preview

- The whole-edition download chooser distinguishes the size and contents of MP3 and FLAC packs. MP3 packs do not include the FLAC Smart Play files.

## 0.1.0-alpha.110 — private preview

- Private test of the Spanish text-to-personal-recording flow for Nutricia. Not an app-wide Spanish language release.

## 0.1.0-alpha.109 — private preview

- Opt-in Spanish function text preview for testing. English remains the app default.

## 0.1.0-alpha.108 — private preview

- Continues the localization refactor while keeping the visible app English-only.

## 0.1.0-alpha.102 — private preview

- Reworks how app strings are handled behind the scenes, keeping the existing English wording and behavior.

## 0.1.0-alpha.101 — private preview · 2026-12-06

- **Corrected the Nutricia cue in Weight management.** The stack shows
  Plus Food Less and opens that mode first. The standalone guide still
  lists both Nutricia modes.

## 0.1.0-alpha.100 — private preview · 2026-12-06

- **Choose FLAC or MP3 for official originals.** Settings → Official
  recording format starts with FLAC. Play and Keep offline follow the
  preference. Copy recording to a folder starts with the same choice,
  but you can select a different published format for just that copy.
  Existing MP3s stay available. Whole-edition packs still use MP3.
- **Show setup tips until they’re useful.** After both channels have
  been tried, or you hide the tip, Play stops prompting for the stereo
  check. Find it anytime in Settings or Help. If Preparation Learning
  is already marked learned, the preparation note starts collapsed
  and can still be opened.

## 0.1.0-alpha.99 — private preview · 2026-12-06

- **Download a whole recording edition.** In Browse official recordings,
  choose Download a whole edition. One download keeps the original MP3s,
  matching published transcripts, and Smart Play where it is supported.
  Pause and resume, or choose a folder to copy the verified MP3s to.
- **Review a private diagnostic report.** Settings → About OCF → App
  diagnostics shows recent app events. Review the exact report before
  copying it, opening an email/GitHub issue, or using Android Share.
  What you were trying to do, device model, and screenshots are optional.
  Nothing is uploaded or filed automatically.

## 0.1.0-alpha.98 — private preview · 2026-12-06

- **Read app release notes from Settings → About OCF.** App changelog is
  beside the version, works offline, and shows earlier versions too.
- **Copy a saved official MP3 to a folder.** Open a recording that is
  already saved offline and choose Copy MP3 to a folder. Take the verified
  MP3 to another player or device without changing OCF's offline copy.
- **More help when you open a function.** See how to use it, relevant prior
  or related functions, optional chains, source history, recording edition
  notes, and the matching transcript where one is published.
- Fixed a browse/detail restoration error that could leave the function
  title visible above a blank body after returning to a recording.

## 0.1.0-alpha.97 — private preview · 2026-12-06

- **Optional adjustments for guided recordings.** After recording, open
  Optional voice adjustments to reduce low rumble or even out take volume.
  Try them separately or together, or leave both off.
- Hear the adjusted version before accepting it. The original is also
  kept in Library. Other sessions and takes are unchanged. Rumble reduction
  is not a filter for background voices or all kinds of noise.

## 0.1.0-alpha.96 — private preview · 2026-12-06

- **Record reusable voice prompts before building a function.** Open
  Create → Set up shared voice to see what is ready, record the next
  missing standard prompt, or choose one. Done for now leaves accepted
  takes ready to reuse and does not change existing timelines.
- Uses the existing guided recorder and keeps recording and audition
  local. A synthetic take was verified across two functions on Linux;
  physical Android recording remains to test.

## 0.1.0-alpha.95 — private preview · 2026-12-06

- **Hear bedtime tones as you choose them.** The Soft chime and Soft bell
  options play their samples even when bedtime cues are off. Preview tone
  replays the selection without scheduling anything.
- Samples use normal Android media volume and output; scheduled cues
  still use the notification channel and its settings. If media audio is
  muted, the chooser tells you. Physical phone audibility remains to test.


## 0.1.0-alpha.94 — private preview · 2026-12-06

- **Finish an official listen to mark its edition learned.** Original
  recordings and Smart Play both use the verified whole-track finish.
  Marking stays local and works with optional listen counts off.
- Starting, stopping early, or skipping unheard audio does not count.
  The exact edition updates immediately; manual mark and unmark remain.


## 0.1.0-alpha.93 — private preview · 2026-12-06

- **Combine daytime reality checks in one reminder.** Show every selected
  check or shuffle two or three distinct choices for each notification.
  One-check settings still work and reminder timing is unchanged.
- **Write your own check.** Add a name and instruction, then select it
  alongside built-ins. Android gets a generic title when private details
  are hidden on the lock screen. Custom wording stays on-device.
- The offline practice guide explains the new controls. Bedtime cues and
  one-time dream tones are unchanged. Actual notification delivery and
  lock-screen rendering still need physical Android testing.

## 0.1.0-alpha.92 — private preview · 2026-12-06

- **Set optional bedtime cues on Android.** Choose a quiet tone, overnight
  window, interval, and nightly maximum, and optionally pair it with a
  reality check such as Personal totem. The feature starts off and does
  not use health data or detect sleep.

- Cross-midnight scheduling and caps passed automated checks. Overnight
  notifications and audio still need physical Android testing.

## 0.1.0-alpha.91 — private preview · 2026-12-06

- **More reality checks and ways to remember them.** The picker adds finger
  through palm, finger stretch, nose pinch, clock, math, reflection and mental
  floating checks. The practice page and offline guide explain using odd
  moments, roof cues and recurring nightmares as prompts.

- Retains the previous reminder timing, with the new chosen instruction
  in Android. Actual phone notification delivery still needs testing.

## 0.1.0-alpha.90 — private preview · 2026-12-06

- **Choose what a reality-check reminder asks you to do.** Play → Reality
  checks opens practice cards. On Android, pick a check type and preview
  its notification before saving your schedule. Other reminder types are
  unchanged.

- **Open the right offline help from the screen you’re using.** The help
  icon opens practical steps for playback, Smart Play, Library, trim,
  custom sessions, recording, practice, reminders, and backups. Back returns
  to the same screen without changing settings or starting playback.


- **Join the official OCF Discord.** Settings → About OCF and the
  contribution page offer the official invite, with an offline copy option.

- **Get an optional Android alert when a backup is ready to review.**
  Turn it on before opening the backup. Tapping the alert opens the
  review, not the restore action. If Android stops preparation before
  it finishes, reopen the original file to retry.

- **Find the app source and contribution links.** Settings → About OCF
  includes links to the public repository and issue tracker. Open a
  link in your browser or copy it to share later.

- **Official sound beds for custom sessions.** Choose narration-free
  Farfield Focus beds in an editable personal template or a timeline block.
  A verified download stays in Library for offline use; local imports
  still work. Longer blocks can loop the stereo bed without new downloads.

- **Reorder My Morning with visible arrows.** Move cues and affirmations
  up or down directly on each row.
- **Pinch and pan to trim audio.** Zoom around your fingers on the
  waveform or spectrogram and drag the visible region without moving
  the cut markers or playhead. Zoom buttons still work.

- **Arrange morning affirmations.** Add personal or library lines from
  Edit morning routine, move them into order, and remove a line without
  deleting or unfavoriting it. Native app backups keep the chosen order.

- **Read saved affirmations in My Morning.** Favorites from your website
  backup, including custom lines, appear next to your morning cues and saved
  audio. Favorite a line in Affirmations to add it without importing again.

- **Return to an Android backup review.** After the app finishes checking
  a backup, it keeps the review in private storage. Open Settings →
  App backup and restore to recheck it after reopening the app.
  Nothing is restored until you choose **Restore reviewed data**.

- Offline navigation and the Reality checks practice page passed on Linux.
  Android package checks passed; actual notification delivery is still
  awaiting a phone test.

## 0.1.0-alpha.89 — private preview · 2026-12-06

- **Check your headphones before listening.** Play → Check left and right
  audio, Settings → Stereo check, and the in-app first-listen guide open
  the offline left and right tone buttons. Nothing plays until you tap.

- Measured separate left/right output on the packaged Linux app. Android
  package checks passed; this preview is not a Google Play release.

## 0.1.0-alpha.88 — private preview · 2026-12-06

- **Listening help now starts with the app.** Find the native Smart Play
  controls, offline listening and custom session steps without opening a
  browser. Website Smart Play is a separate reference.

- Verified native Smart Play help search and actual Browse navigation on the
  installed Linux package. Android package checks passed; no Play upload.

## 0.1.0-alpha.87 — private preview · 2026-12-06

- **Find website Smart Play help offline.** Settings → Listening help explains
  the website’s guidance choices, why options differ, and how to return to
  the original recording. The guide labels those controls as website-only.

- Verified offline help search and navigation on the exact Linux preview.
  Android package checks passed; no phone test or Google Play upload.

## 0.1.0-alpha.86 — private preview · 2026-12-06

- **Read and search listening help offline.** Settings → Listening help
  includes Start Here, How OCF Works, and the Glossary and FAQ from the
  public website, with the original source links. Screen readers can
  identify both Back controls, and returning to search keeps the query.

- The offline guide flow and stereo playback were checked on the exact
  Linux preview. Android package checks passed; this build has not been
  tested on a phone or uploaded to Google Play.

## 0.1.0-alpha.77 — private preview · 2026-12-05

- **Open audio to trim on Android.** Fixed a file-picker path mismatch
  that could return to Library without opening the trim editor. A failed
  open now shows a message without scrolling to the end of Library.

## 0.1.0-alpha.76 — private preview · 2026-12-05

- **Choose both OCF and Original Human Plus cues in My Morning.** Search
  the same public guide choices as the website offline, while keeping
  their sources and wording separate.

## 0.1.0-alpha.75 — private preview · 2026-12-05

- **Edit imported practice items in the app.** Reorder or remove morning
  cues, add or edit personal cues, and make an editable copy of published
  affirmations. Imported personal affirmations are editable under My
  affirmations; favorites can be added or removed locally.

## 0.1.0-alpha.74 — prepared Android bundle · 2026-12-05

- **Read the Android privacy policy offline.** Open Settings → About OCF
  to see what the app keeps on your device and when it connects online.
- Android app-private data is explicitly excluded from automatic backups
  and setup transfers. In-app, user-chosen backups still work.

## 0.1.0-alpha.73 — private preview · 2026-12-05

- **Record an affirmation track.** Record your own words or choose an
  existing affirmation recording, optionally add a local background bed,
  then set levels, preview, and save a named session. If you start from a
  personal affirmation, its wording can stay on screen as a reading prompt.
- **Pin only what you choose in My Morning.** Add particular recorded
  affirmation tracks, saved mixes, or custom timelines. Tap one to play
  it in the regular player. Removing a shortcut leaves its saved session
  and recordings intact. Nothing is auto-pinned or played in sequence.
- Named saves leave the current mixer or timeline draft alone. Native
  app backup preserves the selected pins and local audio references.

## 0.1.0-alpha.72 — private preview · 2026-12-05

- **Filter and sort affirmations.** Choose a category and sort by category,
  A–Z, Z–A or the recommended order. Search and the Favorites and My
  affirmations views work with those choices.
- **Write your own affirmations.** In Play → Affirmations, add a personal
  line and choose its category. Use its menu to edit or explicitly delete
  it. New lines use the same local library and app backup as imported ones.
- Recorded tracks and selected My Morning playback shortcuts are separate
  follow-ups and are not included in this preview.

## 0.1.0-alpha.71 — private preview · 2026-12-05

- **Affirmations and My Morning in Play.** Read the offline affirmation
  collection, search it, and view imported favorites and your own lines.
  My Morning shows the cues from your website backup in their saved order.
- **Optional practice reminders on Android.** Set separate daily times
  for Affirmations and My Morning, or choose hourly or random reality
  checks inside your daytime window. A late reality check does not fire
  after the window closes. Notification taps are designed to open the
  matching app page, not start a session.
- **One-time dream tone.** Choose a date, time and sound (device tone,
  Soft chime or Soft bell). The notification does not loop or need to
  be dismissed to stop its sound. Android sound and notification
  settings still apply. The app doesn't access sleep data.
- The exact Linux preview was tested with a browser backup and offline
  playback. Both Android packages include the two custom sounds; phone
  notification taps, locked-screen sound and alarm timing still need testing.

## 0.1.0-alpha.70 — private preview · 2026-12-05

- **Import a whole OCF website backup at once.** Settings → Import website
  backup accepts the combined site/audio, Smart Play and saved-items file,
  as well as older one-section files. Preview what will be added before
  confirming. Importing again does not duplicate entries or automatically
  change native playback settings.
- Exact Linux file-picker and repeat-import tests passed; the Android
  picker still needs a phone check.

## 0.1.0-alpha.69 — private preview · 2026-12-05

- **Surprise me** in Browse Official opens a session from the results
  matching your search and filters. It does not start audio.
- A separate, signed Google Play Closed Alpha bundle was prepared. It
  is not evidence of a Play upload, review or rollout.

## 0.1.0-alpha.68 — private preview · 2026-12-05

- If the app cannot safely complete recovery from an interrupted backup
  restore, it explains how to protect the backup and existing files
  instead of showing only a generic storage error. It does not offer a reset.

## 0.1.0-alpha.67 — private preview · 2026-12-05

- **App backup and restore** in Settings saves an external backup file
  and previews its contents before restore. It can carry saved sessions
  and reusable recordings without requiring cloud storage. Conflicting
  existing files are kept. Official audio downloads and temporary caches
  are not included.
- Linux export, cancellation, restore and repeat-import were verified.
  Android file providers and cross-package migration remain unverified.
  Don't uninstall the preview to test migration without an external backup
  you have checked.

## 0.1.0-alpha.66 — private preview · 2026-12-05

- Browse Official filters by **Learned, Not learned, To do and Favorites**.
  Learn marks apply to a specific recording edition; they don't mark a
  newer recording as already learned.
- **Count completed listens** is optional and device-local. It counts
  completed original recordings, not a seek to the end or an early stop.

## 0.1.0-alpha.65 — private preview · 2026-12-04

- Setting OCF volume to 0% now mutes both channels without changing
  the phone's media volume. Turning it back up keeps the same track.
