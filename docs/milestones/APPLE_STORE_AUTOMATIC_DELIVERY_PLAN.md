# Standing automatic Apple Store delivery (source design; not enabled)

Michael wants automatic Store build delivery for verified ordinary releases,
not a new one-time setup for every build. This does not authorize public app
release, App Review submission, adding testers, private meditation/audio/Sources
promotion, or changing the existing Play Alpha audience.

## Existing delivery and current gap

- Play already consumes the successful original main `App release candidates`
  run via `google-play-closed-alpha.yml`, validates its exact frozen public
  release and same-run unsigned AAB, signs and uploads to existing Alpha using
  immutable allocation. Do not add a second Play route.
- iOS/macOS standard public Store 1.0 routes currently require manual dispatch
  and exact product/control binding. Their production gates remain held until
  actual native/privacy/identity/signing evidence is reviewed. The current
  one-shot upload-policy candidate pin is useful for first admission but must
  become standing platform capability after initial qualification.
- tvOS remains its own admission and signing work. Do not add it to this
  planner until its real eligible Store route is verified and reviewed. It
  must not delay ordinary iOS/macOS delivery.

## Minimal standing route

1. After initial genuine platform qualification (native tests, signer and
   processed eligible first Store build), replace the per-build upload policy
   candidate pin with a reviewed standing scope for that exact platform/app,
   marketing series 1.0, immutable/exclusive delivery authority, current
   reviewer/environment, privacy/feature admission and baseline. Keep a
   platform-specific off switch. The normal required environment reviewer
   remains; no duplicate human approval for every release source.
2. Use one protected-main credential-free workflow, triggered by successful
   `workflow_run` of `App release candidates`, with pinned checkout of its own
   protected default-branch control. Re-fetch actual original run, previous
   immutable tag and frozen published release, same-run public history check
   and existing product qualification. `public-store-delivery-plan.py` models
   this without side effects. Metadata-only runs are a no-op. No artifacts
   or executable code from an untrusted workflow-run source should execute.
   Actual origin must be original attempt 1, canonical repository and
   protected-main push, not fork/PR/synthetic dispatch.
3. Persist an immutable queue intent per platform and ordinary alpha build
   under existing immutable ref rules (different prefix from actual upload
   reservation). Record exact origin release run ID, source/tag, public release
   ID, platform, series and standing authority epoch. Atomic non-force create
   and independent readback; duplicate event is a no-op, contradictory record
   fail closed. Queueing one platform must not depend on another.
4. Independently advance each platform in increasing build order on event,
   terminal delivery event, and a bounded recovery check for lost events.
   Keep earlier unresolved sends blocked for that platform; other platforms
   continue. Do not rely on GitHub concurrency alone: it may replace a
   pending run. Persist a dispatch-intent before invoking the one approved
   existing workflow, then record the actual returned run ID (GitHub REST
   workflow dispatch response with explicit version supporting run details).
   Unknown response: observe exact run title/source/inputs, do not send a
   second dispatch automatically. Use the GitHub workflow token's documented
   workflow_dispatch exception, contents read + actions write for the sole
   dispatch job; no Apple secrets. Queue ledger writers separately need only
   contents write and actions read.
5. Extend normal iOS/macOS workflow dispatch inputs with
   `origin_release_run_id`. The downstream admission must independently
   recheck the immutable queue/dispatch record and actual original release
   source/tag/frozen receipt before staging. Derive candidate source and
   build from that receipt; do not use latest release or current main product.
   Keep manual exact pin route for expressly approved recovery. If protected
   control has advanced, a standing-mode source gate can accept the verified
   earlier first-parent published product without confusing its bytes with
   later control changes; the archive remains exact original product and
   all control helpers remain exact protected reviewed control. Current
   metadata-only source drift allowlist stays for the manual path until this
   standing case is reviewed and tested.
