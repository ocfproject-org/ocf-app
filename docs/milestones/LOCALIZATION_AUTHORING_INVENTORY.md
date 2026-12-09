# Spanish and Brazilian Portuguese authoring inventory

This is a source inventory, not a localization or release signoff. The English app/site remain the production baseline. Finish drafting missing copy before the validation and rollout phases.

| Surface | Authored at the pinned snapshots | Next work |
| --- | --- | --- |
| Flutter interface | 1,043 declared messages in each of English, Spanish and Portuguese, with exact key sets. The eight Brazilian overrides are inherited on top of the full Portuguese message file. | Key coverage is not screen coverage. Remove app-owned English literals: first-run and storage failures, audio import/rename/actions, named mix save, custom reality checks, and generated noise are confirmed examples. Prefer existing keys and typed errors over duplicate strings. |
| Native Help and Android | 15 native topics and four reference articles per locale; 148 app-owned Android messages. | Help bodies and Android message drafts are not active. Make help-button and directory navigation use the same article resolver. Preserve language selection, redacted lock screen copy, scheduled IDs and user-authored text. |
| Audio, Library, editing and backup | Smart Play/Focus bed labels and native playback, timeline/mix, backup/restore, recorder/Library feedback are drafted. | Keep reusing these draft IDs while completing the missing visible controls. Localize at the rendering boundary; don't translate filenames, media identifiers, diagnostics payloads, saved titles or private input. |
| Function text and narration | Both languages have 59 guides, 59 self-recording plans, 235 app prompts and 18 shared narration resources. | Keep one canonical per-locale YAML authority. Include exact approved-source cues and both opening and closing material. Use a separate preview opt-in; label existing official audio and transcripts as English where applicable. |
| Website | Spanish and Brazilian Portuguese draft onboarding, Help, editorial, Learn, playback/editor, shell and Morning/Affirmations copy; no live localized routes. | Reconcile each draft with its actual site consumer and shared core content. Preserve generated routes, link destinations and English output. Website activation needs compatibility of existing and updated packaged apps, staged-site proof and rollback rehearsal. |
| Affirmations | 660 translated entries per language backed up; 119 source IDs tracked separately for rights/editorial review. | Don't quietly bind substitutions to existing IDs or publish held content. Keep custom entries, backups and favorites intact. |

## Exact review references

- App cumulative draft parent: `82b585ca720dd65e32b807840b0a4c7d64ad3f7f`; public app reference: `fc1b7d638492c644b86a4ebe075f3fa8441a9a44`.
- Spanish core: `549df6b013cf59916b47242603bd9d3717dd8293`; Brazilian Portuguese core shared foundation: `8f2c3b2c7daa4f8f398ba5682051d8ab5b4b7e4f`; Portuguese preview exporter snapshot: `4acd4c7617cea502bd81eee006473b10a12b33f0`.
- Website draft heads: Spanish `a8baf058da642f4e06d6b5a1de239c6dd9f2b976`, Brazilian Portuguese `4993007b9422eb4c93a8d7d27d836fb05078b6ea`, affirmation source backup `fa725f10bf0930b0578b4c77a4131516d92d9daa`. English website baseline `e6b8fa72af8e593e9aa19bdcdd550adadbd4f80f`.
- Website registry `docs/localization/website-locales.json`, blob `1c1151ae9ba34f82288d55a6deaf03ca4b9128ef`, specifies only Spanish and Brazilian Portuguese as ordered priorities. Arabic, Bangla, French, Hindi, Indonesian, Russian, Urdu and Simplified Chinese are planned slots, not a ranking. Before starting a new locale, record its natural standardized cue convention and pronounce/test activation, increase, decrease, release, recall, close and cancel. Do not infer a third priority from the alphabetic registry.
- Draft custom reality check copy accompanies this record. Reuse the shared Cancel key. Spanish currently uses both “comprobaciones de realidad” and “pruebas de realidad”; align the whole app and notification surfaces on one term during integration. Present the editor's validation as a scoped app message; leave persistence validation, hidden notification bodies and custom IDs unchanged.

After authoring: check exact-head language data and English parity; then verify real packaged app journeys and staged website compatibility. No tests, builds, merges or deployments were run for this inventory.
