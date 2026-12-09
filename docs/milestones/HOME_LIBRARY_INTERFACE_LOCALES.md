# Home and Library interface localization

Source-only neutral Spanish and Brazilian Portuguese draft for 31 app-owned strings at `03cbf500`, `lib/main.dart` (blob `cd7a95a782642c4aa799884711ff25cc96a53039`). Covers storage startup, first-run choice, Library import and role labels, rename/delete confirmations and accessible item actions, and mix-save feedback. No runtime change.

Reuse `cancel`, `mixerAmbience`, `mixerNoise`, `personalFunctionName`, `timelineEditorSaveNamed`, and `timelineEditorNamedSaved` where the exact meaning and placement match. Reuse existing native-playback and recorder/Library feedback draft IDs for underlying failures; this packet is for distinct Home/Library surfaces. Preserve typed cancellation and distinct warnings rather than surfacing raw FormatException text to the user after integration. The `{title}` argument is a locally displayed personal title, not a new string to translate, persist, or include in diagnostics or reports. Do not change role IDs, creation flow, file deletion protections, export references, or saved metadata.

Authoring checkpoint only; no tests, packages, or rollout.
