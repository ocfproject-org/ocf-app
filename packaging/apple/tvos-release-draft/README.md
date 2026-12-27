# Draft: automated verified Apple TV Store distribution

**Source-only proposal.** This directory contains a workflow **template**, not an
active `.github/workflows` file. The policy defaults to `admitted: false` and
`upload_admitted: false`, with all unverified bindings null. No signing,
profile/certificate issuance, permission change, upload, tester assignment,
version submission or publication is authorized by these files. The distinct
`OCFTVDistribution` unsigned proof and `OCFTVProduct` development target are
unchanged. `OCFTVSigned` is a separate archive-only project, referencing the
same Swift code, resources, icon assets and native audio engine, and includes
the no-store target's exact common Release settings but overrides signing only.

## Actual identity, missing facts and authority

Current intended app record `6852250373`, bundle `org.ocfproject.ocf`, team
`B4N594FPL6`, platform `TV_OS`, marketing version `1.0`, editable state
`PREPARE_FOR_SUBMISSION` and `AFTER_APPROVAL` have been reported as independently
read back by the supervisor. **This lane has not queried them.** The exact
version resource ID is required in policy and rechecked against the live GET.
No new app record or platform may be created by this lane. A build number is
not allocated until authoritative TV history plus the immutable ledger have
been checked; the previous unsigned proof's `0.0.2/2` is synthetic and never
an upload candidate. No iOS or Mac build number is substituted.

Required, owner-approved, main-only dedicated environment (not yet created or
verified): `apple-tvos-store-autonomous`, exactly one deployment branch rule
`main`, no routine manual review approvals after explicit standing owner
approval, and no tag / PR / wildcard branch access. Its actual environment ID
and branch-policy ID must be pinned. Keep existing iOS/Mac environments and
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
| `APPLE_UPLOAD_KEY_ID`, `APPLE_UPLOAD_ISSUER_ID`, `APPLE_UPLOAD_P8` | Potentially reusable existing authorized Developer team upload key, only if its actual permitted scope and exact TV readbacks succeed. If scoped GET is denied, operator must obtain proper provider role/scopes or stop; **never** infer history absent from a 403. No new key requested without necessity. |

In the separately reviewed control commit, pin `profile-provider-receipt.json`
(nonsecret exact active provider profile type, state, UUID, bundle, team,
certificate/CMS SHA-256); pin `privacy-review.json` (reviewed exact candidate
source, version resource, app/platform/version and privacy-manifest digest,
status APPROVED); neither is fabricated or present in the disabled draft.
The CMS profile is decoded and checked for expiry, exact app/team/UUID,
platform, App Store rather than development/ad hoc, cert byte digest and
expected authorization. The actual archive and exported IPA signature leaf,
actual embedded profile and actual entitlement plist are then inspected again.
App Store packages cannot be installed directly on an unregistered TV; use
an authorized TestFlight flow for the physical device gate later.

## Proposed stages, all fail closed

1. First, verify immutable exact native archive proof from #550 and actual
   native product Simulator proof from #547 (or rerun if any playback/source/assets/privacy inputs change). The separate inactive `apple-tvos-protected-candidate-proof.yml.in` template enables future protected-main, credential-free rehearsal of **both** gates against the same exact reviewed product commit; it leaves the original branch-scoped workflows untouched. Actual GitHub run/job,
   both artifact checksums, unsigned receipt checksum and reviewed native source hashes
   must agree. Signed candidate source and control commit must be protected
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
   **Actual native signed target has not yet been executed.** Verify Xcode's
   export-options support, actual `Platform` spelling in the Apple-issued
   CMS, actual exported entitlement set, `altool --help` tvOS support and
   exact IPA contents in the real native proof. If these differ, inspect the
   actual evidence, revise conservative gates in a reviewed change, never
   silently weaken them. CMS platform is intentionally strict `['tvOS']`
   until real provider and native evidence verifies it.
3. Upload mode requires a separately reviewed exact private signed proof
   success, run/job/step identities, artifact and receipt digest. Reconcile
   GET exact app, `TV_OS 1.0` version ID/state, tester-group auto-assignment
   policy, complete processed builds and complete pending upload history.
   No fallback treating denied/paginated/incomplete history as empty. The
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
   digest and complete provider history immediately before one transmission.
   Accept upload success only after GET confirms exact build, `VALID`, actual
   `APP_STORE_ELIGIBLE` audience and not expired. Timeout/denial/nonzero/unknown
   is unresolved, never a reason to repeat upload. No tester assignment, Store
   review submission, publication, or modification of Apple version settings.
   A later verified release orchestrator can advance independently reviewed
   physical TV remote, audio, full-screen visuals, accessibility, native icon
   focus/parallax, five-language screenshots/metadata and final regulatory
   gates, not infer them from a signed upload.

This intentionally conservative draft cannot be enabled or run via a PR.
Activation requires reviewed template install under the canonical workflow path,
actual environment/permissions/secret bindings, actual provider/receipt facts and
real private native signed proof before the upload enablement. Do not bypass the
separate final public Store submission gates or alter other platform lanes.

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
