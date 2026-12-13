# Spanish app source integration snapshot

This is an authoring checkpoint, not a claim that Spanish is enabled. It
compares App main `5a6aaf947973d1a1dea9fd99f8c1f2d220ed4afc` and Core main
`7c65f974f0620460db487cd05f6fea629f95019b`.

| Surface | Confirmed source | Remaining integration |
| --- | --- | --- |
| App interface | 481 current declared English messages now have corresponding Spanish resources. The batch reuses 13 stereo messages from the earlier cumulative App authoring branch and adds 68 exact-key translations for newer interfaces. | Register and wire remaining app-owned literals (including help body, backup dialogs and native Android entry points) using the existing cumulative drafts. Check accessibility and error paths in packaged builds. Leave device selection and the Settings override unchanged until the app can honestly expose Spanish. |
| Guides and sessions | Core's [59-function Spanish authoring snapshot](https://github.com/ocfproject-org/open-consciousness-functions/tree/549df6b013cf59916b47242603bd9d3717dd8293/locales/es) has the same English locale tree as the compared Core main. Core main registers 11 Spanish function resources; all 11 are byte-identical to the bulk snapshot. The other 48 still need integration. App already has 59 title/description draft rows, 264 supplementary fields and 73 command prose rows; these are not full session scripts. | Reconcile the Spanish manifest, shared commands, preparation and shared session revisions against current Core bindings. Export with exact source receipts. The normal Personal Function page currently loads only `assets/personal/en-US.json`; select scripts there by stable function ID and effective locale once the localized projection is ready. Do not add a language-specific button or claim Spanish official audio. |
| Standalone practice affirmations | The [shared Spanish draft](https://github.com/ocfproject-org/open-consciousness-functions-audio/tree/5f80f34dae2650e0e0fd3c1c123b0fd7ac6fc2a5/docs/localization/affirmations-drafts) provides 755 exact IDs (including 36 archived). Its pinned source blob `7c05916bdde4486330408f41f60c932f4d977c63` matches the App's English projection line for line across all 12 categories. | Share the same locale projection between app and website. Keep the separately tracked 24 unbound IDs distinct while their source provenance is resolved. Do not bind substitute wording to them, remove them from English, or overwrite custom entries, favorites or backups. |

## Cue convention

The canonical Spanish convention is [Core's locale declaration](https://github.com/ocfproject-org/open-consciousness-functions/blob/7c65f974f0620460db487cd05f6fea629f95019b/docs/locale-conventions/es.yaml).
Use **Activa**, pronounced **ac-TI-va**, as a word boundary, followed by the
full locale-authored cue. Use full phrases to distinguish ordinary activation,
less, release and cancel. Keep cue IDs stable, resolve phrases from the
canonical locale data, and leave English text and behavior unchanged.
