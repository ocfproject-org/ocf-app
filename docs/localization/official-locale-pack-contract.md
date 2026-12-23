# Downloadable official locale packs: draft contract

This branch does not change what OCF downloads, the renderer, default language
choices, or public deployment. The parser is deliberately unwired. A site
locale being selectable does not make it an app content feed.

## Current behavior

- The ordinary app refreshes the official audio inventory at
  `ocfproject.org/catalog.json` and the guide summary at
  `ocfproject.org/documentation-index.json` into separate optional caches.
  The release manifest verifies actual media and recording identity. A newly
  included English recording may already appear after a catalog refresh.
- Neither document exports the complete localized function detail, ordered
  transcript, command set, or shared preparation/closing text in one snapshot.
  Localized guide/transcript rendering and Personal Function timing remain
  tied to the app's bundle. A source mismatch safely falls back; the cached
  summary is not authoritative for a bundled transcript in another revision.
- Reviewed private staging pins a Core revision and locale-specific hashes.
  Its current validator deliberately expects 59 functions, 235 prompts, 2,556
  narrated events, and 783 affirmations. That is a private-preview receipt,
  not a production pack update protocol. Ordinary app locale eligibility
  remains unchanged.

## Proposed feed and trust boundary

Core should generate data-only full locale snapshots from canonical function
and command IDs, localized guides, complete ordered transcripts and shared
sections. The publisher should verify exact session coverage and order against
the canonical source; the app parser does not regenerate or attest correctness
of translations. Audio should independently verify the catalog snapshot and
provide recording references joined by function, locale, edition and asset
ID. A deploy stages all snapshot data before advertising the new generation.

One manifest entry for each already-supported locale must supply its monotone
publication sequence, exact locale, pack schema/min-reader, exact Core and
verified Audio source revisions, expected byte count, SHA-256 and an immutable
first-party content location. This proposal does not select or add a live URL.
A future client must pin the approved scheme/host/path, reject arbitrary
redirects and third-party config, bound bytes/deadlines, and ensure manifest
and packed metadata agree. SHA-256 checks payload integrity; the authenticated
first-party manifest, not a second self-proclaimed hash in that payload,
supplies its authority.

The current candidate payload shape is implemented in
`lib/official_locale_pack.dart`: a single schema, monotone sequence, locale,
Core and Audio revisions, named shared blocks, and an ordered **list** of
functions. Each function has an ordered cue set and ordered transcript beside
its title and optional Audio references. A paragraph contains a zero-based
ordinal and exactly one of local text or a shared-block reference; a command
reference must resolve within its function. There are no executable expressions,
remote resource URLs, scripts, permissions or configuration in this payload.
Missing audio means there is no verified official recording. An English
recording remains tagged English, even next to translated text. A future
renderer/session plan protocol for new DSP or customizable self-recorded timing
requires its own supported schema and is not inferred from transcript prose.

## Before turning on updates

1. Add canonical publisher validation and generate signed-off example packs
   and the descriptor in private staging. Bind the same Core/Audio revisions
   across Browse metadata, transcript, cue identity, and recording availability.
   Check round-trip against the actual source rather than synthetic text alone.
2. Wire the app to copy the complete received generation to an app-private
   temp file, validate all resources and official audio references against
   the accepted release snapshot, and only then perform a platform-safe
   atomic pointer replacement. Serialize commit with the per-locale store
   lock; never replace/delete the active generation before commit. Reopen and
   validate the durable pack at cold startup, retain previous good and bundled
   fallbacks, and test crash, old version, cancellation, wrong bytes, offline
   restart and replacement on all supported app filesystems. Revalidate
   on startup and reduce disk use only after a successful replacement; never
   sweep saved sessions, learned data, recordings, or offline audio.
3. Plug the selected already-supported locale into existing browse/guide
   readers only when descriptor/publisher/reader support is present. Preserve
   default English wording and behaviors. Read a single accepted snapshot per
   route so no mixed pack is shown. Older/incompatible input never wins.
4. After that runtime is shipped once, new functions that conform to the
   reader's already-supported schema and language can appear via content
   publication alone. A new UI language, changes to the parser/storage or
   meaning of timing, or new unsupported schema still requires an app update.

