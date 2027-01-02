# Google Play closed Alpha automation (reviewed scope, upload flags disabled)

This is a held first-party OCF publishing workflow, not an APK/AAB release or
an assertion about current Play Console state. It does not create an app,
change tracks, testers, country availability, production rollout, reviews,
store listing, policy declarations, or the app signing key. The separate
ordinary GitHub Preview, Labs and desktop release pipelines are unchanged.

The existing Google Play upload identity is `org.ocfproject.ocf`. A historically
verified upload certificate has SHA-256
`bcdc7f1e52cd316eb1978017ea2ef05939f03bbec4fb1fc465f5ae666b21dc66`.
This is the **upload** certificate, not necessarily the Play-managed certificate
on installed APKs. Preserve the existing PKCS12 alias `ocf-play-upload`; never
reset a key to enable this automation.

## One-time account owner setup (keyless preferred)

The owner can choose an existing suitable Google Cloud project or create a
dedicated OCF project in [Cloud Console](https://console.cloud.google.com/projectselector2/home/dashboard).
No project, billing setting, or service account is created by this repository.
If Google requires billing, the account owner should review that separately,
not enable anything blindly. Use [Cloud Shell](https://shell.cloud.google.com/)
with the owner-selected project. The following is a template for the owner
to review and run **once** after replacing only PROJECT_ID. If the named
account/pool/provider already exists, inspect its existing configuration first
rather than replace or widen it. No service account JSON key is needed.

```bash
PROJECT_ID='YOUR_EXISTING_OR_NEW_OCF_PROJECT_ID'
PROJECT_NUMBER="$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')"
SA="ocf-play-alpha-ci@${PROJECT_ID}.iam.gserviceaccount.com"
POOL='ocf-github'
PROVIDER='ocf-play-alpha-main'

gcloud services enable androidpublisher.googleapis.com iam.googleapis.com \
  iamcredentials.googleapis.com sts.googleapis.com cloudresourcemanager.googleapis.com \
  --project="$PROJECT_ID"
gcloud iam service-accounts create ocf-play-alpha-ci \
  --project="$PROJECT_ID" --display-name='OCF closed Alpha CI'
gcloud iam workload-identity-pools create "$POOL" \
  --project="$PROJECT_ID" --location=global --display-name='OCF GitHub Actions'

MAPPING='google.subject=assertion.sub,attribute.repository_id=assertion.repository_id,attribute.repository_owner_id=assertion.repository_owner_id,attribute.ref=assertion.ref,attribute.workflow_ref=assertion.workflow_ref,attribute.environment=assertion.environment'
CONDITION="assertion.repository_owner_id=='355453981' && assertion.repository_id=='1481042039' && assertion.repository=='ocfproject-org/ocf-app' && assertion.ref=='refs/heads/main' && assertion.workflow_ref=='ocfproject-org/ocf-app/.github/workflows/google-play-closed-alpha.yml@refs/heads/main' && assertion.environment=='google-play-closed-alpha' && assertion.sub=='repo:ocfproject-org@355453981/ocf-app@1481042039:environment:google-play-closed-alpha'"

gcloud iam workload-identity-pools providers create-oidc "$PROVIDER" \
  --project="$PROJECT_ID" --location=global --workload-identity-pool="$POOL" \
  --issuer-uri=https://token.actions.githubusercontent.com \
  --attribute-mapping="$MAPPING" --attribute-condition="$CONDITION"

gcloud iam service-accounts add-iam-policy-binding "$SA" \
  --project="$PROJECT_ID" --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/projects/$PROJECT_NUMBER/locations/global/workloadIdentityPools/$POOL/attribute.repository_id/1481042039"

printf 'GOOGLE_PLAY_WIF_PROVIDER=projects/%s/locations/global/workloadIdentityPools/%s/providers/%s\nGOOGLE_PLAY_SERVICE_ACCOUNT=%s\n' \
  "$PROJECT_NUMBER" "$POOL" "$PROVIDER" "$SA"
```

The repository was created on 2026-12-02, after GitHub's 2026-07-15
immutable subject change. The actual repository Actions OIDC customization
readback confirms `use_default: true`, `use_immutable_subject: true`,
and prefix `repo:ocfproject-org@355453981/ocf-app@1481042039`. A legacy
name-only subject is rejected by Google's exact condition; the ID-bearing
subject above is intentional. If correcting an existing provider, update
only its attribute condition with the exact same checks and replacement
subject, rather than broadening the provider or changing GitHub's subject
configuration. See [GitHub immutable OIDC subjects](https://docs.github.com/en/actions/reference/security/oidc#immutable-subject-claims).

The two printed lines are nonsecret configuration. The workload provider
binds a durable GitHub organization/repository ID, exact protected branch,
workflow, and environment; other jobs, repositories, PRs and signers cannot
assume this service account through this provider configuration. The workflow
requests only the Android Publisher OAuth scope and a 900-second access
token, without saving a credentials file.

In [Play Console](https://play.google.com/console), open **Users and
permissions → Invite new users**, enter the printed service-account email,
and under **App permissions** select only Open Consciousness Functions
(`org.ocfproject.ocf`). Grant the two app-level permissions
**View app information (read-only)** and **Release apps to testing tracks**.
Do not grant account-wide access, production, tester-list management, store
presence, policy declarations, financial permissions, or Play App Signing
administration. No human user password or verification code is needed.
The service account must be invited/granted in Play Console, not merely
created in Google Cloud.

The existing Closed testing Alpha track is verified through the live API.
The Publishing overview is not observable through these release API reads;
its absence of unrelated draft/pending changes was not independently verified.
In response to this specific limitation the account owner explicitly
authorized proceeding with the closed Alpha attempt, not a statement that
the overview is empty. Keep the scope limited to the approved release edit. The initial automation only accepts the
actual built-in API track identifier `alpha` returned by the provider, not a
guessed label or a new track. If live inspection returns a custom identifier
or other status, stop for a narrow policy review. App-wide edits cannot prove
the absence of every unrelated listing/policy change. Once admitted, reserve
this dedicated service account for the OCF workflow and make manual Console
edits/uploads only after pausing automation and reconciling the ledger.
The provider invalidates edits on concurrent app changes.

## GitHub controls (prepared separately from Google)

[Environment settings](https://github.com/ocfproject-org/ocf-app/settings/environments)
must retain the verified `google-play-closed-alpha` environment
(ID 32221726028, exact main-only branch policy 72742411, admin bypass off).
No repeated per-run reviewer is introduced for the standing closed-test
scope; public/production scope remains separate and unapproved.
The immutable tag ruleset ID 30568725 applies to
`refs/tags/ocf-play-ledger/v1/**`, forbidding updates and deletions with no
bypass. The existing Apple/main rules are not changed.

Environment variables (not secret values):

| Name | Purpose |
|---|---|
| `GOOGLE_PLAY_WIF_PROVIDER` | Printed full Workload Identity Provider resource name |
| `GOOGLE_PLAY_SERVICE_ACCOUNT` | Printed dedicated service-account email |
| `GOOGLE_PLAY_UPLOAD_CERT_SHA256` | Verified existing upload-cert SHA-256 above |
| `GOOGLE_PLAY_UPLOAD_KEY_ALIAS` | `ocf-play-upload` |
| `GOOGLE_PLAY_KEYSTORE_TYPE` | `PKCS12` |

Environment secrets, copied from exactly the already-authorized existing
upload signer through a secure owner-approved process, never entered in
chat or tracked files:

- `GOOGLE_PLAY_UPLOAD_KEYSTORE_BASE64` — the existing PKCS12 bytes in base64;
- `GOOGLE_PLAY_UPLOAD_STORE_PASSWORD` — its exact existing password only.

No duplicate key password or separate service-account JSON secret. The
existing local PKCS12 file remains untouched. The migration helper may pipe
keystore base64 and the one password line directly into GitHub encrypted
environment-secret input, without exposing either on stdout/arguments,
shell history, logs, public artifacts or temporary plaintext copies.
The existing file-fed keytool/jarsigner password semantics must be retained.
Verify the resulting secret **names** and public certificate fingerprint only.

Repository flags are absent/off by default:
`GOOGLE_PLAY_INSPECTION_ENABLED`, `GOOGLE_PLAY_AUTOMATION_ENABLED`,
`GOOGLE_PLAY_UPLOAD_ENABLED`. After the source and exact protected workflow
are accepted, with only the inspection flag enabled, dispatch the workflow's
`inspect` mode. It authenticates through WIF, creates an ephemeral *own*
inspection edit, reads the actual track/code/status inventory, checks the lifecycle API, and reports only the requested Alpha and maximum visible code (not other track identities), then discards
that edit without a commit. This is not an upload or rollout. Confirm
actual access, track ID, current Alpha code and highest existing allocated code.

Actual protected-main inspection run 51983530637/job 160725269567 on
2afc1ed867027c7ff03d9e5ff7b4b748196290b4 succeeded after the owner corrected
the immutable GitHub subject condition. The keyless access and all four
read APIs succeeded; the existing `alpha` is completed/published with
active code 288, and the maximum visible allocated code is 288. No pending
release lifecycle was reported. The canonical nonsecret provider receipt
SHA-256 is `04d12e9273be5d848207791beb1a5be859067d2a8bfbaac068c37b07df9b795d`.
The own inspection edit was discarded successfully and all signing/upload
jobs skipped. The temporary inspection flag was retired. This is actual
provider baseline evidence only, not a release, upload or proof of unrelated
Publishing overview changes. The separate owner instruction explicitly
authorizes the attempt despite this limitation; the policy stores the
nonsecret digest of the private authorization record, rather than falsely
claiming a verified empty overview. If the provider detects a conflict,
stop; reject staged, pending, or nonpublished release states in preflight.
If the user
already has a draft or release in review, do not overwrite it.

Before admission, independently verify real hosted runner/source guards,
protected repository and environment IDs, and immutable ledger creation/
attestation/duplicate-ref/update/deletion behavior in a dedicated **disposable
equivalent test namespace**, not the permanent live ledger. Use an authorized
temporary rule with the same restrictions and separate fixture refs; retain
actual nonsecret receipt hashes and clean only owned test refs/rule afterwards.
The local bare-Git fixture is not a substitute for actual hosted protection.
The first hosted v1 annotated-tag REST/nested-ref experiment failed: a forced ref update to a differently annotated object at the same peeled commit was accepted. That adapter is forbidden. The v2 adapter uses direct canonical Git blob objects, a single `intent-<code>` or `done-<code>` component below the rule namespace, and Git transport rather than REST mutation. The actual isolated hosted v2 rehearsal passed run 51978660846/job 160709806509: exact branch-scoped attestation for two distinct valid blobs, raw unattested rejection, atomic creation, duplicate-not-new, forced Git update/delete denial, and REST blob/commit update/delete HTTP 422 denials with unchanged direct blob inventory. Nonsecret proof receipt SHA-256 `91afe7f9573e3b132f0853f94dca076755932daffa2ef39f544c35ba6f640fb2`; only temporary rule and refs were subsequently removed. This is equivalent storage capability, not actual Play access or upload.
Populate `packaging/play/policy.json` with the exact observed Alpha and maximum allocated baseline codes, the verified canonical-Git-blob-v2 storage witness and policy only after the actual owner-approved
standing scope, provider baseline and hosted protection receipts are verified;
keep the repository upload flags off until all prerequisites are satisfied.
Do not create a disposable probe inside the permanent live tag namespace.

## One constrained initial .289 handoff

The owner requested that CI handle the already-built .289 test release instead
of manually uploading it. This is a single explicit bootstrap, not permission
to select arbitrary older products. The held exact public descriptor
`packaging/play/bootstrap-candidate-289.json` binds the original main product
source, ordinary frozen tag, release ID, original successful run, exact AAB
artifact ID/SHA, frozen notes and required CI checks. Initial policy was unadmitted with `bootstrap: null`. Actual WIF inspection
confirmed a lower allocated code, the existing closed Alpha state and no
pending release lifecycle; the owner acknowledged the unobservable overview
limitation and authorized proceeding. The exact descriptor is now copied
into reviewed source, while repository upload flags remain disabled until
protected merge and controlled delivery.
A manual `deliver` dispatch may then use **only run 51975847735** while the
separate current writer workflow is on protected main. The old product
source must be an ancestor of that current control source. The candidate
and immutable ledger bind both source identities; the workload attestation
always refers to the current protected writer, never to the old product source.

The workflow extracts the exact public product source archive from the .289
commit, checks the packaged locale and notes against those bytes, and runs
manifest/resource/split checks against the same product scripts. It does not
masquerade the new main control source as .289 or rebuild another product.
The previous private .289 AAB handoff remains a verified private binary;
if CI signs the same validated unsigned payload with the existing upload
certificate, the signed envelope/timestamp and final SHA may differ, so report
the actual signed SHA, never claim byte identity to the earlier private file.
No public signed AAB transfer is required.

The first .289 reservation requires an empty valid ledger, provider maximum
strictly below 289, exact approved baseline and no draft/in-review ambiguity.
Until a successful .289 completion is bound in the immutable ledger and
confirmed by the provider, automatic newer product delivery is held. Once
complete the ordinary current-main release path resumes, with the same
provider exclusivity and strict monotonic checks. No same-code retry or
replacement is permitted.

## What a future enabled release does

### Exact-main completion barrier

A reviewed PR check can be green while its eventual merge has a different tree
because other PRs landed first. Both ordinary UI and documentation workflows
therefore also run on protected-main pushes, excluding Markdown changelog-only
reconciliation. The original release run has an independent, credential-free
completion barrier when both Play automation switches are enabled. It waits up
to 35 minutes for every actual required GitHub Actions check on its *exact*
commit, using the latest paginated inventory and current branch protection
requirements. Missing or running checks remain pending; failed, ambiguous,
wrong-source, wrong-integration, malformed or timed-out evidence fails closed.
A superseded main source also stops. Desktop build, verification and publication
jobs do not depend on this barrier.

Only a successful original release workflow can trigger the existing protected
Play writer via its unchanged workflow-run event. The writer independently
rechecks protected current main, exact CI, release artifact and immutable
attestation/ledger prerequisites before any credential or upload step. There
is no second automatic dispatch, recovery upload, alternate writer, approval
bypass or change to historical ledger provenance. If a genuine release/CI
failure prevents original success, the lane stays held under its existing
recovery policy rather than publishing a stale or retried candidate.

### Intentional no-release reconciliation

A protected-main additive changelog and localized-history reconciliation is a
successful release *plan* with all producer jobs intentionally skipped, not a
failed Android release. Automatic Play admission independently replays the
existing exact first-parent reconciliation guard, checks the matching original
successful push event and uncached run metadata, requires the complete
plan-only job inventory (every other job wholly skipped), zero artifacts, and
no local or remote ordinary alpha tag at that source. Only that exact proof
permits a successful no-release receipt without a candidate. Every downstream
provider, reserve, sign/upload and finalize job requires a nonempty admitted
candidate. Explicit manual delivery stays strict. Missing, partial, malformed
or contradictory evidence fails closed; an absent tag alone never authorizes
a skip. This changes no provider credential, release writer or immutable ledger.

The actual additive merge `cb4ecdb707122a2e1daee46f9df8c76a0e81240e`,
release run `52152886438`, reproduced the failure in automatic Play run
`52152908416` before any provider action. The independent read-only proof
replays that exact first-parent history and GitHub metadata with the pinned
client; no run is re-dispatched and no provider is contacted.

### Ordered immutable release history

Concurrent original release runs previously froze notes before their older
versions published. That caused a correct Play admission hold: the published
Alpha.321 frozen in-app history omitted the eventually published Alpha.318,
Alpha.319 and Alpha.320 chapters. No published body or package can be repaired
by rewriting the old receipt. A new exact release must carry forward the
verified public chapters and matching locale records.

The ordinary release train keeps its deterministic tag reservation and does
not use a global concurrency group that cancels another pending run. Before a
new draft freeze, it waits (bounded) for every earlier reserved first-parent
tag to become public or have an independently observed terminal nonpublishing
original run. A successful run/publisher job whose public receipt is not yet
visible remains pending; a later targeted attempt cannot erase earlier
publication evidence. Both Git and REST exact tag inventories are reconciled.
A late original that has not frozen before a newer reservation is safely
superseded, without a draft or invented release chapter. Already-frozen
originals may finish their independently verified desktop work while the newer
freeze waits. A nonpublic retry cannot enter first publication after a newer
reservation, and neither an original nor a retry may first publish an older
chapter after a higher draft or public freeze. Already-public asset append is
unchanged.

Only the new draft may select the refreshed published baseline. Its exact
in-app history is checked against verified older public receipts before the
freeze, before first publication and at original workflow completion. A
terminal unpublished version remains an honest gap. The final checks neither
re-run the release nor alter an existing frozen body, any published chapter,
or its artifact. The immutable Play writer remains unchanged and independently
checks cumulative translations, provenance, ledger and provider state.
Historical pre-activation workflows cannot acquire these new source guards
retroactively; do not rerun old unpublished release workflows after a newer
freeze. If any external legacy publication changes history before the new
completion or Play admission, the existing exact checks hold rather than
guessing or rewriting. Chart-only reconciliation continues to skip releases.

1. A successful original protected-main **App release candidates** run queues
   the automatic workflow. A manual dispatch can explicitly identify a current
   exact original successful run when no reservation exists, never a retry of
   a previously reserved build. The control refuses moving main, arbitrary stale products,
   nonordinary tags, unverified required CI, mismatched source/PR tree,
   unverified draft release, expired artifact or wrong SHA. Other ordinary
   GitHub release machinery is unchanged.
2. The exact same-run ordinary unsigned AAB archive is fetched by artifact ID
   and rehashed. The app's packaged changelog, locale receipt/native ABI
   libraries, translations and source pins must match the source/release
   receipt. No independent source rebuild can silently change the payload.
   Beginning with ordinary Alpha.305 (protected main
   `13bcee90f621c73879d25f3e86388e05e267c689`), all four in-app note
   packs are materialized from the exact frozen English history and the
   immutable product's reviewed source packs. The Play admission gate
   independently re-derives every byte using the same product-bound
   staging verifier, rejecting raw, stale, missing, duplicate or changed
   localized packs before signing. A missing feature translation may
   only be supplied by an exact whole reviewed chapter receipt in
   `release-notes/localized-chapters.json`. Previous releases and the
   separately pinned .289 bootstrap keep their original source-copy gate;
   a later ordinary product cannot downgrade to it.
3. Release notes use the exact frozen English chapter and matching localized
   notes. Current Play codes are en-US, es-419, pt-BR, fr-FR, zh-CN. If the
   complete per-language bullets fit 500 Unicode characters, all are sent.
   For longer entries, a version-bound human-authored compact pack may provide
   complete concise coverage (the provisional .289 example binds the exact
   prospective English fingerprint and is not a release claim). If no pack
   exists, the algorithm keeps an aligned selection of whole already-reviewed
   bullets, marks that the complete notes are in the app, and records indices
   omitted. No mid-sentence truncation, automatic translation service,
   fabricated note or English fallback. For staged products any optional
   compact pack is read only from the immutable product source. The legacy
   pre-Alpha.305 missing-version Play-metadata projection (not available for
   staged products) is the exact canonical maintenance-only English chapter: use the
   already vetted .280 maintenance translation records in the exact packaged
   history, verify each of four record hashes and the frozen English source
   fingerprint, then substitute only the new version identity in a memory-only
   Play metadata record. Its receipt explicitly records that it is not embedded
   in the app and binds the target and template fingerprints plus translation
   record hashes. Edited, feature, fix, different-title, or partial present
   target entries cannot use this projection; they require complete exact
   localized note records. When supported app locales change,
   update the exact regional mapping before admission. Full app/GitHub
   history is never rewritten.

   For staged ordinary candidates, the Play metadata projection is cumulative
   from the last **completed attested Play ledger** record, not the immediately
   preceding desktop release. The public admission job verifies all completed
   historical ledger records and exact published first-parent release chapters
   between that predecessor and the candidate, including late publications and
   gaps in version allocation. It compares the entire published chapter with
   the staged in-app English source and validates all four exact localized
   records. Optional channel exclusions are read from the immutable source of
   each historical chapter. Exact maintenance-only chapters are not user-facing
   features; duplicate bullets are omitted only if all five language strings
   are identical. Every remaining applicable bullet must fit in all five
   languages. When complete cumulative coverage exceeds the 500-character
   limit, stop **before reservation** for reviewed complete compact coverage;
   do not drop a feature, truncate, or send a false maintenance notice.
   Existing legacy bootstrap/earlier compact and projection behavior is unchanged.

   The candidate receipt carries the exact cumulative predecessor source/code,
   reviewed chapter and channel scope fingerprints, selected and skipped
   version/index pairs, and final Play notes digest. The existing reserve and
   delivery ledger checks bind that predecessor to the actual provider's
   current closed-Alpha code and immutable completed ledger maximum. Any
   discrepancy or unavailable public attestation stops safely. The protected
   workflow definition and previous ledger identities are unchanged; the public
   read-only attestation retrieval uses the existing verifier. The delivery
   job independently re-derives the same cumulative receipt before signing.
   A previously published TV feature cannot disappear merely because the
   next uploaded build's own chapter is maintenance-only.
4. Provider preflight reads all tracks, bundles/APKs and release lifecycle
   states. The existing Alpha baseline must be one completed AAB with a
   monotonic greater new code; no staged, draft, halted, pending review,
   rejected or ambiguous release. The exact provider maximum and Alpha code must equal the admitted initial baseline plus prior completed ledger records; unexpected external allocations or missing current codes stop the train. The next step records a protected,
   attested, unique version intent **before** signing/upload. Separate writer
   jobs cannot assume the Google identity because they have no protected
   deployment environment; the credentialed job has no content-write token.
5. Exact existing upload PKCS12 is decoded in a mode-700 owned temporary
   directory, signed once, deleted, and independently verified. Java jar
   verification checks each payload entry against the exact historical
   certificate, and payload member hashes must match the original unsigned
   AAB. Actual manifest identity, no direct installer permission, native
   resources, and four bundletool-derived split sets (ARM64/x86-64, API24/36)
   are checked using pinned bundletool 1.18.3 and build-tools 36.0.0. API23 and
   ARMv7 remain rejected. Disposable split keys are test-only. A signed AAB,
   signing key, provider token or credential file is never uploaded as an
   Actions artifact or published in a GitHub release.
6. Re-read actual remote state in a new edit and compare the preflight receipt.
   Upload the exact verified AAB once, require provider versionCode and SHA-256
   to match, update only existing closed Alpha with a completed single-bundle
   full-testing release and exact localized notes, preserve existing update
   priority, validate, and commit once. Specify the provider's
   `changesInReviewBehavior=ERROR_IF_IN_REVIEW`, never the unsafe default
   that cancels an existing review. No country/track/tester or production
   promotion calls exist. Distinguish accepted commit, lifecycle state and
   actual tester availability. Store only a nonsecret provider receipt.
7. Append an attested completion bound to the exact prior intent and signed
   SHA. The next release requires prior completed evidence and actual provider
   state to agree. Any failed/uncertain attempt leaves its immutable intent
   unresolved unless the exact pre-sign terminal proof below succeeds; never
   blindly re-upload, re-edit, re-sign or re-commit a reserved code, even if an
   API reports a retryable error. Inspect the actual provider/edit/run first
   and require independent resolution for any ambiguous outcome. A changed
   control workflow requires ledger continuity review. Flags can be disabled
   immediately without altering provider state or older receipts.

### Proven pre-sign reservation recovery

The protected release operator must wait for both the ordinary candidate run
**and its matching Play delivery run** to reach a terminal state before merging
another source change. A successful candidate run alone is not delivery success.
The runtime main/intent recheck remains mandatory, not a retry workaround.

On December 27, 2026, Alpha 341 reserved canonical intent blob
`ea7fd05a8b37ddd1a33218b3b2483f5ff27a6cf5` (SHA-256
`d5e43c9091c032ca448b122b85b8abedaf740fd6e348ae4d8aec6f11601c6450`),
release run 52158336039, delivery workflow run 52160744975, writer/source
`3bb9b153cd980f54c49eaafbfd734b856fddbba7`. The attempt-one API shows a
terminal failure; admit, preflight and reserve succeeded, delivery step 4
failed, all six later tooling/signing/token/commit steps were skipped, cleanup
succeeded and finalize was skipped. No signing or Play edit commit occurred.
The actual canonical intent was independently verified against GitHub SLSA
attestation with the pinned CLI; no done-341 record exists.

The ledger reader recognizes this narrow shape as `PLAY_BURNED_NOT_SENT` only
when every canonical remote ref and attestation is valid, exact historical
workflow provenance and attempt-one identities match, the complete six-job
inventory matches, and the exact delivery step inventory proves signing and
provider commit were skipped. It re-reads the terminal run identity after the
proof. Unknown workflows, cancellations, absent/ambiguous job evidence,
bootstrap intents, mismatched or incomplete steps and any later signing or
provider attempt remain unresolved and fail closed. There is no new mutable
record or invented provider completion. Every intent remains an immutable
reservation, so 341 is never retried or reused. The highest accepted done
record (338 in this incident) remains the notes/provider predecessor; the fresh
provider preflight still must independently agree with 338, and all existing
provider lifecycle and exact protected-main checks still apply. A different
actual provider allocation holds delivery, rather than advancing by inference.

The exact workflow continuity migration is old blob
`a6073565b6ec0b31506929b5f46ba6bff1baac63` to #558 new blob
`2c1e9af756f14d1f71df5ade460010489f88a8d5`. The diff only added the verified
automatic no-release receipt branch and candidate-presence job conditions;
signing, verification, token, provider commit and cleanup steps are unchanged.
Attestations continue binding each historical writer SHA, not current main.
A further workflow change still requires a new explicit continuity audit.

## Sources

- [Google Play Developer API setup](https://developers.google.com/android-publisher/getting_started)
- [Google Cloud workload identity federation for deployment pipelines](https://docs.cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines)
- [GitHub workload identity federation security](https://docs.cloud.google.com/iam/docs/best-practices-for-using-workload-identity-federation)
- [Play Console app permissions](https://support.google.com/googleplay/android-developer/answer/9844686)
- [Play API Edits transaction](https://developers.google.com/android-publisher/edits)
- [Bundle upload and hashes](https://developers.google.com/android-publisher/api-ref/rest/v3/edits.bundles)
- [Track release semantics](https://developers.google.com/android-publisher/api-ref/rest/v3/edits.tracks)
- [Actual release lifecycle](https://developers.google.com/android-publisher/api-ref/rest/v3/applications.tracks.releases/list)
- [Commit and explicit in-review behavior](https://developers.google.com/android-publisher/api-ref/rest/v3/edits/commit)
- [Release note limits](https://support.google.com/googleplay/android-developer/answer/9859348)
- [Supported app listing locales](https://support.google.com/googleplay/android-developer/answer/9844778)

### Distinguish accepted delivery from current availability

The Android Publisher [commit endpoint](https://developers.google.com/android-publisher/api-ref/rest/v3/edits/commit)
accepts a specific edit, not an immediate tester installation guarantee.
The closed Alpha publisher explicitly uses `changesNotSentForReview=false`
and `ERROR_IF_IN_REVIEW` so it requests normal publishing without displacing
an existing review. Never retry a possibly executed upload or commit.

The [release lifecycle endpoint](https://developers.google.com/android-publisher/api-ref/rest/v3/applications.tracks.releases/list)
reports lifecycle separately from [edit track status](https://developers.google.com/android-publisher/api-ref/rest/v3/edits.tracks).
A completed edit track is not itself publication proof. Lifecycle lists are
bounded at 20 and exclude obsolete releases. The [lifecycle enum](https://developers.google.com/android-publisher/api-ref/rest/v3/applications.tracks.releases)
distinguishes pending, approved, rejected and available states. Immediately
after a successful commit, repeat only the exact Alpha lifecycle GET in a
bounded observation window (four reads at most). The raw state, UTC observation
time, attempt count and error classification accompany the separate commit
acceptance receipt. Raw NOT_SENT immediately after commit is not a current
manual-review instruction: report review not yet confirmed. A provider
published observation refers to the exact version and track, not proof of a
physical device installation. If the observation read is denied, ambiguous,
incomplete or temporarily unavailable, retain the confirmed commit receipt;
publication remains unverified. A process interruption or uncertain commit
still requires the immutable intent reconciliation procedure, never a retry.

For subsequent checks, use the existing protected inspection context, with its
existing authorization and only when no uncertain own edit would be affected.
It reports Alpha build-specific lifecycle observations and timestamp without
exposing unrelated track identities. Unreadable or incomplete lifecycle
reports may yield an unknown `pending_release_exists` and an incomplete
maximum code; do not treat those as clear preflight or assume the release is
unpublished. The upload preflight remains strictly blocked unless all relevant
provider lifecycle data is observable and published, along with all existing
allocation, signed payload, intent and baseline gates. Fresh exact owner
Console evidence can correct status communication for that build and track,
but cannot waive any automated release gate. Do not commit owner screenshots,
personal data or temporary credentials into the repository.

The official [Play Console permission reference](https://support.google.com/googleplay/android-developer/answer/9844686)
describes app-scoped read-only app information and testing-track release access.
The lifecycle API documents the same Android Publisher OAuth scope already in
use; it does not identify a separate per-endpoint Play Console grant. If a
lifecycle GET returns HTTP 403, check the existing service account's app-scoped
read-only/testing grants and the endpoint access with Google. Do not grant
production release, administrator access or unrelated apps as a workaround.
If the existing narrowly scoped grants are present and access remains denied,
report the exact Alpha/non-Alpha read failure as an access blocker, not a
request to send another release for review. No new access is granted by this
source change.

For an authorized one-time diagnostic, first verify the immutable ledger has no
unresolved intent and ensure no other Play delivery is running. The existing
workflow's `inspect` dispatch is available on protected `main` only when the
repository variable `GOOGLE_PLAY_INSPECTION_ENABLED` is explicitly true. If it
is disabled/absent, enable that exact temporary diagnostic flag only with the
release operator's authorization; do not alter provider access or existing
upload flags. Then use:

```sh
gh workflow run google-play-closed-alpha.yml --repo ocfproject-org/ocf-app \
  --ref main -f mode=inspect
```

Read the resulting inspection output and restore the previous inspection flag.
The inspection performs only its own ephemeral edit read/discard and lifecycle
GETs using the existing keyless identity. The Alpha row supplies its own
`lifecycle_error`, and `non_alpha_lifecycle_error_counts` distinguishes denied
reads on other tracks without revealing track names. If either is denied,
preflight still holds. A clear inspection alone does not authorize delivery:
all ordinary immutable candidate gates must still pass.

### Dormant independent lifecycle reader (design only; no new credentials)

Routine availability checks must not use the inspection edit or the delivery
concurrency group. Google's
[concurrency rules](https://developers.google.com/android-publisher/concurrency-considerations)
say a new same-user edit invalidates the earlier active edit. GitHub's
[concurrency behavior](https://docs.github.com/en/actions/concepts/workflows-and-actions/concurrency)
also permits pending runs to be replaced by newer runs in a group. Even an
inspection that discards only its own edit is therefore unsuitable as a
periodic status mechanism.

The new `packaging/play/lifecycle_status.py` is **dormant source only**:
it has no CLI, active workflow, credential acquisition, dispatch, scheduler,
edit creation/discard, ledger write or release approval path. Its reader has
a single fixed HTTPS GET (redirects prohibited), outside Edits, for
`org.ocfproject.ocf/tracks/alpha/releases`; it cannot send another API method or
choose a different track. The pure receipt/evidence path requires the exact
build's immutable attested intent/done pair and original successful writer run,
including the original unchanged-workflow check. The provider GET matches the
requested build, never a neighboring build or latest release name. A later
unresolved intent does not make this read unsafe; it still blocks the normal
uploader. An absent, ambiguous, capped, rejected, pending or denied result
must not become a positive publication assertion. A time-stamped positive
provider observation means available on the track at that time, not a
verified individual device installation.

A future activated status-only worker requires separate reviewed admission:
- Separate protected-main workflow path and concurrency group, with an
  independently scoped **read-only** app identity; no shared uploader
  concurrency key, credentials, upload flags, signing keys or write permissions.
  Never turn the existing WIF condition into a wildcard or reuse upload access
  in the reader. The current WIF provider explicitly pins the existing
  `google-play-closed-alpha.yml` path and environment; a different path will
  not work under that condition. A new reader identity/permission is not
  authorized or provisioned here. Google documents the existing
  `androidpublisher` OAuth scope, not a separate OAuth status scope; actual
  app-scoped read-only endpoint access requires provider verification. No
  production or administrator permission is acceptable as a fallback.
- Retain the exact uploader workflow and ledger untouched. Changing that
  workflow's concurrency expression or dispatch modes would also change
  its historical workflow blob; the existing ledger deliberately rejects
  such a change without independently reviewed migration evidence. Do not
  relax that check or run the old inspection periodically instead.
- Before requesting the reader token, independently verify repository and
  immutable organization/repository IDs, protected `main`, current reviewed
  SHA, exact status workflow path, trusted runner/environment and first
  run attempt, exact accepted build receipt via `accepted_from_verified_ledger`.
  GET only, using one bounded read and no Edits. No upload or ledger writes.
  Any later upload must still pass the original all-track preflight.
- Proposed separate concurrency key: `ocf-google-play-alpha-lifecycle-read`.
  A future read-only check can be dropped/coalesced without cancelling a
  pending delivery. Do not activate any scheduler or status workflow from
  this document.
- Preserve nonsecret status receipts with exact immutable accepted receipt
  SHA-256, build, package, track, source, signer/digest and observation UTC.
  For durable evidence, retain exact bytes and independently verify an
  authenticated status workflow artifact/attestation on retrieval. Pin the
  separate reviewed workflow path, digest, repo, protected source ref and
  trusted hosted runner; no unverified incoming JSON, local status file or
  public tag should establish past availability. Attestation/storage
  provisioning and retention need explicit separate review; this source
  prototype does not write any such record.
- The evidence reducer `summarize` deliberately has no default history
  verifier. It keeps the last authenticated positive observation alongside
  the new observation; current absence is not proof the build was never
  available. The lifecycle list excludes obsolete releases, capped at 20.
  Old publication evidence must remain labelled historical and must not
  set current availability. Owner-provided Console evidence may correct
  a private status report but must not be inserted as a machine-attested
  receipt or copied into source.

This design has no live authorization or provider proof. The existing
one-time protected inspection remains the only admitted manual diagnostic;
keep it disabled between narrowly authorized uses and never use it while a
delivery or unresolved edit could be affected.
