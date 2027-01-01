# Apple production release preparation (not yet release-ready)

The existing preview application identifier `org.ocfproject.ocfPreview` remains
unchanged. The separately confirmed proposed production identifier is exactly
`org.ocfproject.ocf` for iOS and macOS, matching the Android production namespace.
An account holder must confirm its availability and registration independently.
The production bundle must never use the preview identifier, data directory, or
locale receipt. The native app-data channel continues to derive its path from
the actual bundle ID inside the OS-provided Application Support directory; it
does not copy preview data. Production is release mode only and has a separate
native marker, exact canonical receipt, explicit Dart flag, and package ID.

## Protected delivery lanes

Both lanes must be canonical-repository protected main dispatches with the
exact `reviewed_control_sha` and separate `reviewed_sha` (published product),
with a separately approved GitHub environment. No flags should be enabled yet.
The current control is not relabeled as a published product. Its source gate
requires the exact direct Preview tag on protected main first-parent history,
and allows only the explicitly reviewed Apple control and copyright-only
metadata paths to differ. The existing credential-free stage executes inside
a detached product checkout and replays the actual published tag and frozen
changelog; the signed archive is produced from the same exact product SHA.
Source/control separation alone never admits signing or upload. The stage
reproduces all 25 localized and 5 English pinned files (English unchanged). Build number must equal that positive alpha number (1–9999) and the
marketing version for the standard iOS and Mac Store candidates is `1.0`,
matching the existing editable versions in App Store Connect. The exact published
release tag, localized payload and in-app version remain `0.1.0-alpha.<build>`.
Legacy internal/owner/direct-download routes retain their `0.1.0` marketing
series, and cannot use the explicit public Store version marker. The iOS public
export explicitly disallows the Xcode internal-only option. Both signed
candidate verifiers reject an internal-only marker, and actual App Store Connect
processing and eligible audience must still be observed independently; export
settings alone do not establish eligibility. Any mismatch rejects; do not reuse
a submitted build number. Production-readiness and the distinct Mac Store hold
remain unchanged by this version separation.

| Environment | Environment variables | Environment secrets |
| --- | --- | --- |
| apple-testflight | APPLE_BUNDLE_ID, APPLE_TEAM_ID | APPLE_DISTRIBUTION_P12_BASE64, APPLE_DISTRIBUTION_P12_PASSWORD, APPLE_PROVISIONING_PROFILE_BASE64, APPLE_UPLOAD_KEY_ID, APPLE_UPLOAD_ISSUER_ID, APPLE_UPLOAD_P8 |
| apple-notarization | APPLE_BUNDLE_ID, APPLE_TEAM_ID | APPLE_DEVELOPER_ID_APPLICATION_P12_BASE64, APPLE_DEVELOPER_ID_APPLICATION_P12_PASSWORD, APPLE_ID, APPLE_APP_SPECIFIC_PASSWORD |

The iOS upload uses an App Store Connect API team key, not an app-specific
password. Keep Apple's separate Developer ID Application certificate and
app-specific password solely in the notarization environment. Never commit,
chat, log, or attach credential material. Repository flags
`APPLE_SIGNING_ENABLED`, `APPLE_UPLOAD_ENABLED`, `APPLE_MACOS_SIGNING_ENABLED`,
and `APPLE_NOTARIZATION_ENABLED` remain unset; upload/notarization also requires
a separate explicit dispatch input. Existing TestFlight provisioning and IPA
signature verification gates remain intact; public text stage artifacts are not
signed binaries. The macOS workflow and signer are source-prepared but
explicitly **held and not executed**. They use a dedicated ephemeral keychain
and a Developer ID Application identity, hardened runtime, Xcode's nested
framework export, exact reviewed entitlements, universal arm64/x86_64,
native audio ABI and locale tree verification, secure timestamp, notarytool
accepted response, stapler validation, and Gatekeeper assessment before any
private handoff. No actual Apple signing, submission, notarization, or
distribution has been attempted. No signed archive artifact is uploaded.
A Developer ID Installer certificate is not a substitute.

## Explicit production hold

`packaging/apple/production-readiness.py` intentionally exits nonzero before
the credentialed job; a subsequent reviewed PR must replace the hold with
actual evidence, not a toggle. This is not a claim that all Apple app features
work. The stacked native parity draft adds the scoped managed import route,
explicit microphone authorization and source-audited manifests. See
[Apple native parity](APPLE_NATIVE_PARITY.md). Actual installed acceptance
and complete Apple privacy/SDK review remain pending.
Use the least privilege required by the actual implementation; no broad file
access or speculative privacy declaration. Verify actual native Open, Cancel,
managed import, playback clock, cold retention and recording/permission-denial
paths. Then repeat real installed English/Spanish/PT-BR/French selection,
persistence, receipts, production vs preview identities/data isolation, timeline
placement, Quick Play, natural sounds, visualizer and packaged release notes on
the exact final source and a physical device as applicable. Simulator and
unsigned macOS rehearsals are additional evidence, not signed acceptance.

This hold applies to Apple production only; it is not a release blocker for
otherwise passing Android or desktop release lanes.

Official references:
- [Apple SDK requirements](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/)
- [App Store provisioning](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)
- [Upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)
- [Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/)
- [Notarizing macOS software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- [Custom notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)
- [Required reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)
- [Purpose strings](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-purpose-strings/)

## Exact Store build upload versus App Review (January 1)

The owner explicitly approved one direct signed validation and build upload for
iOS and Mac Store 1.0 build 362, without a duplicate private signing run. The
exact frozen source has independently passed native packaging and actual managed
import, retained audio, cold process reopen and playback. The standard Store
workflows now require that package and media evidence, exact owner authority,
protected environment, one-use reservation, signed bytes, and actual Apple
validation/processing. Pending upload history scope denials are unknown, never
empty; the exclusive immutable ledger and processed history are mandatory.

This does **not** approve App Review submission or public distribution of the
candidate before remaining native picker, recorder/permission, full runtime
acceptance and privacy checks. Those requirements formerly blocked the first
signing step; they now block App Review submission instead. Legacy and direct
download signing holds are unchanged. No external beta assignment is performed.
This exact one-use admission is not standing authorization for a subsequent build.
