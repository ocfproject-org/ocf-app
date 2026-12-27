# Fresh Mac Store candidate: actual Apple validation failures 90242 and 90255

The consumed build 295 cannot be reused. Apple returned a MAC_OS upload record
for version 0.1.0/build 295, created during the earlier `altool` validation.
The authoritative observation was `AWAITING_UPLOAD`, uploadedDate null,
zero completed builds and an explicitly null associated build. Its only
file relationship was a failed ASSET_DESCRIPTION (not a package file). Apple's
specific validation errors were:

- 90242: missing valid `LSApplicationCategoryType`.
- 90255: packaged files were readable only by root, including signature files.

The earlier validation invocation therefore did create a provider reservation
but did not establish a completed upload. This evidence does not prove no
partial bytes ever reached Apple, explain why the tool returned after its
observed elapsed time, or authorize deletion or reuse of the old record.

## Fresh packaging fix

The Mac Info.plist declares Apple's documented
`public.app-category.healthcare-fitness`: Apple explicitly categorizes
meditation and stress-management apps as Health & Fitness. This reflects OCF's
relaxation and personal practice experience, without an indication of diagnosis,
medical treatment or regulated-device functionality. App Store Connect category
and applicable owner declarations remain separately reviewed.

- Fresh build core v2 uses the same original reviewed Apple signing setup,
  certificate/provisioning checks, native ABI checks and strict signature and
  package checks. The historical .295 helpers remain byte-identical.
- It places the public product source in a disposable work tree below the
  existing private 0700 runner directory. Only this contained source is
  normalized before signing, without following symlinks or modifying shared
  hard-linked files. Data files become readable, executable files retain
  executability, and directories are traversable to ordinary users.
- Flutter/Xcode archive creation runs with a 022 creation mask inside the
  private scratch directory, so generated bundles, embedded frameworks and
  signing resources are not created root-only; secret material and temporary
  signing state retain the 077 mask outside that subprocess.
- No chmod is performed after signing. Verify actual final app category and
  modes, strict signature checks, exact expanded component bytes/modes, and
  actual installer BOM mode/type/ownership for every packaged entry. Readability
  is required regardless of owner, including root-owned signature files;
  symlink targets must remain inside the app.
- Stage the exact frozen release-note bytes and all four localized packs for
  the new Apple candidate and compare actual packaged locale files. Do not
  silently regress notes.

The new credential-free PR fixture exercises actual native unsigned
`productbuild` and `pkgutil --expand-full` mode/BOM behavior with an intentionally
private synthetic signature-like resource. It is not an actual signed app or
Store submission. After merge and a verified published exact fresh build
(greater than 295), run `apple-mac-app-store-native-rehearsal-v2.yml` on that
protected-main exact product revision with its published build number; it
stages all actual source and locale receipts and verifies the actual universal
production archive and package without signing credentials.

Apple official references:
[Bundle category UTI](https://developer.apple.com/documentation/bundleresources/information-property-list/lsapplicationcategorytype),
[Store category guidance](https://developer.apple.com/app-store/categories/),
[Mac package guidance](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution).

## Narrow provider reconciliation for a future higher candidate

The separate GET-only protected workflow
`apple-mac-store-consumed-reconciliation.yml` has no upload, validation,
signing or reservation writer. Its new flag
`APPLE_MAC_STORE_CONSUMED_RECONCILIATION_ENABLED` stays off until separately
reviewed exact main. It uses the existing protected Mac environment, prior
actual signed proof and immutable consumed .295 ledger. It requires complete
provider history and the exact prior upload and file identities pinned as
SHA-256, exact creation timestamp, uploadedDate explicit null, associated build
explicit null from the documented include=build request, zero completed
MAC_OS builds, exactly one failed ASSET_DESCRIPTION file with observed size,
checksum presence, and exactly the two observed validation codes. It checks
both complete file linkage and collection plus exact file detail, and repeats
provider observation and immutable prior-ledger read. Any changed state,
missing relationship, unknown record, extra file, completed build, denial or
incomplete pagination is a hold. Only documented exact scope rejection may
trigger a bounded 60-second no-scope JWT on fixed historical GET endpoints;
no upload URLs or raw provider body are exposed. It reports only fixed states,
counts, booleans and exact bounded error codes, retaining the possibility of
unobserved partial bytes.

The helper's `fresh_candidate_precondition` is one prerequisite only for a
future separately admitted exact product, with build >295, version 0.1.0,
MAC_OS, exact app and distinct source, and an independently verified absent
new immutable reservation. Future protected upload admission must call the
actual reconciliation immediately before reserving a new candidate and before
provider delivery, not accept caller-supplied JSON as authority. It must also
pin the independently published exact source/tag, all required green CI, real
v2 unsigned native archive/package proof, actual v2 signed proof, profile and
certificate, frozen locale receipts, new one-shot immutable reservation,
unambiguous provider validation or reviewed transfer protocol, and actual
processed APP_STORE_ELIGIBLE audience. Validation itself already created a
provider record once; do not assume it is inert or repeat the consumed build.
No new upload workflow is enabled by this change.

Apple official API references:
[Build upload lifecycle](https://developer.apple.com/documentation/appstoreconnectapi/build-uploads),
[Read build upload](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-builduploads-_id_),
[File collection](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-builduploads-_id_-builduploadfiles),
[File linkage](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-builduploads-_id_-relationships-builduploadfiles),
[File detail](https://developer.apple.com/documentation/appstoreconnectapi/get-v1-builduploadfiles-_id_).
