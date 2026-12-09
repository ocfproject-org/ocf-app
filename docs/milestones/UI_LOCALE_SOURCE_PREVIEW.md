# Developer-only UI language preview

The compile-time UI override is available in debug/profile only, requires
both explicit flags, and displays a draft banner. It never adds a
production Settings choice, changes the stored language preference,
automatically follows the OS locale, or affects the release app.

For a disposable developer profile, choose an exact tag:

```sh
flutter run --dart-define=OCF_PROVISIONAL_TEXT_PREVIEW=true \
  --dart-define=OCF_UI_LOCALE_PREVIEW=es
# Alternatively use OCF_UI_LOCALE_PREVIEW=pt-BR.
```

UI copy, opt-in function catalog and user-recorded script previews are
independent. Flag the correct catalog or recorder separately per its
milestone instructions. Native Android reminders retain the independent
English-only policy; the app can contain unwired Android copy and normal
OS-owned English or other system-language dialogs. This work does not
change any asset identity, technical fallback, or official audio.

This source checkpoint adds regression tests for explicit tag selection
and for unchanged released language policy. It was not built, launched,
or tested. A future packaged preview is a separate release-safety gate.
