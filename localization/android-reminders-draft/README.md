# Android reminder translation sources

The `es.xml`, `pt-BR.xml` and `fr.xml` files are **not a Gradle app resource directory**. Verified ordinary
Android packages stage regional resources using
[stage-android-notification-copy.py](../../packaging/stage-android-notification-copy.py)
only after exact locale-package validation. Do not manually copy drafts into
a resource source set or enable a new locale through a platform locale picker.
Unmarked or invalid packages continue to use English. Stable channel/action/tone
identifiers and notification visibility are not translated.

The canonical default keys live in
[android/app/src/main/res/values/ocf_reminders.xml](../../android/app/src/main/res/values/ocf_reminders.xml).
For a correction, change only the relevant target-locale value, preserving
identifiers, placeholders, quantity rules and Android escapes. For a genuinely
new app-owned string, add the English resource and matching translated
placeholders before staging. Run the packaging tests and the actual native
notification acceptance matrix in [the playback readme](../android-playback-draft/README.md).
Resolve notifications at delivery using the admitted app-language policy;
recordings, personal text, recurrence and channel behavior must remain intact.
See the [translation contributor guide](../TRANSLATION_GUIDE.md) for a no-code
correction template and the end-to-end contributor workflow.
