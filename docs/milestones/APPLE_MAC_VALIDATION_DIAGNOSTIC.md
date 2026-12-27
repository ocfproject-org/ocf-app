# Exact Mac Store build 295: validation-only diagnostic

The actual protected upload run 52059843615 (attempt 1, control commit
`fe61ce85befa2a7e1315f8114ed1eecd33620812`) passed native signing and universal
archive/package verification. Its validation step failed before any upload
and cleanup succeeded. The old logs suppressed the exact Apple error. The
immutable ledger reservation is consumed; it must never be reused or removed.

Apple documents `altool --validate-app` for non-delivery validation using the
same infrastructure as Xcode Organizer and explicitly documents the XML result
option. It documents signed installer packages for the Mac App Store:
[Upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/),
[Packaging Mac software](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution),
[TN3161](https://developer.apple.com/documentation/technotes/tn3161-inside-code-signing-certificates/).
No particular provider rejection is inferred from the previous elapsed time.

The new diagnostic workflow runs only on reviewed protected main, attempt 1,
when `APPLE_MAC_STORE_VALIDATION_DIAGNOSTIC_ENABLED=true`, reusing the existing
reviewed Mac environment and exact .295 product. All competing delivery flags
must be off. It verifies prior successful proof and terminal failed upload
metadata, reads the unchanged consumed reservation, verifies authoritative
provider absence before and after validation, and repeats the native package
proof. It has no repository write permission and contains no app upload
command. The actual Xcode 26.5 altool help must explicitly confirm the Mac
platform, validation flags, and XML format before signing material is loaded.
Only a bounded, mode-restricted local result is classified; the workflow
emits fixed category indicators, ITMS codes, bounded negative delivery codes,
recognized HTTP statuses and the exit code, never raw data. The log, signing
state, exact package and API key are removed. Zero exit is only confirmation
of the validation command, not delivery or release authorization.

After an observed diagnostic, fix its proven root cause. A subsequent delivery
must use a fresh exact unconsumed build, existing protected candidate and
provider gates, real native package proof, frozen notes and Store-eligible
audience. A successful validation of consumed build 295 is not permission to
reuse that build, modify the ledger, bypass proof or release publicly.