6. Existing per-platform immutable one-use upload allocation ties actual
   current run/attempt, source/control, platform, build and standing authority.
   Verify actual previous queue/ledger history and existing owner reviewer,
   sign and verify the exact product/package; normal provider validation once,
   reverify signed hash/reservation, then one send. No duplicate on retry.
   A processed VALID / APP_STORE_ELIGIBLE result is actual eligibility, not
   merely altool acceptance. Pending or unknown response retains its consumed
   allocation for read-only reconciliation. A proven never-started provider
   step allows an independently reviewed next higher build without reusing
   old identity. Previously unresolved burns remain explicit.
7. Build selection/attachment to the already existing editable truthful
   Store draft is a separately authorized scoped metadata operation. No
   review submission, automatic public release, or beta assignment. Record
   provider processing, eligibility, attachment, encryption/metadata state
   separately. An Apple Store build is not a physical-device acceptance claim.

Each platform must still satisfy actual privacy/resource/content admission
on its own exact product: held private meditation recordings, Sources links/
credentials and unreleased assets are not part of this public release route.
Do not enable any admission merely because the pure fixture passes.

Official GitHub transport references:
- https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow
- https://docs.github.com/en/rest/actions/workflows?apiVersion=2026-03-10

## Source-only connector now prepared

The dormant connector and workflow template live under `packaging/apple/`,
not active Actions workflows. The standing policy ships false/disabled.
`public-store-delivery-queue.py` uses immutable queue/intent/send-start/dispatch/
no-send/terminal refs and actual canonical direct blob readback. No Apple
credential access is present. It supports:

- `enqueue` only on exact original successful `workflow_run` event,
  plus `catch-up` from actual published ordinary release inventory and exact
  original release run; cancellation before B's enqueue does not lose B.
- `plan PLATFORM`, `recover PLATFORM`, and `send PLATFORM BUILD ATTEMPT`
  under the exact disabled-by-default protected queue context. The one-time
  send-start ref is created before the dispatch POST. GitHub REST v2026-03-10
  returns the run ID directly. Ambiguous dispatches are reconciled only by
  exact trusted workload title, protected source and actual returned/observed
  run identity; absence is not a retry authorization.
- `prove-no-send PLATFORM BUILD ATTEMPT` requires actual prior protected
  worker terminal status and explicit skipped send step, no send-start ref.
- `verify-downstream PLATFORM BUILD INTENT_SHA` runs in the exact existing
  protected uploader before its own one-use upload allocation. Add inputs
  `origin_release_run_id` and `delivery_queue_intent_sha256` and corresponding
  environment values to those reviewed future workflows, plus the exact run
  name printed by `title()`. Preserve the manual nonqueue path separately.
  For standing operation, separately review origin-verified first-parent
  source admission under current protected control instead of loosening
  source checks for unverified manual dispatch.
- `record-terminal PLATFORM BUILD FILE` and automatic `recover` require
  the actual downstream workflow to produce an attested canonical
  `provider-terminal.json` in artifact
  `ocf-apple-public-store-terminal-<actual run ID>`, only after actual
  `VALID / APP_STORE_ELIGIBLE` processing. Connector checks exact job,
  run/intent/source, package hash, audience and attestation. ZIP content is
  read as bounded inert JSON, not extracted or executed. No terminal
  artifact means unresolved; no leapfrogging. Upload acceptance without
  processed eligibility remains held and can be independently reconciled by
  the existing scoped provider observer after genuine review.

Current source-only tests cover duplicate original event, cancellation before
send, ambiguous POST and read-only reconciliation, conflicting platform
isolation, disabled activation, exact released source proof, three-release
A/B/C overlap (including missing B enqueue and restart), and terminal
attestation required before advancing. The actual protected queue workflow,
standing policy, downstream input/title/receipt integration and live real
first eligible platform evidence remain **not activated**. No public Store
submission or approval bypass is authorized.


## First eligible Store deliveries and standing implementation (2027-01-01)

Actual signed/validated/uploaded first builds: iOS 362 and macOS 362, both
Apple `VALID` / `APP_STORE_ELIGIBLE`, selected in their 1.0 drafts; tvOS 364
is `VALID` / `APP_STORE_ELIGIBLE` and selected. Those are genuine Apple
readbacks, not synthetic results. The standing scope is only ordinary
verified release builds 365 onward; no old build numbers will be reused.

