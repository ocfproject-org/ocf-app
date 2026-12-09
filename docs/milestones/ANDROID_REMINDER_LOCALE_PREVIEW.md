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
