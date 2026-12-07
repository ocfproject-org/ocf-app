# Review-only Android reminder translations

These files are **not Android app resources** and must not be copied to a
Gradle source set until native-speaker review and explicit locale promotion.
Android can select a qualified resource by device locale even with no
system app-language picker. The compiled default notification titles,
public lock-screen title, channel names, and backup notifications remain
English. Stable channel/action/tone identifiers and notification visibility
are not translated.

The canonical default keys live in
android/app/src/main/res/values/ocf_reminders.xml. For a new reminder string,
add an English key there and matching placeholders to draft files, then
run the packaging tests. Android scheduled reality-check prompts and
summaries still use separate English rules; resolve their resources at
delivery, with the approved app-language policy, before claiming support.
