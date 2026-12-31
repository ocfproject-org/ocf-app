# Draft: automated verified Apple TV Store distribution

**Verified Store delivery, once per build number.** The protected workflow now permits only the reviewed 1.0/362 candidate, and only with the explicit upload switch. Future verified builds must use fresh build identities and exact evidence through the same supported workflow; the one-use reservation is not a one-time feature. The completed private signed proof remains immutable evidence. Its
source, native Simulator/device evidence, exact environment and profile receipt
are pinned together. A first-attempt protected-main dispatch must match the
reviewed control and product commits; no PR can use signing credentials. The active workflow matches the reviewed upload template. Actual signed proof passed; physical TV testing is separate and this change neither creates credentials nor submits the app for review or public release. The distinct
`OCFTVDistribution` unsigned proof and `OCFTVProduct` development target are
unchanged. `OCFTVSigned` is a separate archive-only project, referencing the
same Swift code, resources, icon assets and native audio engine, and includes
the no-store target's exact common Release settings but overrides signing only.

## Actual identity, missing facts and authority

Current intended app record `6852250373`, bundle `org.ocfproject.ocf`, team
`B4N594FPL6`, platform `TV_OS`, marketing version `1.0`, editable state
`PREPARE_FOR_SUBMISSION` and `AFTER_APPROVAL` have been reported as independently
read back by the supervisor. The supervisor independently verified the exact version record and
processed TV build history; pending upload GET returned HTTP 403 and is
unknown, never empty. Private signing proof run 53016062898 verified the actual archive and exported IPA for build 362. The separately reviewed internal signed-payload privacy evidence is pinned; this is not approval of a Store privacy questionnaire or review submission. No upload reservation yet.
No new app record or platform may be created by this lane. A build number is
not allocated until authoritative processed TV build history plus the immutable one-use ledger have
been checked; available pending history is checked for conflicts, and a specific scope mismatch is recorded as unknown. The previous unsigned proof's `0.0.2/2` is synthetic and never
an upload candidate. No iOS or Mac build number is substituted.

Required, owner-approved, main-only dedicated environment:
`apple-tvos-store-autonomous`, exactly one deployment branch rule `main`,
no routine manual review approvals after explicit standing owner approval,
no admin bypass, and no tag / PR / wildcard branch access. The supervisor has
reported this environment and the existing ACTIVE TV-specific profile verified;
its actual environment and branch-policy IDs and independent provider receipt
are pinned in the signing-only policy. Keep existing iOS/Mac environments and
secrets unchanged. The protected workflow requires `workflow_dispatch`,
canonical repo, protected `main`, exact control and reviewed product SHA,
first attempt, and `APPLE_TVOS_STORE_SIGNING_ENABLED=true`; upload additionally
requires `APPLE_TVOS_STORE_UPLOAD_ENABLED=true`. Those flags are not set here.
A supervisor's automated verified-release orchestrator may dispatch exact
admitted candidates after these gates; never dispatch a generic moving head.

Required secrets *names* only (no values accessed here):

| Secret | Admission |
|---|---|
| `APPLE_DISTRIBUTION_P12_BASE64`, `APPLE_DISTRIBUTION_P12_PASSWORD` | Potentially reuse existing **Apple Distribution** certificate/private key only if authorized transfer to dedicated TV environment and its exact valid certificate is in the actual TV profile. No Mac installer or Developer ID cert is applicable. |
| `APPLE_TVOS_APP_STORE_PROVISIONING_PROFILE_BASE64` | **TV-specific** Apple-issued active `TVOS_APP_STORE` profile, exact explicit app ID/team/cert; do not assume an iOS profile or development/ad-hoc profile works. Account Holder/Admin may need to create it using the existing App ID and approved distribution certificate. Do not generate/revoke certs automatically. |
| `APPLE_UPLOAD_KEY_ID`, `APPLE_UPLOAD_ISSUER_ID`, `APPLE_UPLOAD_P8` | Existing authorized Developer or App Manager team upload key, with exact app/version/group/processed-build reads. A typed scope mismatch on only pending uploads is supplemental unknown evidence, not a missing key or an empty list. All other permission failures stop. No additional key requested without demonstrated need. |

