# Private registered iPhone test: Alpha.348

This is a standalone, one-candidate Release Testing preparation lane for **one
registered device only**, separate from public TestFlight/App Store uploads.
The app source is the immutable ordinary Alpha.348 commit
`669af630b4fb030962267f5b3f3a356ef574cbcf`. The protected workflow commit is
reviewed independently. The three exact required CI checks and release run
52184691106 are read again before admitting credentials. If a gate fails, stop;
no fallback signing/upload path is permitted.

Apple's [registered-device distribution instructions](https://developer.apple.com/documentation/xcode/distributing-apps-to-your-development-devices)
and [ad hoc profile guide](https://developer.apple.com/help/account/provisioning-profiles/create-an-ad-hoc-provisioning-profile/)
describe device registration, a distribution certificate and ad hoc profile,
Release Testing export, and installation using supported Apple tooling.
Other installation tooling must be independently validated against the device.
This workflow cannot register devices, create profiles, upload to Apple or
install on an iPhone. The owner's authorized device installation is a separate
real-device step after verifying the package.

## Exact private configuration

Use a distinct main-branch-only protected environment
`apple-ios-adhoc-owner` (no change to existing Apple lanes); review its
protection and approved workflow. Leave the repository variable
`APPLE_IOS_ADHOC_OWNER_ENABLED` false/absent until the exact intended workflow
and single-device private profile are verified. The only environment secrets
consumed are:

- `APPLE_IOS_ADHOC_P12_BASE64`: existing approved Apple Distribution encrypted PKCS#12.
- `APPLE_IOS_ADHOC_P12_PASSWORD`: existing protected local password, never printed.
- `APPLE_IOS_ADHOC_PROFILE_BASE64`: independently verified Apple-issued, active
  `IOS_APP_ADHOC` CMS bytes for the exact one registered device and OCF.
- `APPLE_IOS_ADHOC_PROFILE_SHA256`: lowercase SHA-256 of those exact CMS bytes.
- `APPLE_IOS_ADHOC_DEVICE_SHA256`: SHA-256 of lowercase ASCII device UDID (no
  newline); compute privately, do not put the raw identifier into input/logs.
- `APPLE_IOS_ADHOC_CERT_SHA256`: SHA-256 of the approved certificate's DER bytes.
- `APPLE_IOS_ADHOC_RECIPIENT_PUBLIC_KEY_BASE64`: base64 of the locally generated
  one-time RSA 3072-bit PEM public key, exponent 65537.

Retain the private recipient key only on the authorized local computer in a
private directory; never upload the private key. For example, in an authorized
local scratch directory, use `umask 077`, generate the key with
`openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out owner.pem`
and derive the public key with
`openssl pkey -in owner.pem -pubout -out recipient.pem`.

No real signing credentials, device IDs, recipient private keys, profiles or
owner-specific receipts belong in this repository, logs, or public artifacts.
The ordinary public release notes/text are the only unencrypted artifact and
are staged by the same reviewed ordinary Apple payload tooling.

## Dispatch and one-time delivery

Dispatch only from protected main with matching
`reviewed_workflow_sha` and `reviewed_product_sha`; only attempt 1 is admitted.
The recipient configuration and private signing inputs must match the approved
scope, verified separately before dispatch. The exact device profile, signed
entitlement/certificate, arm64 iPhoneOS binaries, privacy manifest, ordinary
runtime exports, localized permission strings and staged notes/locale bytes
must pass. No App Store key, provider API or upload action exists.

A public-repository Actions artifact must not be mistaken for private storage.
Only `owner-ipa.enc` is uploaded, with one-day retention. The verified IPA is
encrypted with AES-256-GCM using a fresh random key and nonce, wrapped with
RSA-OAEP SHA-256 to the one owner key. Authenticated metadata binds exact
source, workflow commit, run ID, build and recipient fingerprint. Treat the
download as ciphertext; verify the actual run and artifact identity and the
ciphertext digest against the completed run receipt before decrypting.

Use the exact reviewed workflow source to decrypt locally with the authorized
private key (the Linux system Python with cryptography is sufficient):

```sh
umask 077
python3 packaging/apple/adhoc-owner-transfer.py decrypt \
  /absolute/private/owner.pem /absolute/private/owner-ipa.enc \
  /absolute/private/OCF-private-348.ipa \
  --workflow REVIEWED_WORKFLOW_SHA --run EXACT_RUN_ID
```

The helper refuses wrong run/recipient, tampering, or overwriting any output.
Keep the decrypted IPA private. Verify the resulting SHA against the signed
run witness and inspect actual embedded profile/device/package again before
authorized installation. Do not read unrelated device data or remove an
existing app; if the installed build exceeds 348, stop rather than downgrade.
Do not claim real iPhone operation until installation/launch and the owner's
actual audio/playback tests are verified. Disable the one-shot flag and clean
up dedicated temporary secret/key material after the delivery is verified.
