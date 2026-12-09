# Android reminder translation draft

The app catalog and the Android reminder language bridge are combined in
this source checkpoint. Both Spanish and Brazilian Portuguese catalog
entries are still opt-in. The production UI and the persisted Android
reminder policy still accept English only.

The draft file `localization/drafts/android-reminders-es-pt-BR.json` is
authoring metadata, not an application asset. Its 41 keys match the
English reminder resource IDs. Dialog labels and prompts in Brazilian
Portuguese reuse the Flutter reality-check picker wording. The plural
resource supplies singular and plural copy; all placeholders stay indexed.

Do not add device-language resource overrides to the production bundle
alone. Integrate first in a dedicated opt-in candidate so a cold receiver
cannot infer draft approval from the system locale. Validate cold delivery,
locked and unlocked text, permissions, channel identity, and unchanged
English behavior before shipping. OS-owned pickers and media/transfer
routes are not covered here. No build, test, device use, or locale
activation was performed for this checkpoint.

## App-owned Android bridge draft

`localization/drafts/android-bridge-es-pt-BR.json` provides Spanish and
Brazilian Portuguese draft copy for 107 app-owned message IDs covering
platform bridge errors, playback actions, the issue-report chooser,
reminder actions, backup and offline export. Together with the separate
41 reminder keys, it accounts for the 148-message native authoring
inventory pinned to Alpha.120. This is a text checkpoint, not an
exhaustive platform localization claim or an Android resource overlay.

Wire stable message IDs at their render boundary in a later opt-in
candidate. Keep provider error codes, MIME types, file formats, generated
filename suffixes, and channel/route IDs stable. OS-owned picker and
permission UI is not translated by the application. Never fall back to
raw provider details in notification, backup, or diagnostics copy.