The draft parser tests use a 59→60 fixture with shared preparation and no new
recording; accept independently verified English recording references only as
English; and reject stale, mixed, unsupported, incomplete, reordered, and
corrupt candidates without modifying the previous object. No on-disk cache,
device rollout, publish approval, or network verification is claimed here.

## Unwired transactional store proof

The dependent store draft accepts one complete generation containing EN/ES/PT-BR.
It admits every locale against the same source revisions and sequence, compares
the ordered canonical function/command/transcript reference structure across
locales, and protects the exact existing English projection. Recording availability
may still change independently through verified Audio receipt resolution. One
immutable generation can be held for search, detail, saved cue presentation, and
the text reader. Saved IDs and their existing snapshots are not rewritten.

Deployment code must supply a previously authenticated descriptor, validate data
sources before persisting, and honor the existing managed-library cross-process
lease. The store additionally uses the process-local exclusive portable lease,
writes and flushes a checked staged file, then renames it to an unused exact
generation filename in the same app-private directory. Readers never treat
incomplete files as committed; they revalidate bytes and compatibility and can
use a preceding generation or bundled fallback. Keep current and prior files;
cleanup never touches user sessions, audio, or other stores.

The reproducible Flutter filesystem fixture is Linux host proof, not an installed
app route or cross-platform crash/power-loss receipt. It projects observable data
for all four proposed surfaces without wiring widget consumers, does not
contact any endpoint, and does not add app signing or deployment. A final
release still needs real publisher admission, product route wiring, installed
same-build A→B offline checks on supported filesystems, and a review of durability
and backup differences on each target. The storage envelope is only trusted
as app-private state written by the verified accept path; hashes alone do not
authorize an incoming publisher descriptor.


## Reconciliation against the cumulative regular app (December 23, 2026)

The parser and store are carried unchanged from #305/#307 into one
cumulative-source branch. This closes their source-reconciliation work, not
the product update milestone. The current runtime has additional bundled
regular-application locale admission and must continue using it until a
complete authoritative feed is proved.

Pinned evidence:
- Website staging tree `9f8b49b5f4956c7c29074784d00100f50dbc7719` contains
  root, ES, and PT-BR documentation indexes with exactly 59 function rows
  apiece, all reporting Core `22e65458a575e0a876a46f5d76b779521f758dc4`.
  Each index has schema_version, source_commit and functions; rows have
  title, description, categories, primary category/label, cues, search
  terms, href and audio availability. Localized transcripts are separate
  text files. The catalog and browse catalog have independent release
  lists. This is not an all-locale generation descriptor, and the indexes
  do not bind ordered transcript or command identity to an Audio snapshot.
  The staging tree is source evidence, not a live-site activation check.
- Audio main `42d4790bb9068e32a0c1fc47e4d0185babb92281` has the current
  website locale registry and validation tooling; no implemented publisher
  for this proposed all-locale app snapshot was found in that tree.
- The current app’s `OfficialTransfer.refreshCatalog` and
  `refreshGuideSnapshot` write separate optional cache files. The ordinary
  Refresh in `official_page.dart` replaces the audio inventory first and
  then updates the guide summary. That remains the separate existing audio
  refresh path. `_buildCatalog` groups recordings by function ID, so a
  new complete text-only function needs a real guide-only row rather than
  a fabricated OfficialAudio object. The current `_reviewedBrowseGuide`
  accepts the bundled guide only with matching pinned summary hash.
  `RegularFunctionTranscriptPage` uses PersonalDraftLoader events; that
  loader and OfficialTemplateIndex require exact provenance and timing.

### Required publisher and client gate (not an endpoint selection)

