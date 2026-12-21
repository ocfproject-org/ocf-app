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

## Private reseal against verified Website deployment

This stack adds the staged copy scope from App #268, reviewed Function Guide
projection and bounded ARB fixes from #269, and exact ordinary Local Playback
delta from #270. The playback patch is stored as JSON lines to preserve unified
diff delimiters without whitespace drift. Only the three known Local Playback
source files are patched, and staging fails if the expected context changes.
No ordinary English copy or behavior is replaced by the staged projection.

- Prior prepared App #267: `afd6f870d884c3e65cc69a2c98beb2c250fe1038`
- Preview scope #268: `88f89c5654c56569dd158f37b7956910b838dbb9`
- Guide #269 and ARB bound: `b63c2622114f4c9dc883b3069e369e3b1a80ab58`, `f8e23c67978c8aba5866b1eb739302a591dbaba1`
- Local Playback #270 source delta: `40766f9009ccdb44a4635885f9c1e0ac561deecc`
- Public static companion: `42d4790bb9068e32a0c1fc47e4d0185babb92281`
- Private frozen release-note input: #265 exact `2d67e5ab1e9d79c36d328480236df76af654e8a8`
- This stack does not supersede a public package, reserve a tag, or authorize
  signing. The earlier signed QA artifact remains independently identified by
  its original source, certificate, and archive digest.
