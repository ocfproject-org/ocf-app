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
catalog digest before updating the pin in `lib/spanish_catalog_preview.dart`.
The native timing asset is independently hashed before recording prompts
are exposed. No build, tests, audio generation, app launch or runtime
validation was performed in this source-only checkpoint.