Before proposing network activation, Core and Audio need an approved
descriptor for one complete publication. It must identify descriptor schema
and reader version, bounded monotonically increasing generation, Core
revision, Audio revision, immutable path plus byte count and SHA-256 for
each supported locale, and an independently verified exact Audio inventory
receipt and its asset manifest proofs. The publisher must derive stable IDs
and ordered shared blocks from canonical sources; do not scrape rendered
HTML or infer commands from localized display cue text. Publish immutable
generation data before making the descriptor visible; only the explicitly
approved fixed first-party HTTPS origin/path can supply authority. Reject
off-origin or arbitrary redirects, untrusted schemes/ports, mismatched
revision and digest, oversized and timed-out responses, unsupported reader,
duplicate or missing locale, and stale generation. The cache must keep the
admitted descriptor and the exact verified Audio evidence necessary to
validate its references after a cold offline restart. Do not resolve old
locale recordings against an unrelated newest catalog.

Current v1 locale payload deliberately contains title, command IDs/display
and spoken cues, ordered transcript and verified recording references
only. It does not carry the full guide metadata/procedure, preparation
learning presentation, affirmation data, personal-session prompts or exact
timing required by every present regular app screen. Do not activate it
as a complete official locale pack. Final producer and reader must agree
on an explicit supported schema carrying these projections or keep them
as independently verified, same-generation objects. In particular,
transcript prose must never fabricate a personal recording timeline.
Reuse bundled receipt verification for the first baseline; do not label
the old private hard-coded 59/235/2556/783 count contract as a dynamic
publisher. Numeric limits still apply, but real additions should be
admitted by stable ID and validated ordered structure, not fixed counts.

On receipt, obtain one full coherent generation outside the managed
library write lease, then validate and atomically admit with the existing
exclusive store. Revalidate at cold startup against bundled and retained
official evidence; a corrupt/stale candidate may not replace last good.
The existing snapshot store is only app-private storage, not a trust
anchor against maliciously substituted local descriptors. Route-level
consumers must capture a single immutable snapshot at entry: Browse/search
(include text-only entries without recording claims), detail/guide,
canonical cue editor/My Morning, transcript and verified personal recorder
only where exact timing is supplied. Keep user content, saved IDs, learned
history, recordings and unrelated audio cache untouched. A failed locale
refresh must not undo the existing audio refresh or advertise translated
recording availability. Test same-build installed A→B, new text-only
function and cue/reader/recording path, B offline cold boot, malformed or
mixed C leaves B, source-authority and transport failure, prior-generation
fallback and existing English text/behavior unchanged on each filesystem.
Do not enable a runtime or announce downloadable pack support based on
these carried host tests alone.


## Read-only v1 route projection (source-only)

`OfficialLocaleReadingProjection` captures one already admitted
`OfficialLocaleSnapshot`, using one exact locale and one independently
verified Audio inventory resolver. It concretely projects the safe subset
of v1: ordered function rows (including text-only functions), searchable
title/cues, stable-ID details, ordered resolved source paragraphs, and
original `OfficialAudio` offers. Capture verifies each offer's Audio
revision, function, asset, edition, and language against its reference,
and an unavailable or cross-revision offer rejects the whole projection.
It never reconstructs an offer from a locale reference. It keeps reading
locale distinct from recording locale, even if both are English; current
canonical text is not attributed to an older audio recording. A new
route can capture a newer generation; an open route cannot mix it with
the old one. Existing shipped English and its existing product routes
are not changed.

`official_locale_reading_projection_test.dart` exercises independently
supplied synthetic Audio offers plus the 59→60 real parser/store shape,
captured A vs coherent B and rejected C, immutable detail/search/command
identity, text-only rows, and wrong-inventory/edition/language rejection.
This is a host test of reusable route data, not an installed or activated
route. There is no new menu, UI selector, publisher trust, network path,
or recorder path. 

Core PR #91's private source-generation receipt verifies all 15
component identities, exact revision and bytes, with separately pinned
English components, but deliberately denies publication, recording,
and authored timing authority. Its raw Preparation inventory and guide
/event evidence are not an agreed runtime schema. Do not treat the
read-only v1 projection as full locale availability: it lacks guide
description/procedure/category and cue roles, historical evidence,
affirmations, resolved Preparation Learning and exact personal snippet
timing. My Morning persistent rows still use their verified role and
source fingerprint. The existing bundled/verified routes remain
authoritative. Final runtime integration needs a genuinely admitted
full companion generation with these fields and exact recorder timing,
then all actual product routes sharing the same generation, followed
by same-build installed offline checks.
