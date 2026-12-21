# Paired Preview integration-only rehearsal
This draft starts at exact public App main `829e9ca00a898f56bb7781dfd5947aedf99ecf3e`. It is not a release or an installed-platform acceptance record. Full sources and review baselines are in the adjacent tab-separated receipt (PR, base, head). Apply only #259's delta above #253, never the whole stacked patch again.
The .239 experiment's ordinary checkout is older and **not** a safe baseline. Ported from #257: new canary-only tools/templates/fixtures, Prep/Browse inputs, the native receipt channel, the small Gradle marker fields, and exact package guard changes. No old official app source, recording stack, Quick Play external-file behavior, download queue, artwork, native playback service, release workflow, or installers were copied.
ARB deltas were composed by key against the audited base, rejecting conflicting assignments or edits to existing values. New accessor code came from this tracked combined input using pinned Flutter 3.50.1. Timeline's explicit breadcrumb semantic label takes precedence; other views use the localized fallback. Main retains both playback and session locale helpers and one saved-mix transport subtitle. The docs matrix retains newer baselines; only actual UI coverage additions were adopted.
Receipt-bound staging requires a separate exact integration commit. The regenerated inventory is source discovery only and retains every manual family. Installed Android/desktop/Apple, accessibility/performance, notification, and exact-version release-note acceptance remains in the coverage gate. No permission to sign, publish, merge or roll stores is implied.

## Inventory reconciliation
The audited source scan changed from 877 to 818 sites (+77/−136). All 213
changed stable detector identifiers have the `literal` kind. No `page`,
`route`, `dialog`, `menu`, `native`, `native-resource`, `input`, `feedback`,
or `manual` ID was removed, added, or renamed. In particular all 17 manual
route families remain byte-for-byte in the inventory. This is not a reduction
in acceptance scope: retired direct literals and newly localized copy
declarations change detector ordinals, not the required exact-package UX
journeys. The same release receipt must still carry all independent manual
family evidence, including English parity, before a locale is public.

The initial 818-site digest gained two Help corrective literals when the exact #263 source landed (820 total); no stable route or manual IDs changed.
