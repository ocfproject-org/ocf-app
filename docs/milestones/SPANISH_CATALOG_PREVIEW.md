# Internal Spanish catalog preview

This draft is based on public app Alpha.120 and Spanish ARB commit
`3002bd0b41eb5e68e5dd6496278b6c4a414dcf1d`. All 59 function guides and
235 prompts for 59 native self-record plans were generated from public core
`6c2be67e432879f3f938bc261a6e2c207c749a3d`, which includes the draft-only
title fix atop `7c10a79af6fa6205589ae9e857066b062ebfb315`.

- For a later internal build, set `OCF_SPANISH_CATALOG_PREVIEW=true` and
  `OCF_PROVISIONAL_TEXT_PREVIEW=true` to open **Español · borrador** from
  official function guides. To use the existing local recorder under Create,
  also set `OCF_SPANISH_PERSONAL_RECORDING_PREVIEW=true`. With flags off,
  no new UI is exposed; this branch still packages public draft text.
- Self-record uses the app's pinned native timing structure and measures
  users' local takes. Take identity remains keyed by resource, locale and
  wording digest. The app does not substitute English prompts, translate
  existing takes, migrate data, or link these drafts to official recordings.
- The reference guide contains function sections only. The self-record
  path includes exact Spanish shared preparation and waking prompts and
  any function-owned waking text selected by the existing native template.
  Two shared-state lines must exactly match the legacy pinned Spanish
  preview after replacing only the expected cue symbol.
- Nothing here changes approved app languages, online playback, English
  guide selection, official recordings, edition identifiers, or learned
  state. Spanish narration and cue wording are provisional, not promoted.
  No Spanish audio is provided.

To regenerate, use the public core checkout at the recorded commit, with
its Python dependencies installed:

```sh
python3 tool/export-spanish-app-preview.py /path/to/public/core \
  6c2be67e432879f3f938bc261a6e2c207c749a3d
```

Review the resulting counts, explicit exclusions, source files/hashes and
catalog digest before updating the pin in `lib/function_catalog_preview.dart`.
The native timing asset is independently hashed before recording prompts
are exposed. No build, tests, audio generation, app launch or runtime
validation was performed in this source-only checkpoint.

## Native Android language boundary

The enabled Flutter locale is resolved by `OcfLanguage` from the approved
locale list and the managed `app-language-v1.txt` preference. That effective
locale is not passed to the Android app process or stored in a native-readable
language preference. Android receivers may boot cold with no Flutter engine:
`OcfReminderReceiver` uses the Android context in `OcfReminders` for alarm
and reminder copy (including redacted lock-screen versions, notification
channel labels, and the backup review notification). `OcfPlaybackService`
also runs without the Flutter UI. Native picker/share/transfer strings are
constructed at the bridge and some standard picker/chooser text belongs to
the operating system.

Do not add `values-es` to production as a standalone step: Android would
resolve it from the Android locale even though Flutter Spanish is not yet
approved. A later implementation needs a validated effective-locale handoff
from Flutter, an English fail-closed default for absent/invalid/stale native
state, and scoped app-owned native strings. Resolve separately for foreground
prompts and cold/background delivery; do not persist notification body text
or private data with a language setting. Verify legacy reality-card cleanup,
locked/unlocked notification payloads, channel IDs, permission handling,
cold boot/restore, chooser behavior and existing alarm scheduling before
shipping. The existing approved locale list and Android sources are unchanged.

## Remaining English outside the Flutter ARB path

This is a scoped inventory of known boundaries at this checkpoint, not an
exhaustive cross-platform or runtime coverage claim.

| Surface | Still outside the gated messages |
| --- | --- |
| Smart Play and Focus beds | Registry-provided `SmartControl.label` and option-slug presentation, raw `PortableStoreBusy` and unknown transfer errors, the error before chooser display (invalid/empty catalog notifications are not added), durable `OfficialFocusBed.title` and filenames, native media metadata. |
| Player and setup | App-generated mode/detail strings passed into `NowPlayingPanel` from `main.dart` and underlying model/engine errors; section/volume copy in the separate local play setup. |
| Storage and backups | Platform picker labels, native/bridge and backend errors, raw website-import identifiers and preferences, data filenames/formats, and backup coordinator notifications/errors. |
| Editors and libraries | Timeline and mix model/validation errors, parser syntax prompt, stored/default session titles, generic recorder/backend/picker errors, some practice navigation/enum display and imported category names. |
| About and diagnostics | Source/community and legal destination screens, authored release notes and privacy policy, exported diagnostic payload/summary, external email/GitHub draft strings, render fallback, identifiers and codes. |
| Native Android and other hosts | App-owned native dialogs, reminders and controls; OS-owned chooser language and permission prompts. See the gate above. |
| Official and personal content | Canonical audio, transcripts, authored cue words, guide/content outside the separate draft preview, raw imported/user-authored text. No audio translation or locale promotion. |
