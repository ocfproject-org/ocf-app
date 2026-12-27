# Exact autonomous Mac App Store upload (build 295)

The existing public, legacy signing-only, notarization and iOS internal routes
are unchanged. This is a separate exact first Mac Store build upload route, not
a public submission, release, TestFlight assignment, or installer delivery.

- Source: published .295, `9018df3f1065520885e96a1d0026b493d4daf676`.
- Real signed-only proof: run 52053187564, signed job 160949166569, exact
  protected workflow source and ordered successful native archive/package
  verification and cleanup. The private package was destroyed; this route
  rebuilds and verifies that same product with the pinned native proof checks.
- Protected `apple-mac-store-autonomous` environment, main only. The five
  existing signing secret names remain unchanged. It additionally requires the
  three Developer-role upload key names, not the independent App Manager listing
  key. Provision separately via a reviewed ciphertext-only transfer or direct
  owner setup. No old environment changes.
- A single purpose-specific flag and exact SHA dispatch admit attempt 1 only.
  Before consuming build 295, check authoritative provider MAC_OS completed and
  pending/upload history and absence of automatic/public tester assignment. A
  rejected scope must not imply absence; use the documented relationship path
  only when the exact collection scope rejects. If and only if both documented
  scoped queries return the precise scope rejection, make the same fixed
  read-only collection GET with a fresh 60-second JWT without a scope (Apple
  documents this role-limited token). Require HTTP 200, explicit complete
  JSON paging count, no next page or redirects; all unrelated denials stop.
- A one-shot immutable direct blob reference under the already independently
  verified no-update/no-delete tag ruleset records exact workflow run and
  consumes the candidate. This writer has no Apple credentials. The Apple
  signer has no repository write access; it must read back the exact reservation
  before signing and immediately before upload. Never delete a reservation or
  rerun the same build after an ambiguous result.
- The signer uses the same exact native proof code, verifies the package hash,
  checks actual provider history again before and after nonmutating validation,
  then invokes a single `altool --upload-app`. An accepted command does not
  prove processing. Poll exact MAC_OS build 295 for `APP_STORE_ELIGIBLE` and
  `VALID`; do not submit review, assign testers, or infer installability.
  A processing timeout or cancellation leaves the reservation consumed and
  requires read-only reconciliation rather than a duplicate upload.

The first actual provider preflight must still run with an authorized Developer
key. If authoritative history is unavailable, the workflow stops before the
reservation and signing. Neither an HTTP scope error nor a local fixture
establishes actual account availability.

Apple references: [upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/),
[Mac packaging](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution),
[build upload listing](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-apps-_id_-builduploads),
[build listing](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-builds).
