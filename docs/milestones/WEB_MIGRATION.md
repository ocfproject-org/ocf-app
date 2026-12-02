# Import an OCF website backup into the native app

Status: planned, not available in current app builds. This is local file
migration, not account sync. No change to the website or export format is
required for an initial importer.

## Existing export inputs

- **Site settings backup** (`ocf-site-preferences`, schema 1, 16 KiB maximum):
  theme, preferred recording format and edition. Reuse directly equivalent
  native preferences only. Do not silently turn the web-only Black theme
  into Dark or rewrite an unavailable edition as Latest.
- **Smart Play settings** (`ocf-smart-play-preferences`, schema 1):
  a default preset and per-session selections. Match stable session IDs
  and equivalent option semantics; preserve but do not enable unsupported
  selections. This is separate from the general settings file.
- **Private library backup** (schemas 1–5, 2 MiB maximum):
  learned records; later versions add Favorite/To Do flags, custom
  affirmations and their favorites, then ordered routine cues. Preserve
  text, categories, references and order. Do not record, generate or upload
  audio from imported text. Preserve unsupported scopes without treating
  them as applied.

Learning data distinguishes an OCF function guide revision, an OCF
recording edition/locale/voice, OCF Preparation Learning and a separate
self-report for official Human Plus preparation (optionally with external
edition and date). Preserve those distinctions and the source mark date;
never claim that an old edition or external preparation is a completion of
the current OCF recording. The current website backup does not export
official Human Plus function-by-function progress. Do not invent it; add
support separately if the website later records and exports it.

Reference: served JavaScript contract checked December 2, 2026:
[`preferences-backup.js`](https://ocfproject.org/assets/js/preferences-backup.js),
[`learned.js`](https://ocfproject.org/assets/js/learned.js),
and [`affirmations-state.js`](https://ocfproject.org/assets/js/affirmations-state.js).

## Acceptance

- Settings → Import website backup opens a local file picker; multiple
  scopes can be imported independently in either order. Read only the
  selected bounded JSON. No network, account, audio download or telemetry.
- Preview new, duplicate, conflicting and unsupported data before confirming.
  Native settings win by default; replacing a conflicting preference
  requires an explicit choice. Keep both conflicting personal lines
  with a deterministic imported identity and relink dependent favorites.
- Validate entire selected scope before writes. Stage changes, keep prior
  data on failure, and make repeat import idempotent. Preserve unmatched
  stable IDs for review rather than guessing by title or silently dropping
  records. Do not apply a preview that became stale after local edits.
- Verify synthetic backups from the website's real export path, across
  versions, on clean and populated native installs with networking off.
  Include OCF/official prep, separate OCF versions, exact affirmation text,
  duplicates, conflicting settings, old schemas, malformed input, and
  interruption/retry. Test that supported data is actually visible in the
  app, not just stored in an import receipt.
