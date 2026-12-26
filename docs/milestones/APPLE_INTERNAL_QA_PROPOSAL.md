# Proposed Apple internal QA admission (not authorized; no readiness change)

**Status:** This is a proposal and a credential-free toolchain help probe. No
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