The three-platform queue now consumes the same protected ordinary release
origin, validates exact immutable intent in each existing uploader, and
uses the same proven signed distribution path. A queued TV build runs the
actual native product/simulator acceptance on its exact source before
protected signing, instead of demanding a redundant separately signed
private package. Existing TV profile and privacy baselines are verified;
any changed privacy declaration requires review. TV's historical 362/363
no-send evidence and 364 successful upload allocation remain immutable.

All queued uploaders emit a bounded, canonical, attested receipt only after
provider `VALID` / `APP_STORE_ELIGIBLE` and exact verified signed hash.
Upload-only observation may recognize the existing editable or active
review train; it never changes a selected review build. A released 1.0
train requires a newly authorized marketing version rather than blindly
retrying. Existing signing environment review requirements remain intact;
no automatic reviewer impersonation. Activation requires repository switches
and exact protected-control merge. Uncertainty or delayed processing blocks
only its platform; never send the same consumed identity again. Further
native acceptance and App Review submission are separate from upload.


## Alpha.379 publication-origin correction and current product parity hold

The exact original main push run 53193046959, source
`cc9e718b54310b6b5128740a0347ab3253715cf8`, published release 506880554
(`v0.1.0-alpha.379`) with verified desktop assets and frozen notes. Its final
`Confirm complete immutable published history` job 164737373915 was skipped:
the ordinary release graph contains intentionally skipped optional/fixture
jobs, and this final job lacked an explicit status condition to avoid implicit
`success()` ancestor propagation. Actual read-only replay of the protected
Apple planner rejected the origin as `Ordinary published release proof
missing`. Queue 53197927419 failed its enqueue step; all three exact `Send
exact queued Store workflow once` steps were skipped. No dispatch, allocation
or provider upload is implied by the successful dispatcher job conclusions.

The final history job now uses the same non-cancelled explicit dependency
status pattern as ordinary desktop publication, requiring actual successful
plan, freeze and publication. It still rechecks the exact current published
receipt and every prior immutable chapter. The queue independently requires
exact successful original-attempt plan, tag reservation, frozen notes, desktop
verification, desktop publication and history jobs, exact tag commit and
public frozen notes. A failed unrelated candidate does not block an already
verified ordinary publication. Cancelled/retried origins or a failed, missing,
skipped, foreign or ambiguous required job are not accepted. A metadata-only
no-release reconciliation remains a no-op. The old skipped .379 origin is not
retroactively treated as successful by this source change.

The earlier first Apple upload receipts and standing authorization are distinct
from feature-complete product qualification. All three per-platform
`product_parity` anchors in the standing policy deliberately remain null
(held). The owner's current request is to complete ordinary guided
visualization and approved audio Sources parity before further Apple review;
no older deficient Apple package is to be queued or uploaded automatically.
For each platform independently, one protected reviewed activation after actual
native/product acceptance must set `qualified_source` to the genuine exact
qualified first-parent product, `minimum_build` to its actual first eligible
published release build whose exact lightweight tag resolves that qualified
source (not an estimate), and `receipt_sha256` to the actual
reviewed parity evidence. Preserve the earlier exclusive uploader authority
and minimum bound. No synthetic or guessed activation record. Every eligible
subsequent ordinary release on that verified first-parent lineage is then
automatically considered without new per-build user approval. Applicable
platform-native package, signed hash, provider eligibility and immutable
one-use allocation checks remain mandatory; a successful origin alone does
not authorize signing, an uploader bypass or review submission. A held
platform does not block another qualified one. Catch-up never queries or
allocates old deficient builds below the reviewed platform parity floor, so an
older unqualified/skipped origin cannot poison the eligible queue.

This patch is source-only release control; the existing exact no-release
control classifier scope is extended solely to these reviewed bytes. Reconcile
its exact base against any intervening main release-control changes before
protected merge; never repin, sign or upload a deficient prior release to work
around a history failure.
