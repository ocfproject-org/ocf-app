# Custom function recording and assembly adapter

This source-only follow-up to the [recipe foundation](CUSTOM_FUNCTION_RECIPE_FOUNDATION.md)
connects a complete saved custom function to the existing guided recorder and
native timeline assembly. The standalone adapter is now integrated in the separate
[custom function app integration](CUSTOM_FUNCTION_APP_INTEGRATION.md) draft;
that draft adds Create navigation and an explicit adjustable preparation.
Physical native device acceptance and release remain separate.

## Exact recording, saving and assembly

`CustomFunctionPractice(library, starter, recipe)` validates its exact starter
before any operation. `reviewSave()` is read-only; `saveRecipe()` explicitly
persists the text-only custom recipe even before any recording exists.
`requireSaved()` reopens and compares the exact immutable revision.
`prompts(ending)` returns the selected standard profile's required resource
identities and exact wording (shared or custom). This uses the same canonical
default preparation and ending policy as the existing personal plan; it does
not silently apply arbitrary edits, add a second preparation, or fall back to
another locale. A complete recipe can reopen regardless of whether its takes
have been recorded; durable unfinished form fields remain a further task.

`readiness(ending)` reads the existing accepted-take index and independently
verifies each distinct referenced canonical narration file with
`verifyTakeMedia`. Missing exact prompt IDs, stale locale/source/wording,
non-narration roles, digest failures, malformed metadata and missing files
cannot become ready. `openRecorder(context, engine, ending, resource,
displayLabel)` first requires the exact saved recipe; then it opens the
existing `RecordingPage` with that exact prompt identity and authored
wording, allowing the recorder's normal explicit audition and acceptance
flow. It does not automatically record, accept or save audio. Accepted
recordings remain in the existing local index; shared prompt identities are
reusable with official workflows only when the precise identity and accepted
media match, and custom prompt IDs stay under the custom UUID.

`availableBeds()` reads the existing local managed library's signal/ambience
choices, rejects symlinked managed container paths, and
`assemble(ending, focus10Key, focus11Key, sectionTitle,
confirmedSleepCloser)` independently verifies selected managed bed bytes,
reopens the saved recipe, re-reads and re-verifies all exact accepted takes,
and then invokes `assemblePersonalFunction`. It does not trust a readiness
snapshot earlier in the page. The three ending choices preserve default sleep
passes, wake without those passes, or leave asleep with explicit closer
confirmation. A minimal guarded opt-out in the shared assembler is only
accepted for an exact custom UUID and no official template origin. The normal
default and official plans retain their previous learned-ID behavior; custom
compiled timelines have neither official personal-function ID nor
TemplateOrigin. Custom identity and exact revision are carried separately in
`CustomFunctionAssembly(recipe, timeline, media)`; the ordinary timeline
remains editable without automatic changes to the current session, recording
or official catalog. Actual playback/physical audio and native device file
pickers require separate integration testing.

`CustomFunctionSetupPage.native` supplies the real recorder route and a
caller-provided `onAssembled` action for explicit ordinary timeline loading.
The standalone page shows saved/unsaved status, recording readiness, missing
or invalid exact recordings, the two local bed selectors, explicit ending
and closer confirmation, and a deliberate assembly button. A canceled
recording does not create readiness. An alternative recipe revision is saved
only after its labeled confirmation; the prior revision is not overwritten.
The test-only callback route simulates explicit acceptance via verified
synthetic local media to exercise the setup without microphone/device access.

## Localized dependency admission

`CustomFunctionStarter.fromAdmittedProjection(timingSource, locale,
admittedLoader)` resolves ES, PT-BR or FR only through the exact
receipt-verified `PersonalDraftLoader`. In application integration the loader
must be the existing successfully admitted `RegularLocaleContent.personal`
from exact package assets, never an imported recipe's own asserted receipt.
The app's independent en-US timing catalog digest and all 58 neutral
localized counterpart event/section/key identities must match; a missing,
gated or drifted neutral counterpart fails closed. Actual localized shared
prompt text and SHA identities supply the new starter. Its dependency digest
includes the exact admitted personal-projection hash, neutral timing identity,
locale and localized shared wording revisions, so different localized assets
do not resolve the same template. No English fallback. The localized source
commit is retained from the appropriate app-owned receipt.

Inventory of existing exact receipt pins (not a new locale admission):

| Locale | Core source commit | Personal projection SHA-256 |
| --- | --- | --- |
| ES | `cd221c5d39d21a071419607753f546948287b13e` | `226804ccf1533dc7b7bfce2c1514a7c7b8b3092bebda9a6ebd54843b3cbe11af` |
| PT-BR | same existing Core pin | `8c1acffbe9c549af78a1ab8047bc539e67716534cd6057e1cba103df007ce920` |
| FR, exact pending French source draft, not admitted by this branch | `848b1abd0f5f9f36e91ce0fdfc9eeeefaf8deeb0` | `cdf5db3a7240a45e45a724ecb6fa57b2f585928127069302997f89e40a9d899f` |

Found in the current pinned locale-receipt contract and the independent
French draft's per-locale Core revision mapping. These byte receipts must be
rechecked against the actual merged and installed package at integration.
Focused tests exercise independent synthetic receipt-verified projections
for all three locales and all 58 neutral timing counterparts; they are not
a claim that the actual installed localized assets or French Play are
available. The previous en-US starter identity and independent recipe example
remain unchanged.

## Setup copy contract

Caller injects these new strings, prompt/section labels and a plural-aware
readiness summary before exposing the page in any app locale.

| Key | Proposed English |
| --- | --- |
| pageTitle | Prepare custom function recordings |
| notOfficial | Custom/community function, not official OCF. |
| saveRecipe | Save function before recording |
| saveRevision | Save this new revision |
| recipeSaved | Exact function recipe saved |
| saveBeforeRecording | Save the reviewed function before recording any parts. |
| ready | Verified recording ready |
| missing | Recording needed |
| invalidRecording | Recording missing or could not be verified |
| record | Open recorder |
| refresh | Refresh recordings |
| focus10 | Focus 10 sound bed |
| focus11 | Focus 11 sound bed |
| ending | Ending |
| waking | Wake after full function |
| wakingWithoutSleep | Wake without quiet sleep repetitions |
| leaveAsleep | Leave asleep |
| confirmSleepCloser | Confirm the script closer is suitable for remaining asleep. |
| assemble | Review assembled timeline |
| loadingFailed | Could not load the saved function or recordings. |
| saveFailed | Could not save the function revision. |
| recordFailed | Could not open or verify the recording. |
| assemblyFailed | Check the sound beds, exact recordings, and ending before assembling. |
| readinessLabel | {ready} of {total} recordings ready |

Next integration: attach the separately versioned `PreparationPlan` and
exact admitted shared preparation bindings without duplicating canonical
sections; localized full UI and current navigation; explicit actual file
picker and custom collection; named timeline playback/export and optional
media pack/backup; existing official-plan regression and physical/device
recording/playback. The separate text recipe remains usable before recording.
