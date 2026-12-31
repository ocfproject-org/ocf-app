# Exact consumed tvOS 362 recovery and actual altool diagnostic

Protected upload run 53020352772, signed candidate job 164172310789, control
eb3c50cc9e5c284341ef598cbef571b2276cb268, product
d48b388f43f65d0bcf286a24e212dadcf21bb061. Exact signed archive and exported
IPA verification passed; validation/upload composite failed, cleanup passed.

Independent actual job log within exact upload step:
- TVOS_ADMIT_VERIFIED
- TVOS_RESERVED_VERIFIED (first / before preflight)
- TVOS_PENDING_UPLOAD_HISTORY_UNAVAILABLE_EXACT_SCOPE_MISMATCH
- TVOS_PROVIDER_PREFLIGHT_VERIFIED pending_history=EXACT_SCOPE_UNAVAILABLE
- TV distribution operation failed closed. Private tool logs withheld.
- Process completed with exit code 1.

There is no second mandatory TVOS_RESERVED_VERIFIED marker before upload.
Historical exact protected script puts that successful independent recheck
after validation and before its sole upload command. Thus upload command
was never reached. It does **not** prove that validation was never invoked,
that validation did not create a pending upload record, or that pending
provider history was empty. Actual full log digest and exact source blobs
are pinned in the bounded no-send receipt. Existing immutable 362 allocation
is never removed or reused. Actual old run/job and reservation are re-read;
if its full historical logs are inaccessible to current runner token, use
only the explicitly reviewed exact independently retrieved receipt, never
an arbitrary fallback. A returned different log fails closed.

Fresh higher candidate must have genuine exact native proof, signed proof,
privacy/profile, proper provider scope, and independent reviewed current
protected policy, including:
`prior_362_no_send_receipt_sha256 =
5e8c1ee8b000de3c99ac86a2d4acf451dae6b479df6bfbedd6d7d1415a029ce6`.
This pin is deliberately not inserted into the historical 362 policy.
Earlier prior 362 validation-only AWAITING_UPLOAD or FAILED pending row is
compatible with no-send; unknown exact pending scope is reported, not empty;
any processed 362 row or conflicting accessible upload state requires
reconciliation. Any equal/higher processed or pending build remains blocked.
Other prior unresolved burns remain blocked. The original exact direct blob
reservation and old signed proof identities remain immutable.

## Actual CLI argument and failure observation

The historical upload step ran unguarded altool --help under set -e, grepped
a standalone tvos word, then hardcoded --type tvos. The exact failing stage
was not preserved. Prior actual pinned Xcode 26.5 build 17F42 Intel job
160705124475 printed ALTOOL_HELP_EXIT=0; other altool builds return usage
status and the existing OCF public capability probe accommodates this.
Apple documents support for tvOS altool upload. Apple's installed manual
lists appletvos in the platform type enumeration. Actual pinned runner
help and local installed man are now checked for literal type declaration
(not platform prose): appletvos preferred if advertised, tvos only if
explicitly advertised; conflicting/missing evidence stops before validation.
Record help exit status without treating a usage status alone as failure.

Keep real provider validation and final signed-IPA hash / immutable
run-bound reservation check. Validation may create its own pending row:
do not run absence preflight after validation. Emit fixed stage start,
accepted and sanitized bounded error codes/categories, including ITMS,
numeric delivery code and HTTP status where actually recognized, never raw
tool logs/paths, keys, identifiers or message text. No guessing success or
retry after unknown send. A new upload build requires fresh genuine
admission and actual provider VALID / APP_STORE_ELIGIBLE observation.

Apple official references:
- https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/
- https://help.apple.com/asc/appsaltool/en.lproj/static.html
The actual Xcode runner's installed usage/man is the authority for the token.