In the separately reviewed control commit, pin `profile-provider-receipt.json`
using the actual independently verified provider receipt fields `profile_type`,
`profile_state`, `profile_uuid`, `provider_profile_id`, `bundle`, `team`,
`certificate_sha256`, `cms_sha256`, `provider_bytes_identical: true`,
`platform: ["tvOS"]`, and UTC `expiry`. Do not copy the CMS, profile content,
certificate or private key into source. Match `provider_profile_id` in policy
and hash the exact nonsecret receipt bytes. Pin `privacy-review.json` (reviewed exact candidate
source, version resource, app/platform/version and privacy-manifest digest,
status APPROVED) in the upload review. The historical source-only privacy and build receipts are preserved, while the actual signed-payload review is pinned for upload only; unknown pending history is not empty.
The CMS profile is decoded and checked for expiry, exact app/team/UUID,
platform, App Store rather than development/ad hoc, cert byte digest and
expected authorization. The actual archive and exported IPA signature leaf,
actual embedded profile and actual entitlement plist are then inspected again.
App Store packages cannot be installed directly on an unregistered TV; use
an authorized TestFlight flow for the physical device gate later.

## Proposed stages, all fail closed

1. First, re-run the actual device archive and Simulator gates from #550 and
   #547 in the **same** credential-free protected-main candidate run against
   the exact reviewed candidate commit. Historical PR proofs do not constitute
   the same-source admission. The canonical candidate workflow preserves the
   original branch-scoped workflows, executes the TV fixture/offline native
   audio gates, unsigned archive, and native device + real Simulator remote
   regression. Both hosted jobs, source SHA, artifact digests and unsigned
   receipt digest must agree. Admission downloads the exact bounded native
   evidence archive (the screenshot archive is substantially larger than the
   small unsigned receipt) and checks the four passing remote tests, all 33
   required screenshot routes, actual PNG geometry and per-image SHA-256,
   independent product witness and exact source. It does not extract or
   publish assets. Signed candidate source and control commit must be protected
   main ancestors. The actual main-only environment and existing protected
   tag ruleset 30564774 are checked, never modified.
2. Private signed proof: no upload API keys are exposed. Isolated hosted
   arm64 Xcode 26.5 / SDK 26.5, native static engine built with Labs off.
   Temporary keychain, one approved certificate, exact dedicated TV profile,
   manual signing, no automatic provisioning. Build exact TV device archive
   and inspect archive signature/entitlements/profile/resources/platform,
   then Xcode export an App Store Connect eligible IPA without updating build
   number, and inspect exported IPA again. A nonsecret digest receipt only
   is kept, never `.ipa`, `.xcarchive`, private logs, certificates or profile.
   Private credentials and temporary state are removed even on failure.
   **Actual native signing and IPA export passed** in protected run 53016062898; the exact private receipt verifies archive, exported payload and profile. The upload workflow still verifies actual `altool` tvOS support and validation before one transmission.
3. Upload mode requires a separately reviewed exact private signed proof
   success, run/job/step identities, artifact and receipt digest. Reconcile
   GET exact app, `TV_OS 1.0` version ID/state, tester-group auto-assignment
   policy, complete processed builds and available pending upload history. The separately reviewed upload policy may select `OPTIONAL_EXACT_SCOPE_MISMATCH` in the existing exclusive-uploader lane. Only the exact typed scope denial becomes `EXACT_SCOPE_UNAVAILABLE`; do not treat it as empty or override any known collision, malformed data, unrelated denial or unresolved immutable burn. The
   current shared-record iOS/Mac groups may require separate review if they
   have automatic access to all builds. No group modification by this lane.
4. Reserve build once via exact immutable `refs/tags/ocf-apple-ledger/v1/tv-upload-app-6852250373-1.0-<build>`
   direct-blob canonical row, independent readback and no update/delete/push
   force. A credential-free writer is separate from Apple credential jobs.
   Reject any existing/higher burn, and block if a lower burn has no valid
   matching provider result. Every reservation consumes that number even if
   cancellation, validation failure, network ambiguity or processing delay.
   Resolve previous unknown outcomes independently before allocating another
   number. Never retry consumed build or delete ledger entries.
