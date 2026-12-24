# Session and mix locale checks

Session import/export, Saved Sessions management, mix controls and Library
excerpt and bed-replacement messages resolve UI strings independently of
stored titles, filenames, media IDs, FLAC metadata, and portable data.
English error messages and technical exceptions remain unchanged. In other
languages, an unrecognized platform or storage error shows the localized
operation failure instead of exposing untranslated internal diagnostics.

`test/session_mix_localizations_test.dart` uses the real widgets in English,
Spanish and Brazilian Portuguese. Its desktop file selector is injected;
the app still constructs the native picker by default. The test writes,
reads and validates real JSON and ZIP files in a disposable library and
exercises invalid input, cancellation and import confirmation. It verifies
mix save/edit/delete separately, retaining an independent saved mix, and
covers layer timing, mute state, labels, and Library bed-replacement vetoes.

This source change does not enable locales or change the native audio
renderer. Native FLAC rendering, system picker integration, notification
display and signed device builds are separate acceptance checks.
