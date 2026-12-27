# Apple Store listing automation

The Apple listing environment is independent of the iOS and Mac signing
environments. Use only the separately provisioned App Manager team key in
the main-only `apple-store-listings-autonomous` environment; never put it
in repository-level secrets, source, build logs, artifacts or screenshots.
Apple team API keys are account-wide, so this workflow restricts its own
calls to the known OCF record and initial editable iOS and macOS drafts.
It will not create an app, create a version, change its marketing version,
select a build, set legal declarations, modify pricing or territories, or
submit a release. Existing nonempty owner copy is preserved, mismatches stop
before writing, and every write must pass a fresh Apple readback. No retry
of a failed write without re-reading. A plan can be run without writing.

The initial listing is the five active app text languages. It reuses the
prior reviewed copy from #491 with the admitted Simplified Chinese reading
language added; official audio retains its original language. Draft copy is
not proof of installed Apple implementation or of public availability.

## End-to-end release path

1. Fill and verify initial product copy, subtitle, keywords, support and
   privacy links on the existing Apple draft records.
2. Capture genuine screenshots from the exact eligible iOS and Mac product
   on the required device/display sizes. Bind every screenshot's platform,
   language, source commit, dimensions and hash to that product. Synthetic
   fixtures, Android screenshots and generic marketing renderings are not
   Apple product evidence.
3. Bind the exact public candidate release notes, verified native feature
   claims, approved product category and actual app privacy/rights/ratings
   to the matching Apple version. Initial versions have no What's New
   field. Do not claim currently unverified feature parity, medical efficacy,
   translated recordings, Labs-only features or a public install before it
   exists.
4. Reconcile actual Apple records and marketing version with the signed
   product; verify Store-eligible audience, processed build, export
   compliance and all genuine required legal/account fields. Internal-only
   builds remain internal. Screen and listing validation, signing/upload and
   public submission must be separately gated.
5. A later protected release controller should automate the actual
   submission only after those gates pass, with receipt/readback; update
   listings and What's New from exact subsequent release manifests, not by
   overwriting owner edits or triggering a submission from a copy-only edit.

This initial workflow implements Step 1 only. Steps 2–5 remain independently
verified release work, not manual reviewer approvals for routine successful
builds. No public release is implied by a successful draft update.

Sources: [Apple metadata API](https://developer.apple.com/documentation/appstoreconnectapi/app-store-version-localizations),
[app info localization](https://developer.apple.com/documentation/appstoreconnectapi/app-info-localizations),
[Apple locale shortcodes](https://developer.apple.com/documentation/appstoreconnectapi/managing-metadata-in-your-app-by-using-locale-shortcodes),
and [Apple API key scope](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api).
