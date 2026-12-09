# Onboarding and practice localization draft

24 source messages in neutral Spanish and Brazilian Portuguese: first-run tour, practice-history preferences, and My Morning cue-picker/affirmation labels. This authoring-only packet is pinned to the four blobs in its JSON. It does not touch app defaults or UI.

Reuse Play, Library, Create and Settings titles, the existing Choose a guide cue and Cancel labels, and localized button names in the tour. Preserve current English text with the recorded placeholder expansion and distinguish Play latest from any shorter label surfaced by a different journey. Keep display text separate from app name, media extensions, theme/storage preferences, English Human Plus cues and the user's own text. Don't translate stored IDs, counts, or dismissals. “Count completed listens” excludes Smart Play on this route even though Learned can be marked by eligible Smart Play; don't collapse these concepts. Physical or language-specific search needs its own later regression: the picker currently drops non-ASCII characters, so translation alone does not make cue search work in other scripts.

No tests, builds or activation were performed.
