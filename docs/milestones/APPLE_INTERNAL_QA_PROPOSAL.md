# Apple internal QA admission (owner-approved narrow QA purpose; no public readiness change)

**Status:** The initial proposal and credential-free toolchain probe are recorded below; the later owner-approved candidate implementation appears at the end. No
production hold, signing helper, repository flag, secret, protected environment,
release, or App Store Connect record is changed. A passing probe does not sign,
validate, upload, distribute or install an actual OCF application. The existing
public/external TestFlight, Developer ID and Mac App Store production holds
remain unconditional.

## Why signing Alpha.284 is not the shortcut

Published `v0.1.0-alpha.284` resolves to
`a0eb0d732fa7e0ae66e9a04dbb2458a790dc70e7`. Its iOS signing script can rewrite
the Release bundle identifier, but it predates the separate native production
marker, exact production locale payload/receipts, frozen notes staging and
packaged iOS privacy manifest. The Mac App Store workflow is absent. A valid
Apple signature does not cure this divergence. No re-signing an old Preview
artifact, registering the Preview ID as production, or substituting this source
for an admitted production candidate.

The current aggregate product source from #478 is
`95b3af4ffeff0c1271ad362bb05cac7218c0e696` (canonical merge
`7a03636a35942230899973713f9f9b57202d04ad`, identical tree). It includes actual
source and normal unsigned native parity work in #459, not just signing scripts.
Its hosted synthetic Mac App Store package rehearsal at
[run 51891229073](https://github.com/ocfproject-org/ocf-app/actions/runs/51891229073/job/160438389392)
verified the package geometry and terminal witness **on an ad-hoc synthetic app
and unsigned package**, not on the signed OCF product. Native provider and
transfer guards and previous actual normal package/startup rehearsals are useful
but do not establish end-to-end Files behavior. Actual OCF iOS Files UI selection
failed/incomplete in hosted testing while a reference provider/picker succeeded.
Scoped diagnostic work is underway. Do not classify this as a platform limitation,
claim acceptance, or silently disable the file feature as a workaround. Physical
Apple installation, audio, recording, native Files/retention and signed Store
processing are not yet verified.

## Two stages, separate admission and independent scope

### Stage 1 — credential-free exact-candidate admission and owner decision

1. Continue diagnosing the actual OCF Files route. Establish actual picker
   cancellation/denial, security-scoped URL lease lifetime, bounded verified copy,
   no overwrite/path escape, close/cleanup, managed storage isolation and no
   private content or diagnostic leak. Unknown crashes, unauthorized access,
   destructive behavior, corrupt imports or uncontrolled recordings are not an
   acceptable internal-testing exception. A merely incomplete UI observation
   must be distinguished by reviewed evidence from an unresolved product failure.
2. Retain exact protected canonical main source, actual published matching alpha
   version/build/frozen notes, approved `org.ocfproject.ocf`, isolated production
   data root, verified native markers and all locale files/receipts. Re-audit
   packaged privacy manifests and SDK reasons, scoped file grants, microphone
   consent/revocation and data isolation; no speculative declaration or broad
   entitlement. All normal package, dependency, native ABI, architecture,
   signature, profile, entitlements and exact content guards remain mandatory.
   No privacy or credential gate may be deferred to tester feedback.
3. Run a credential-free check of the pinned Xcode 26.5 (17F42) public export
   option and altool help. Apple documents an **Internal Only** distribution
   method for TestFlight. The current iOS export uses `app-store-connect` with
   `destination=export`, and the current native Mac Store route uses a custom
   verified `productbuild` package then altool. Neither unmodified path proves
   Apple-enforced internal-only eligibility. Public help can prove an option is
   advertised, not that its export packaging and eventual server-side flag work.
   Do not guess an upload CLI switch or declare a store package internal-only.
4. Obtain one explicit, source- and platform-specific owner approval before
   creating a reviewed admission rule for an internal-only QA candidate:

   > Permit a separately gated internal-only Apple TestFlight QA build once
   > exact source, privacy, identity, entitlement, and safety checks pass. I
   > understand that physical-device acceptance and the expressly documented
   > non-destructive functional observations may still be pending, and agree
   > to test with synthetic/nonprivate files only. No external testers, public
   > links, App Store review or release; existing production holds stay active.

   If the diagnostics show a real safety/data defect or unresolved native crash,
   stop admission until it is fixed. Missing physical-device hardware observations
   (stereo/channel routing, lock-screen and interruption, permission behavior,
   startup/persistence on named devices) are appropriate **post-install** QA once
   the preceding security/privacy checks pass. Such an exception is not a parity
   claim and is not for unsuspecting external users. Record exact residuals and
   tester/synthetic-data limitations; do not replace the existing blanket hold
   with an unconditional pass or configuration-only bypass.

### Stage 2 — separately reviewed internal-only candidate workflow (future PR)

- Create a separate candidate-specific admission check requiring exact reviewed
  source and frozen already-published matching alpha, marketing version `0.1.0`,
  positive unused build number from the actual Apple platform history, admitted
  platform and explicit internal-purpose authorization. All other sources,
  revisions, scopes, build numbers and absent evidence fail closed. A source
  change requires a new review; do not reuse a previously uploaded number.
- Retain both production readiness scripts (common and Mac Store) and all their
  external/public callers. Do not amend either to accept an environment toggle.
  A future internal workflow needs a distinct narrow admission guard and shared
  production-grade signing/package validators, not a way to invoke the held
  external signer directly with fewer checks. If internal-only export changes
  package format, demonstrate equivalent exact package/identity/entitlement
  verification on the shipped bytes before any real signing/upload.
- Keep separate default-off internal signing and upload configuration controls,
  canonical protected `refs/heads/main`, reviewed SHA equality, main-only
  protected `apple-testflight` environment, required Account Holder reviewer,
  no admin protection bypass, environment credentials supplied only to the
  required steps and no credentials in PR checks. Existing environment policy
  permits the actual owner reviewer; no new repeated secret-storage prompts.
  Never enable a flag to make an old workflow run.
- Verify actual Apple-enforced internal-only Xcode exporter for each platform
  on pinned runner, including package validation and exact digest. Do not upload
  a standard store-eligible package while describing it as internal-only. A
  standard store-eligible build restricted operationally to a manually managed
  internal group is a different exposure and would require separate owner
  approval; not proposed here. If the Mac native internal-only path cannot be
  verified, leave that lane held independently of iOS. The Mac Installer
  Distribution identity stays distinct from Developer ID/notarization.
- Before upload, confirm build numbering and automatic assignment settings in
  App Store Connect; ensure no unintended recipients. Keep the existing scoped
  Developer-role API team key only for authorized upload. Do not broaden it to
  Admin. For upload use explicit request + separate flag + owner environment
  approval, independently verify signatures, embedded official profile,
  identity/version/SDK/native ABI and exact tree/digest; Apple's current validation
  must accept the exact candidate before transmission. No public artifacts, raw
  signing logs, or certificates; always clean private runner paths/keychain.
- Signing-only is useful cryptographic verification, **not an installable
  handoff**: existing workflows delete IPA/PKG and intentionally expose only
  digest/status. A regular App Store IPA is not a generic sideload installer.
  Actual TestFlight install requires accepted upload, Apple processing, compliance
  answers and the verified internal-only indicator. Owner/App Manager must then
  separately assign only named authorized team testers to the internal group;
  verify no auto-distribution/public links. No external beta, App Store review,
  public release, or store submission. A true internal-only build cannot be
  promoted to the public App Store; later public release is a new admitted build.
- Record named physical iPhone/iPad and Mac models, OS, exact build/receipt,
  install, device playback/recording/permission tests, and known residuals. No
  silent substitute of Simulator or synthetic package for actual Apple hardware.

Existing main workflow inputs are `reviewed_sha`, `version` (`0.1.0`),
`build_number` (matching published alpha) and `upload_to_testflight`. Mac Store
uses `reviewed_sha`, `build_number` and `upload_to_app_store_connect`; marketing
version fixed `0.1.0`. Existing flags remain unset, and both holds precede
credential provisioning. These are **not instructions to dispatch either**.
An exact proposed internal workflow and consent would be independently reviewed
before making any protected change. One owner deployment approval per admitted
credential-bearing platform job remains necessary regardless of earlier consent.

Official Apple references:
- [Distributing your app for beta testing and releases](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases)
- [TestFlight overview (including native Mac)](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/)
- [Add internal testers](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/)
- [Add testers to builds (required role)](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-testers-to-builds/)
- [Upload builds (Developer allowed)](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)

## Authorized internal QA candidate implementation — 26 Dec 2026

Account holder explicitly approved both owner-only internal QA and separately
reviewed public testing/distribution. This satisfies the narrow purpose decision,
not a waiver of gates. Actual OCF scoped provider diagnostic
[run 51889759759 / job 160428182445](https://github.com/ocfproject-org/ocf-app/actions/runs/51889759759/job/160428182445)
(log SHA-256 `52f160a4718939a56875221c1011bc9cea042279044c6f465024444d5768bb2d`)
proved native Cancel, real provider selection and callback/staging, exact 24s
managed audio SHA/title/role, source removal and subsequent **normal untraced**
cold relaunch with playback clock 5→8, microphone denial/no draft and all four
locale cold persistence. Diagnostic import was traced, not ordinary untraced
integration acceptance. The run ended on FR→EN reset witness failure; no evidence
of destructive data mutation, privacy breach or product crash in this synthetic
path. Real positive microphone capture, broad backup/provider tests, physical
installation/acceptance, normal repeat and public readiness remain separate.

`.github/workflows/apple-internal-qa-ios.yml` is a separate initially disabled,
manual workflow with owner-only scope and fixed product commit `7a03636...`,
build `285`, version `0.1.0`. It also requires the exact approved canonical main
**workflow commit** (not the product tag), product ancestry, identical original
profile/signature validator blob and final published tag/release replay. A later
workflow merge cannot silently substitute product files or retag the released
commit. Source is archived from the approved product SHA in a disposable path;
public frozen notes/pinned locale staging is performed in its own exact source
worktree without credentials. Existing common and Mac Store hold files and
workflows remain unchanged. The only new signer flags are
`APPLE_IOS_INTERNAL_QA_SIGNING_ENABLED` and `APPLE_IOS_INTERNAL_QA_UPLOAD_ENABLED`,
which must remain absent/off until approved exact workflow and actual credential
use are separately authorized. The protected `apple-testflight` environment
retains the actual required owner reviewer and main restriction.

Credential-free pinned Xcode check at [run 51893404872](https://github.com/ocfproject-org/ocf-app/actions/runs/51893404872/job/160439864193)
verified the real `testFlightInternalTestingOnly : Bool` export option on Xcode
26.5 build17F42; no internal-only switch appeared in `altool --help`. Use the
actual Xcode option, then fail closed unless the **signed exported app** has
boolean `TFInternalTestingOnly == true` (never write that marker ourselves).
The existing original signature/profile/architecture/locale/frozen notes checks
are retained and the packaged privacy manifest must equal the audited source
plist. Exact signed IPA digest is rechecked before Apple validation/upload. The
read-only Developer API preflight checks exact app, build history (must be higher
and unused), no automatic group assignment and no active public link; ambiguous
or unavailable API data fails closed. After upload the read-only exact iOS build
query requires Apple's `buildAudienceType=INTERNAL_ONLY` and `processingState=VALID`;
unknown or incomplete processing is not permission to retry or assign testers.
No automatic group assignment, public links, App Review, or public release.
Private runner state and signed IPA are deleted even on failure.

The developer upload key cannot submit App Review or add the build to groups.
After processed internal-only confirmation, Account Holder/App Manager assigns
only Michael's authorized existing team tester to a manually managed internal
group; no need to expose Apple account credentials. The actual app's installation
and physical tests are distinct from upload success. Native Mac TestFlight remains
a separate future internal-only export/package verification; do not upload a
standard custom Mac Store package as if it were internal-only.

### Narrow pending-upload API scope exception (separate owner evidence)

Actual account-owner read-only queries verified the production app and live
build/group records using Apple-documented exact GET **query** scopes. The
pending-upload collection and relationship endpoints rejected the exact query
scope; the relationship returned `403 FORBIDDEN.REQUEST_DOES_NOT_MATCH_SCOPE`.
An inaccessible endpoint is not evidence that pending uploads are empty. No
API role escalation or unscoped fallback is used. The direct collection remains
primary; if successful, reject equal/higher builds even if any manual evidence
was supplied. Only the exact documented scope error tries the narrower
relationship, and its full successful result (plus read of each linked upload)
is likewise authoritative. A known upload with unavailable details, any other
error, missing/ambiguous/partial data, or collision stops admission.

Only when both respective documented endpoints return the precise
`403 FORBIDDEN.REQUEST_DOES_NOT_MATCH_SCOPE` can the separately approved,
**actual** Account Holder observation be used. In the owner's existing secure
App Store Connect session, open Apps > OCF > TestFlight > iOS > expand Build
Uploads > All Statuses. Confirm no equal/higher `0.1.0` build number at/above
`285` (including Processing/Failed/Complete) and no competing/manual/other CI
uploader. Record the actual UTC time. Do not claim this from unavailable API
or a prior stale list. The manual workflow's optional inputs must be blank
unless the actual owner provides that observation:

- `owner_pending_upload_observation` =
  `IOS|0.1.0|285|7a03636a35942230899973713f9f9b57202d04ad|<exact-approved-workflow-sha>|ALL_STATUSES_CLEAR|NO_COMPETING_UPLOADER`
- `owner_pending_upload_observed_at_utc` = actual `YYYY-MM-DDTHH:MM:SSZ` (strict,
  not future-dated, at most 30 minutes old immediately before upload).

The required protected environment reviewer verifies the factual observation
and same exact source/workflow tuple before approving. If queued/archive time
makes it stale, fail closed and clean the signed package; no upload. Do not
invent a timestamp or reuse a previous observation. There is no need for a
second API key or new general permission. The separate fresh owner observation
is not a new product-scope decision and only compensates for the specific API
scope defect on this candidate. The live automated exact app, built version and
beta-group checks still run before Apple validation, then repeat immediately
before actual upload to recheck the observation age and current state. Recheck
exact IPA digest again. Apple `INTERNAL_ONLY` + `VALID` confirmation remains
mandatory; no tester assignment or publication performed. No actual owner
observation has been recorded by this draft.

See [Apple scope matching](https://developer.apple.com/documentation/appstoreconnectapi/generating-tokens-for-api-requests),
[upload relationship](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-relationships-builduploads),
and [View build upload status](https://developer.apple.com/help/app-store-connect/manage-builds/view-builds-and-metadata/).
