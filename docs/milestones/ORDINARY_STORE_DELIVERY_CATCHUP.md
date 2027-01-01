# Standing all-store delivery catch-up (source-only; not activated)

Existing Apple iOS/Mac queue, Play Alpha writer and TV candidate proof/signing
lanes remain independent. No new app, package, track, public release or review
submission. Held meditation/Sources content remains outside ordinary product.

## Google Play

The current `google-play-closed-alpha.yml` already automatically consumes
original successful main release workflow runs, signs the exact same-run
unsigned AAB and delivers to existing closed Alpha. Do **not** replace it
until the existing ledger continuity migration is independently reviewed.
GitHub workflow concurrency can replace a pending run: a queue/recovery scan
uses immutable published tag/receipt and exact original successful
App release candidates run; the exact original unsigned AAB job and unexpired
artifact are mandatory. Never substitute a newly reconstructed artifact
or generic latest release.

Use `ordinary-store-delivery-seams.py` to classify the exact missing release
against the existing attested `packaging/play/ledger.py refs()` and
`validate_history()` without Google mutations. Same-build valid done receipt
is already delivered. Same-build intent remains consumed even if independently
proven never sent. A later actual immutable intent bars lower builds
permanently (classify higher accepted, higher burned or higher unresolved
distinctly); a later complete provider-code observation also bars lower
build. No lower delivery should be dispatched after a higher allocation.
Unknown prior intent or active existing writer is a real hold. No replacement
writer or new closed track. Provider baseline, monotonic preflight and
cumulative notes use the existing ledger's accepted predecessor, not a
consumed-but-unsent number. A superseded lower build may contribute actual
released notes to a later approved cumulative delivery, never a lower upload.

Current Play `admission.candidate_scope` and `ledger.record` require ordinary
source == writer; their only historical exception is the exact initial .289.
A recovered earlier ordinary release under later protected main therefore
needs a new separately reviewed scope, not a relaxed ordinary check. The
disabled `packaging/play/recovery_scope.py` and policy template implement
exact verified origin/source/tag/artifact/release+writer+queue/run ownership,
no equal/higher immutable reservations, actual history/prior verifier, and
new schema3 only for `ordinary-catchup-v1`. Actual existing schema2 validator
remains delegated byte-for-byte (ordinary still rejects source != writer).
The new scope binds original artifact SHA and immutable recovery intent
digest. Existing accepted/burned records remain immutable.

Required reviewed integration before setting recovery policy admitted:

1. Keep existing Play automatic workflow unchanged until audited controlled
   activation. Recover only missing exact original release runs, with one
   durable per-platform dispatch intent (do not put extra queue refs inside
   the strict existing Play intent/done ledger namespace). Use existing
   writer once via `mode=deliver`, `candidate_run_id`. Preserve its immutable
   provider reservation and no competing writer check. New dispatch input/
   context must distinguish exact verified recovery queue intent from ordinary
   manual deliver. On unknown dispatch response observe existing run instead
   of repeating POST. Current-main exact ordinary direct automatic remains.
2. Refactor existing `admission.candidate` minimally so exact original
   source/CI/AAB/frozen release readback remains identical for an explicitly
   invited recovery candidate. Call the disabled recovery scope gate only
   after independent actual immutable queue/dispatch receipt verification;
   do not trust a raw flag or fallback to old run when ordinary admission
   fails. Product archive uses exact original source, writer uses current
   separately reviewed protected control. `requires_staged_notes` and
   cumulative predecessor treat new scope as ordinary post-bootstrap notes
   only after actual verification.
3. In existing ledger parser delegate historical schema2 to its unchanged
   predicate; new schema3 only through recovery validation. Build intent from
   verified actual origin/artifact and preflight using recovery_record;
   ensure same candidate fields/digest are rechecked before signing/send and
   copied into done receipt. Audit history/control continuity for new workflow
   file blob with exact previous audited workflow hashes and migration receipt.
   The disabled policy has no fabricated hashes. Preserve existing ordinary
   historical rows, attestation identity and burned-not-sent step contract.
   Extend burned-not-sent recovery to new scope only after actual exact
   workflow-step contract is separately reviewed (no generic failed-run
   override). Leave previous unresolved attempts blocked.
4. Original unexpired artifact/dependencies and exact actual source CI
   evidence must remain available. If not, record a genuine blocked outcome,
   no rebuilding or sending a lower alternate code. If higher number already
   consumed, record superseded and advance to next genuinely eligible release.

## TV_OS

Queueing a verified ordinary release does not establish native TV product
parity. Existing TV proof uses exact source, source/offline audio checks,
actual unsigned physical device archive and actual Simulator remote runtime
proof from one run. Its 0.0.2/2 archive is explicitly proof-only, not final
public 1.0 signed candidate. Final TV candidate must have fresh per-build
policy (exact source/build, actual native artifact/run/job digests, ACTIVE
TVOS_APP_STORE profile and final privacy review). Existing signed proof must
be actual exact source/build 1.0, with real signed artifact receipt and
protected environment. Reuse existing TV admission checks and one-use
allocation, not an iOS/Mac standing flag. No upload from unknown or merely
compiled proof. Current proof source must equal protected control; do not
dispatch an older source into a newer proof workflow and label it parity.

The source-only TV adapter can propose the existing credential-free native
proof only when exact source/control and proof absence are independently
confirmed. If a proof is running/completed/failed, report the real state rather
than duplicate it. Completed exact native proof awaits fresh policy binding;
then signed-only proof can be proposed if actual absence and route reviewed.
Only exact signed proof + reviewed upload admission + live actual evidence
and fresh allocation + no active competing upload allow proposing existing
TV workflow upload mode. Existing `check_policy` and `metadata` run in
read-only adapter, and must re-run in actual protected signer. If provider or
upload outcome unresolved, retain prior reservation; no retry. TV still needs
actual initial eligible delivery, and activation remains separately reviewed.

iOS/Mac remain covered by the separate source-only durable Apple queue and
per-platform standing scope. The cross-store seam is not a public rollout
or new scheduler. All stores independently progress by exact verified
candidate; a held TV proof or Play unresolved allocation does not block
other qualified platforms.
