# Android notification locale promotion

These are **source drafts** for Spanish, Brazilian Portuguese and French notification
copy, not a Gradle resource directory. Verified ordinary Android Preview and
Play builds stage these resources using
[stage-android-notification-copy.py](../../packaging/stage-android-notification-copy.py)
after exact locale receipt validation. Unmarked or invalid builds retain the
English baseline. The three actions match the Flutter mini-player and Now
Playing actions; the channel's label is not its identifier. See also
[reminder resources](../android-reminders-draft/) and the
[translation contributor guide](../TRANSLATION_GUIDE.md).

The design and acceptance matrix below specify the safeguards required of
future changes and locale additions. Existing explicit admission is not a
claim that every future locale or candidate passes these gates.

## Native delivery design

Native delivery must read the same atomically replaced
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

Explicit English must win over a Spanish, Brazilian Portuguese or French device
locale. When admitted, an explicit Spanish, Brazilian Portuguese or French choice
must win over a different device locale. Device default uses the platform
preference order and the same supported-variant resolution as Flutter:
Spanish can match regional Spanish and French can match regional French, but pt-PT may not become pt-BR. A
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

## Before exposing a new locale or changed native copy

Use a disposable debug/instrumentation build that explicitly injects the
review resource pack and synthetic files, alarms and media. Never promote
the build or its test selector. Test the matrix below with actual Android
Resources and posted notifications; do not infer that a draft edit performs that instrumentation or makes a
locale selectable.

| Device locale | Saved app choice | Expected app copy |
| --- | --- | --- |
| es-MX | English | English |
| en-US | Spanish | Spanish, in admitted builds only |
| es-MX | device default | Spanish, in admitted builds only |
| en-US | Brazilian Portuguese | Brazilian Portuguese, in admitted builds only |
| pt-PT | device default | English unless another approved preference matches |
| pt-BR | device default | Brazilian Portuguese, in admitted builds only |
| en-US | French | French, in eligible admitted builds only |
| fr-CA | device default | French, in eligible admitted builds only |
| es-MX | unsupported/corrupt choice | Device/default policy; English if unmarked or invalid |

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
