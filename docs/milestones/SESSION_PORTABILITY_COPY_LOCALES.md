# Session file and FLAC export copy

21 app-owned messages drafted in neutral Spanish and Brazilian Portuguese from `lib/session_page.dart` (`881a449366f7e2b58ccdf18e3b65223a3b9fbf4a`). Includes cover picker and status, accessible imported cover, ZIP/JSON and FLAC picker labels, compact versus full-size results, missing sources, user cancellation, and save/import errors. Draft only; this does not activate a translation or change export behavior.

Reuse exact shared wording currently under `trimEditorExportCancelled` and `trimEditorNameConflict` (promote to shared keys if needed), and use the existing localized Play order term. Pass formatted sizes as placeholders: preserve IEC units, use the active locale's display-number separators, and never translate or reinterpret byte counts. For known failure reasons, use typed messages at the UI boundary rather than presenting raw platform exception text; don't pass paths into localization placeholders or alter diagnostic identifiers.

Keep FLAC, JSON and ZIP literal; no change to file extensions, saved titles, embedded export metadata, hashes, portability, picker requests, or user copy paths. File labels are app-owned only, not copy imposed by OS dialogs. No runtime tests, build or rollout done at this stage.
