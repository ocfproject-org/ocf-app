# Apple Sources native qualification boundary

The normal stacked PR host workflow uses the exact pinned official MEGA SDK,
the installed iOS simulator/macOS app, and locally generated synthetic data.
A successful host run proves that the actual platform registration, SDK
initialization, closed invalid-input behavior, encrypted local bookmarks,
portable backup, and shared local selected-file import work. It is not a
physical device, signed store package, or real remote-provider transfer claim.

## Safe selected-transfer fixture (separate proof)

Before claiming real MEGA Sources transfer on Apple, run the same app channel
against an explicitly authorized project-owned synthetic share. Do not reuse
a listener's folder or any third-party audio, create a share or upload files
to an account without authorization, or write any share access material to
the repository, CI logs, receipts or session export.

A deterministic non-musical fixture can be generated from 48,000 stereo
16-bit PCM frames at 48 kHz. Frame i has L = i mod 110, R = −(i mod 73).
A canonical 44-byte PCM WAV header plus interleaved little-endian samples is
192,044 bytes, SHA-256
`b35806947e9c8c5fbe6310c9196bf2965c1052f7159315b67c48a2207afc0686`.
The installed-host test generates this file locally. If an authorized share
already exists, its fixture content must be independently confirmed before
use; otherwise a separately authorized fixture creation step is required.

Real selected-source qualification should verify:
- Explicit review is the only point initiating provider access. List nested
  directories by exact metadata, no audio retrieval while browsing.
- Select only the synthetic file by exact item ID and revision. Transfer once,
  bounded progress, atomic byte receipt and fixture SHA; do not transfer siblings.
- Cancel an active transfer and reject old/changed revisions; no leftover
  partial media or stale index; close/dispose are private and idempotent.
- Pass the actual selected receipt into shared local import. Verify the
  synthetic Focus-tagged trim saves FLAC and decoded PCM bytes exactly match
  the corresponding input window; full source unchanged, duplicate rules,
  preview and session-use work, no link/credential/provenance in exports.
- Preserve only public-safe test observations and hashes. No remote URL,
  credentials, source names or downloaded media in artifacts.

An official SDK non-audio fixture explicitly licensed for reuse could prove
only byte-transport mechanics; it does not establish the remote audio import
chain. The upstream real JPG/PNG benchmark dataset is not the generated WAV
fixture. Existing authorized user's private folders are not used for this proof.

## macOS device-only bookmark prerequisite

Keep the Data Protection Keychain and device-only accessibility unchanged.
The SDK/invalid-link, portable encrypted backup (including the interoperability
vector), selected-file FLAC/decoded PCM, and device-only bookmark observations
are separate mandatory test cases. A failure of any case remains a failed
qualification. Independent package/readback evidence survives a failed case.

On a debug bookmark Security API failure the channel returns only a fixed
stage and numeric OSStatus; release builds retain the fixed UNAVAILABLE error
without details. For a failed macOS host run, the exact debug app's ad-hoc
signature, application identifier and keychain group presence, embedded profile
presence, and GUI/user context are retained as booleans. No raw identifiers,
signature output, profile, query attributes or keychain bytes are retained.
These presence checks diagnose but do not establish actual entitlement
authorization or a successful secure-store transaction.

Apple's [TN3137: On Mac keychain APIs and implementations](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains)
explains the data protection keychain's signed entitlement and provisioning
requirements. If the actual status confirms a missing entitlement or unavailable
user context, an unsigned hosted failure cannot be counted as secure-store
qualification. Do not switch to a file-based keychain, use a plaintext fallback,
or claim qualification from a mock.

The proposed follow-up is to verify the ordinary, authorized signed production
candidate in the existing Mac Store build path, using its verified profile and
actual signed app binary, under a legitimate isolated user session. After the
existing signature/profile checks, verify authorization against the actual
signature/profile (report only booleans) and exercise actual synthetic private
bookmark save/reopen in that same package, before upload. If the hosted user
context cannot execute that app, keep this proof outstanding and qualify via
the existing eligible Apple device/testing path. No separate signing run,
credentials, release entitlement change, or publication is authorized by this
diagnostic.
