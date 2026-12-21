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
