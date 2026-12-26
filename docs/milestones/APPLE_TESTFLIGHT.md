# OCF Apple signing and TestFlight preparation

**State at the first verified delivery (December 26, 2026):** the exact
production iPhone Alpha.294 (marketing version `0.1.0`, build `294`, bundle
`org.ocfproject.ocf`) passed signed archive, profile, signature, receipt and
native runtime checks. [The exact autonomous upload](https://github.com/ocfproject-org/ocf-app/actions/runs/52006261908)
completed with App Store Connect processing `VALID` and audience `INTERNAL_ONLY`.
Internal TestFlight eligibility still requires the outstanding France
export-compliance documentation (`MISSING_EXPORT_COMPLIANCE` observed after
processing; France distribution is confirmed, with ANSSI documentation and
Apple determination outstanding); an accepted upload is not a tester invitation or installation.
No public iPhone App Store listing, external distribution, physical device
acceptance, or signed macOS Store package is claimed. The credential-free
[exact production archive proof](https://github.com/ocfproject-org/ocf-app/actions/runs/52004679981)
passed all 59 real native audio exports and five-language native checks.
The ordinary unsigned preview/Simulator lane and private signed delivery remain
separate. A fixture pass, skipped job or unsigned app is not signed-build evidence.

## Current autonomous internal-only delivery

The dedicated `apple-autonomous-qa.yml` route is the actual authorized internal
delivery path. Its separate environment `apple-internal-qa-autonomous` is
restricted to protected canonical `main`, with no admin bypass and no recurring
human deployment reviewer under the separately approved standing internal-only,
exclusive-uploader policy. This does not alter the shared `apple-testflight`,
public/external iOS, Mac Store or notarization holds. Credential capabilities
remain environment-only; never expose values, move them to repository-wide
secrets, or permit pull request jobs to access them.

Both `APPLE_AUTONOMOUS_QA_ENABLED` and `APPLE_AUTONOMOUS_QA_UPLOAD_ENABLED`
default to disabled and are enabled only for an exact admitted delivery or
reconciliation; retire the flags at the terminal boundary. The manual protected
workflow requires the exact reviewed workflow SHA, independently reviewed and
published product SHA, next unused build number and canonical nonsecret receipt.
It verifies current same-tree required checks, immutable public tag and frozen
notes, actual exact no-secret native device archive/provenance, scoped Apple
provider history and standing policy. It atomically appends attested immutable
reservation and upload-intent records before credentialed signing; only a
separate read-only or proven no-send reconciliation is allowed for an ambiguous
attempt. Never replay an allocated build number or retry an uncertain upload.
Only the verified internal-marked export can be uploaded in the credentialed
ephemeral job; there is no public IPA artifact. Read back exact Apple processing
and audience before reporting success. Keep public/external submission and
Tester eligibility/compliance separate. See the [standing policy's historical
design and actual admission evidence](APPLE_UPLOAD_AUTONOMY_REVIEW.md).

## Historical/legacy owner-approved setup reference (not the autonomous route)

1. Establish the membership and app identity. Check for an existing membership,
   team and app record first. Standard Apple Developer Program distribution
   normally costs USD 99 annually. An individual enrollment uses the account
   holder's legal seller name; it is not a way to choose an alias. Confirm the
   intended public bundle ID before creating the explicit App ID and the matching
   App Store Connect record. The historical unsigned preview iOS app uses
   `org.ocfproject.ocfPreview`; the workflow does not assume this is the public
   identifier. The current production app record uses `org.ocfproject.ocf`. Do not create a second App ID or substitute the preview identity. Account agreements and new public submission actions remain separately governed.
2. Have the Account Holder or Admin issue or reuse an Apple Distribution signing
   identity and create an **App Store Connect** iOS profile for that explicit
   app, team and certificate. Do not use a development, enterprise or registered
   device/ad hoc profile. The signing private key is held outside GitHub as an
   encrypted backup. A personally owned Mac is not required: the owner can
   generate a protected private key and matching PKCS#10 CSR with OpenSSL,
   obtain the matching certificate in the Apple portal, then package the
   certificate and private key as a password-protected PKCS#12. Protect the
   password separately; back up the key, certificate and profile out of band.
   Track expiration and rotate/revoke only through an authorized handoff.
3. For the separate held legacy path, configure a canonical-repo GitHub environment named `apple-testflight`
   **before adding any secrets**. Allow the `main` branch only, require a
   trusted human deployment reviewer, prevent self-review when a second
   authorized reviewer is available, prevent administrator bypass, and protect
   `main` against unreviewed updates to the workflow or its scripts. Audit any
   other workflows that can reference this environment. Don't add these secrets
   as general repository or organization secrets. If the required protections
   cannot be put in place, leave the workflow disabled and credentials absent.
4. Set `APPLE_BUNDLE_ID` and `APPLE_TEAM_ID` to the verified values (environment
   variables). The environment secrets are
   `APPLE_DISTRIBUTION_P12_BASE64`, `APPLE_DISTRIBUTION_P12_PASSWORD` and
   `APPLE_PROVISIONING_PROFILE_BASE64`. Supply single-line Base64 values for the
   binary files without pasting either representation into chat, issue comments,
   commit history or logs. Leave repos/forks and unsigned build jobs without
   signing access.
5. The held legacy route requires the repository variable `APPLE_SIGNING_ENABLED=true` only after those
   safeguards and the exact source acceptance evidence have been independently
   checked. Dispatch from protected `main` with the approved full SHA, a
   three-field marketing version (for example `0.1.0`, not a prerelease slug)
   and the next unused increasing positive build number. The approval reviewer
   must check those inputs against the approved release, not just approve an
   environment name. Default `upload_to_testflight=false` is a verify-only
   run; it does not make the IPA downloadable.

The workflow selects a standard `macos-26` ARM64 hosted runner and explicitly
selects Xcode 26.5 build 17F42, the toolchain used for the unsigned runtime
evidence below. It stops before loading credentials if that Xcode, iOS SDK 26+
or CMake is unavailable. The app's current deployment minimum is iOS 15.0.
The pin is not a claim of current App Store admission. Check Apple's current
submission requirements and the runner image, then re-verify the exact app,
Flutter revision and dependency lock before any account-enabled run.
Use a standard public-repo runner; there is no larger runner or separate cloud
purchase or enrollment in this work.

## Separate legacy upload authorization

The following notes describe `apple-testflight.yml`, not permission to enable a second uploader or alter the dedicated autonomous controls above.


Leave repository variable `APPLE_UPLOAD_ENABLED` unset by default. Only enable
it when an explicit TestFlight delivery is authorized. Requesting upload and
enabling the repo flag are both required. The environment reviewer then sees
the exact dispatch SHA and intended upload when approving this same job. App
Store Connect upload and signed IPA are kept in the same ephemeral runner job,
not handed through a public Actions artifact. A protected environment does not
make an artifact or Actions run log in a public repository private.

For the documented `altool` Team-key path, set environment secrets
`APPLE_UPLOAD_KEY_ID`, `APPLE_UPLOAD_ISSUER_ID` and `APPLE_UPLOAD_P8` using a
dedicated **Developer-role** App Store Connect team key. The Account Holder
must have approved API access first; Account Holder/Admin can generate a team
key. A team key has access across apps at that role; if other apps share the
team, explicitly review and authorize that scope first or keep the automated
upload disabled. Individual API keys instead inherit the user's app scope, use
a different JWT format, and cannot use provisioning endpoints. This workflow
does not claim the team-key `altool --apiIssuer` step supports individual keys.
The upload key never provisions certificates or profiles. Do not substitute a
full-access Admin key to solve an upload error.

The hosted job checks a single nonempty IPA, its ZIP integrity, expected app
identity and version, deployment target, the device binary and embedded Flutter framework architectures, exported native
audio symbols, SDK, signature,
approved embedded profile, matching leaf certificate, and entitlements before
calling Apple. It rechecks the IPA hash just before Apple's `altool` validation
and separate upload. A failure or interrupt may leave the remote outcome
uncertain; read App Store Connect before retrying. No IPA, raw tool log, P12,
profile, private key or raw entitlements are published as artifacts. The
runner removes private scratch, profile and temporary keychain after the job.
Public-safe evidence is limited to the workflow result, source/toolchain,
expected version, and verification digest. For private diagnostic handoff,
agree an appropriate access-controlled destination first; never enable shell
tracing or dump the signing logs to public Actions.

Record these states separately:

- **Signed**: exact validated IPA version, build, SHA-256, toolchain and run.
- **Upload accepted**: Apple upload command confirmed; not yet processed.
- **Processed**: App Store Connect displays the matching build with its real
  processing validity and audience. Test availability separately requires
  compliance and group eligibility; a processed build can remain blocked. No tester invitations, group additions, beta review
  submissions or public store release are performed by the workflow. Before
  upload-only use, independently confirm any internal TestFlight group
  auto-distribution cannot notify existing testers unexpectedly.
- **TestFlight available**: explicitly authorize group assignment; internal team
  testers first. External testers need beta metadata and the first build must
  pass TestFlight App Review. Public App Store submission and review are a
  separate approval and workflow.
- **Installed**: exact build on a named physical iPhone or iPad; Simulator evidence
  is recorded separately.

A generic GitHub IPA is not an unrestricted installer. An ad hoc IPA requires
pre-registered devices and an appropriate profile. macOS application
distribution uses a separate signing/notarization workflow, not an IPA.

## First physical-device acceptance

Record model, iOS version, tested build and pass/fail/not-tested separately. Test
both iPhone and iPad when the claimed target includes both.

- Fresh TestFlight installation, cold launch and re-open offline; verify
  settings are written locally and retained.
- Use nonprivate stereo audio: listen for actual left/right, then verify play,
  pause, seek, next, stop and the session/sleep timer's natural end.
- Verify audio continues as expected while backgrounded and locked, with correct
  lock-screen metadata and play/pause. Verify no unexpected resume while paused.
- Test Bluetooth versus wired audio, route removal/reconnect, a phone/Siri
  interruption, and output switching while playing and while paused.
- Check microphone permission prompt only on recorder use; exercise allow,
  deny and revoke, record a synthetic take, then replay/delete it.
- Pick/import and export a synthetic session through Files, include a cancelled
  picker/transfer and repeated import; force-quit/relaunch and confirm local data
  is retained and no playback starts unexpectedly.

## Unsigned evidence handoff

The separate manual **Apple unsigned preview artifacts** workflow packages
ordinary device, Simulator and macOS `.app` ZIPs, verifies their SHA-256 and
relaunches the extracted Simulator app. Its macOS launch is a process check,
not an acoustic-output test. The optional Simulator job downloads only the
exact published Access to Energy FLAC and proves same-container offline replay
with application HTTP denied. It retains structured receipts, not the FLAC,
raw system logs, signing material, or an IPA. Archives and receipts expire
after seven days; these are public CI artifacts, not private distributions.
The existing Windows and required-check configuration are unchanged.

Reference evidence on the tested source lineage:

- [macOS Application Support](https://github.com/ocfproject-org/ocf-app/actions/runs/48215484902)
  and [iPhone Simulator restart persistence](https://github.com/ocfproject-org/ocf-app/actions/runs/48218169980)
- [Hosted macOS CoreAudio/EOF and unsigned arm64 device compile](https://github.com/ocfproject-org/ocf-app/actions/runs/48215746345)
- [iPhone 17 Simulator verified pin and cold offline playback](https://github.com/ocfproject-org/ocf-app/actions/runs/48225197961)

Those runs verify the underlying source and runner paths, not a new execution
of these consolidated workflows. Personal re-signing on an actual device,
physical stereo/output level, background/lock-screen behavior, microphone
and file picking/export are separate checks. Neither personal signing nor
TestFlight delivery is part of the unsigned workflow.

## Evidence for this preparation

Credential-free Linux tests cover strict dispatch inputs, targeted Runner
configuration changes, invalid profile type/identity/expiry, signed IPA
identity and entitlements, and upload guards. Run:

```sh
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s packaging/apple/tests -v
bash -n packaging/apple/signing.sh
```

The actual iPhone .294 signed package and internal upload are verified as above. Native Mac Store signing and notarization remain held pending distinct actual archive/installer and review gates. Physical audio, background behavior and interruptions require real device tests.

## Primary references

- [Current SDK/upload targets](https://developer.apple.com/support/upcoming-requirements/)
  and [GitHub macOS image inventory](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md)
- [Apple program enrollment](https://developer.apple.com/help/account/membership/program-enrollment/),
  [distribution certificates](https://developer.apple.com/help/account/certificates/certificates-overview/),
  [CSR/OpenSSL equivalence](https://developer.apple.com/library/archive/technotes/tn2206/_index.html),
  and [App Store Connect provisioning profiles](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)
- [GitHub keychain signing](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications),
  [protected deployment review](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/review-deployments),
  and [public artifact download access](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/download-workflow-artifacts)
- [Flutter IPA export](https://docs.flutter.dev/deployment/ios),
  [App Store Connect keys and scope](https://developer.apple.com/documentation/AppStoreConnectAPI/creating-api-keys-for-app-store-connect-api),
  [Apple upload/processing](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/),
  and [TestFlight](https://developer.apple.com/testflight/)
