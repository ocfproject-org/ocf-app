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

The Flutter UI resolves the effective locale through `OcfLanguage` and
sends only that resolved tag (not the device locale or raw stored preference)
on the existing reminders channel. The independent native reminder policy
currently accepts English only. Missing, malformed, unsupported, or stale
policy data falls back to English, including after cold receiver startup.
English requires no persisted locale; Android does not read the Flutter
preferences or alter the OS/app locale. The production language choices
remain unchanged.

`OcfReminders` uses one scoped resource context per notification for the
private copy, the redacted lock-screen version, and existing channel display
names. The backup review notification uses the same policy. Notification
actions, route tokens, registration/recurrence, timing, IDs, audio, public
redaction, permissions and scheduling are unchanged. The media service,
pickers, shares, transfers, and OS-owned dialogs are outside this bridge.

Do not add `values-es` to production by itself. Other Android code resolves
strings from the OS context and could bypass the Flutter approval gate.
Author/review translated notification resources and widen the Flutter and
native policies deliberately together. If allowed later, persist only the
approved tag with an explicit new policy revision and verify invalid cache,
upgrade/downgrade, denied/missing bridge, choice changes, cold boot and
redacted/full contents, existing channel IDs and reminder scheduling. No
Spanish native reminder strings are enabled by this infrastructure change.
No device/build/tests were run for this source-only checkpoint.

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
| Native Android and other hosts | App-owned native dialogs and media controls, reviewed translations and language approval for reminders, OS-owned chooser language and permission prompts. See the gate above. |
| Official and personal content | Canonical audio, transcripts, authored cue words, guide/content outside the separate draft preview, raw imported/user-authored text. No audio translation or locale promotion. |
