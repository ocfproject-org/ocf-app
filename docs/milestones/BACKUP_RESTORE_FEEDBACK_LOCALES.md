# Backup and restore feedback translation drafts

These 26 neutral Spanish and Brazilian Portuguese messages cover precise
failure and recovery states behind the app backup screens. The associated
Dart source blobs are recorded with the translation data. The current UI
often displays a raw exception; the draft does not alter that path yet.

- The native importer expects an `.ocfbackup` file; the website importer
  handles website backups separately. Do not cross-suggest either format.
- User cancellation, a review already open, busy local data, an interrupted
  check, an invalid package, and unavailable storage need different copy.
  The interrupted message promises no changes only for its exact intake
  recovery path, not for an unknown or already-started restore.
- A copy that cannot be verified remains unsafe for migration. Preserve
  no-overwrite behavior; suggest a new filename when a destination exists.
  Stale source or destination changes require review, never an automatic
  retry of an already-confirmed restore.
- Use stable reasons or operation context, not prose or unexpected
  exception details. For website and native picker errors prefer the
  existing corresponding ARB summary over a raw platform exception.
  Reuse typed Android bridge errors only under the reviewed locale policy.
  Do not submit filenames, paths, saved text, or backup contents in logs.

The drafts are not runtime assets. No on-device restore, test, change to
backups, install, release, or existing English behavior accompanies them.