5. Rebuild, sign, export and verify exact reviewed product again; only then
   actual provider validation. Recheck exact immutable reservation, IPA
   digest immediately before one transmission. Provider history is checked immediately before actual validation; do not mistake a new provider validation-created pending row for a competing upload. Apple validation must actually succeed; a known duplicate or ambiguous result consumes the one-use reservation and stops.
   Accept upload success only after GET confirms exact build, `VALID`, actual
   `APP_STORE_ELIGIBLE` audience and not expired. Timeout/denial/nonzero/unknown
   is unresolved, never a reason to repeat upload. No tester assignment, Store
   review submission, publication, or modification of Apple version settings.
   A later verified release orchestrator can advance independently reviewed
   physical TV remote, audio, full-screen visuals, accessibility, native icon
   focus/parallax, five-language screenshots/metadata and final regulatory
   gates, not infer them from a signed upload.

The workflow cannot run from a PR. The exact activation review pins the previous private proof and the current controls; only after protected-main review may the upload flag be enabled for the exact candidate. Complete processed history, available pending history, final signed-payload review and one-shot provider validation remain required. Do not bypass the separate final public Store
submission gates or alter other platform lanes.

## Credential-free candidate proof dispatch (after protected-main merge)

Run from an authorized repository supervisor, not from the candidate PR.
Obtain the exact protected main commit the supervisor reviewed (a normal merge
commit, not a branch SHA), verify the branch still points to it, and dispatch
the read-only candidate proof. For example:

```bash
repo=ocfproject-org/ocf-app
reviewed=REPLACE_WITH_EXACT_REVIEWED_MAIN_SHA
test "$(gh api "repos/$repo/branches/main" --jq .protected)" = true
test "$(gh api "repos/$repo/branches/main" --jq .commit.sha)" = "$reviewed"
gh workflow run apple-tvos-protected-candidate-proof.yml -R "$repo" --ref main -f reviewed_product_sha="$reviewed"
```

Verify the actual new run is `workflow_dispatch`, branch `main`, attempt 1,
and exact `head_sha=$reviewed`. Require all three named jobs
`source-checks`, `unsigned-archive`, `product-native` to complete successfully,
not merely a successful workflow with skipped jobs. Retrieve and independently
verify both immutable artifacts `tvos-distribution-unsigned-archive-evidence`
and `tvos-native-product-evidence` (sizes/IDs/SHA-256, run association,
expiry, exact receipts). Use the same run ID and same candidate/source SHA
for both proof bindings in `policy.json`; do not pin different runs or an
older but similar product. The synthetic unsigned archive uses `0.0.2/2`
and never reserves a Store build; an actual upload build is selected only
after provider history/ledger verification. If a hosted runner cancels before
execution, a fresh exact reviewed dispatch is necessary because attempts
other than 1 cannot admit. This workflow never accesses signing credentials,
Apple endpoints, protected signing environments, or any upload mechanism.
After successful exact evidence, prepare and review a separate **proof-only**
signed control change, leaving upload disabled.

## Official references

- [TVOS_APP_STORE profile type](https://developer.apple.com/documentation/appstoreconnectapi/profilecreaterequest/data-data.dictionary/attributes-data.dictionary)
- [App Store profile creation roles](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)
- [Apple TN3125: provisioning profiles](https://developer.apple.com/documentation/technotes/tn3125-inside-code-signing-provisioning-profiles)
- [Xcode archive and distribution](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases)
- [Apple manual export options](https://developer.apple.com/documentation/xcode/customizing-your-distribution-method)
- [Apple supported upload tools](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds)
- [Read all builds](https://developer.apple.com/documentation/appstoreconnectapi/builds)
- [Read all build uploads](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-builduploads)
- [Read existing app store versions](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-appstoreversions)

## Source fixtures (no network/credentials)

```sh
python3 -m unittest discover -s packaging/apple/tests -p 'test_tvos*.py' -v
bash -n packaging/apple/tvos-release-draft/signing.sh tvos/distribution/check-signed-context.sh
```

These fixtures exercise exact synthetic policy, immutable tags, wrong versions,
profile semantic rejection, actual entitlement checks and API response logic.
They are not evidence of a genuine Apple certificate, valid provisioning profile,
physical TV, valid signed archive, accepted upload or account permissions.
