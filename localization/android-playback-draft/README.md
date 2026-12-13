# Android notification locale promotion

These are **unpackaged** ES and pt-BR text sources. The app still packages
only English notification copy. The three action strings match the
Flutter mini-player and Now Playing actions. The playback channel's one
new translated label is app-owned copy; it is not its identifier. See
also [the 41 existing reminder resource IDs](../android-reminders-draft/).

## Native delivery design

A future promotion must read the same atomically replaced
`filesDir/app-language-v1.txt` used by Flutter's LocalLanguageStore, once
per delivery/build of notification copy, with no Activity, Dart isolate,
cached process setting, or Android system app-language picker required.
Do not round-trip via a second preference or schedule a translated title.
Read only the fixed app-private regular file, bounded to 40 bytes; missing,
inaccessible (including locked credential storage), malformed or
unsupported content must fail closed. Observe the existing approved
choices in both native and Flutter code; blindly accepting a stored
provisional choice or Android resource fallback would enable a language
not approved by the app.

Explicit English must win over a Spanish or Brazilian Portuguese device
locale. Once approved, an explicit Spanish or Brazilian Portuguese choice
must win over a different device locale. Device default uses the platform
preference order and the same supported-variant resolution as Flutter:
Spanish can match regional Spanish, but pt-PT may not become pt-BR. A
missing/unknown choice follows device default with English as the final
fallback. If app approval and native copy availability disagree, choose
English instead of partial localization. Apply the result only to the
notification string/quantity lookup context; do not change the
application's ambient configuration. Full runtime notes must clarify
that framework-generated Android media controls can use system language.

At delivery use the same selected context for the title, built-in
reality prompt/summary, private card and generic public title, bedtime
tone label, and backup review alert. Only app-owned UI text is substituted.
Recording names, artwork, user-written checks, notification IDs, pending
intent actions, digests, recurrence/consumed state and tone URIs remain
byte-identical. If channel names are promoted, update only the name of an
existing channel through Android's channel API; do not delete/recreate,
change sound/importance/vibration or reset a user's muted state.

## Before exposing either locale

Use a disposable debug/instrumentation build that explicitly injects the
review resource pack and synthetic files, alarms and media. Never promote
the build or its test selector. Test the matrix below with actual Android
Resources and posted notifications; this change does not perform that
instrumentation or make the drafts selectable.

| Device locale | Saved app choice | Expected app copy |
| --- | --- | --- |
| es-MX | English | English |
| en-US | Spanish | Spanish, after promotion only |
| es-MX | device default | Spanish, after promotion only |
| en-US | Brazilian Portuguese | Brazilian Portuguese, after promotion only |
| pt-PT | device default | English unless another approved preference matches |
| pt-BR | device default | Brazilian Portuguese, after promotion only |
| es-MX | unsupported/corrupt choice | Device/default policy; English today |

For each approved mismatch, schedule a synthetic alert, save the new app
choice without rescheduling, background the app and kill only its process
(not force-stop the package, which can clear alarms). Verify the next
scheduled delivery cold and screen-off. Check both public lock-screen and
private expanded versions; the public reality card must contain only its
generic title. Resume from a synthetic media session and inspect app-owned
actions versus framework relabeling. Preserve title, artwork and action
behavior. Repeat with a custom check, disabled notifications and a muted
existing channel; verify no acquisition of new permissions, new sounds,
extra alerts, or exposure of custom text. This requires a disposable device
or emulator and a separate runtime integration review.
