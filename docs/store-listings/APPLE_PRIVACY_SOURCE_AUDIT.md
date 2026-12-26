# Apple privacy source audit and admission checklist

**Review only.** No app privacy answers, legal declarations, website
routes, signing settings or Store fields changed. This is a source
audit of App [#459](https://github.com/ocfproject-org/ocf-app/pull/459)
at `75bf09b5776c48cea7a9852b8b16419d60a8297e`; audit the exact eventual
signed production application again. User-facing draft is
[APPLE_PRIVACY_SUPPORT_REVIEW.md](APPLE_PRIVACY_SUPPORT_REVIEW.md).

## Data-flow evidence and remaining unknowns

| Flow | Exact source evidence | Privacy review requirement |
| --- | --- | --- |
| Personal audio, favorites, session/configuration | Apple application-support storage, production and Preview bundle-isolated; native operation-scoped file selections. No OCF account/cloud-sync route observed. | Local-only processing is not off-device collection by itself. Verify actual production import, record, backup/export and deletion routes; disclose OS backups, external files and provider behavior. |
| Official public content | `lib/official.dart`, `lib/smart.dart`, `lib/official_transcript.dart` fetch public OCF catalog/media, GitHub release paths and Pages content; `lib/main.dart` can retrieve artwork when a saved recording starts. | Hosts receive IP, selected resource paths, network metadata. GitHub documents IP logging. Verify host/CDN retention and analytics use, developer/partner access and applicable App Privacy classifications before answering. No claim of fully offline operation or no network requests after downloads. |
| Microphone | Native Apple explicit recording permission, macOS sandbox audio-input entitlement. | Local microphone recording alone does not establish off-device collection. Check final usage description and real permission-denial route. Export and support attachment are voluntary separate flows. |
| File picker (Apple) | Native provider file selection scoped per operation; app-managed import and export destinations. No broad persistent folder grant in audited production path. | Rehearse bounded selection, scoped access, export and backup; OS/file-provider copies may remain. No blanket guarantee uninstall removes them. |
| Diagnostics | Dedicated consent marker, explicitly off by default, local diagnostics page for review/copy/clear. Disabling removes consent and stops new logging but does not imply every prior file disappears. | Verify fresh install and persisted opt-in/off/clear, inspect emitted fields and Apple share availability, avoid claiming auto-delete. User can copy reviewed local diagnostics into an email or issue. |
| Feedback and translation reporting | Feedback templates carry selected public resource ID, language, surface, build and user correction; opened external email/issue routes, no observed automatic sending. | Private email support may retain sender/messages/attachments; public GitHub issues are public. Optional-feedback exception is not automatic. Verify actual access/retention and usage, assess whether contact information, user content or diagnostics declarations apply. |
| App/SDK privacy manifests | Both Apple `PrivacyInfo.xcprivacy` files audited have empty collected-data list and no tracking flag; required reason entries include file timestamp C617.1/3B52.1, boot time 35F9.1, disk free space E174.1. Locked Flutter URL launcher platform libraries plus native miniaudio/libFLAC examined; no ad/analytics/HealthKit integration observed. | App manifest is not a Store nutrition label. Inspect actual full signed archive including transitive SDK manifests and required-reason API use, not only app-owned plist. Update stale documentation that predated disk-space reason. Test production networking and ensure no new telemetry before affirming. |
| Apple's services | Store/TestFlight managed by Apple independent of app's local engine. | Check actual App Store Connect analytics, crash reports and any tester feedback availability and use. Explain Apple-specific data processing separately; ascertain developer access before answering. Apple account data is not assumed collected by OCF. |

Apple defines collection based on off-device access/retention beyond
servicing a real-time request, including relevant third-party practices.
Do not select “Data Not Collected” from the source manifest alone.
Security/logging data could be classifiable according to actual use;
determine data type, purpose, linked status and tracking only from verified
facts. Do not present any of those as final conclusions. Optional support
feedback can qualify for an exception only if *all* Apple's conditions are
met, including affirmative choice and clear data/identity presentation.
The audited external email/issue paths alone cannot establish every
condition. The app has no detected ad-tracking feature, but a full
binary/partner review and owner confirmation remain necessary.

## Concrete in-app publication prerequisite

`lib/about.dart` currently offers the Android privacy-policy route in the
shared About UI. `lib/privacy_policy_page.dart` currently chooses only the
bundled `assets/legal/android-privacy[-es|-pt-BR|-fr].md` and the Android
URL. The public `https://ocfproject.org/privacy/` was HTTP 200 and
explicitly Android-specific at source audit. That page cannot serve as
the adopted Apple policy by substitution.

After owner approval, implement Apple-aware About label, offline bundle
and browser link for both iOS and macOS; retain Android behavior and
existing translations byte-for-byte. Exact locale set, translation
qualification and app receipt must be revalidated. Check offline reading
and appropriate public link selection in actual Apple builds. Any
other platform gets its own applicable existing link (do not silently
replace Linux/Windows behavior). Synchronize website and app wording.
No speculative app code change or legal language was enabled here.

## Website plan — independent of active French site release

Existing Audio/website source includes `docs/website/privacy.md` (Android
only); `scripts/build_public_site.py` uses explicitly enumerated routes
and footer text, and `scripts/validate_site.py` checks expected pages.
Do not alter the current French rollout branch, its exact public text
receipts, or live deploy. On a separate website-source branch after
approval, add:
- Stable `https://ocfproject.org/apple-privacy/`, plus immutable
  `/apple-privacy/revisions/<approved-effective-date>/`.
- Stable `https://ocfproject.org/apple-support/`, with verified live
  links to `/apple-support/versions/<actual-marketing-version>/` when
  version-specific instructions are required.
- A clear platform-specific footer/link, navigable from corresponding
  locale pages, and actual monitored contact. Preserve `/privacy/`
  and its Android title/body/URL. Review accessibility and all EN/ES/PT-BR/FR
  route links; rebuild exact site manifest and existing site/locale tests.
- Link Apple support to actual contact details required by applicable law;
  email `ocf-app@ocfproject.org` is already published in the Android policy.
  Do not invent legal address, telephone number, or personal data.
- After separately approved deploy, new HTTPS routes must answer HTTP
  200, show the correct scope/date/version and working contact links.
  Verify deployed content digest/revision and bundle copy.

The existing public site feedback link
`https://ocfproject.org/get-involved/#feedback` is a useful actual current
contact route, not proof that the proposed Apple support route exists.

## Store-only access and application record gate

Root's authorized read-only App Store Connect inspection found one
existing Open Consciousness Functions record (`org.ocfproject.ocf`),
primary locale en-US, App Information status PREPARE_FOR_SUBMISSION.
iOS and Mac version drafts 1.0 were PREPARE_FOR_SUBMISSION; descriptions,
keywords, promotion text, subtitle, support/marketing/privacy links were
empty/missing at inspection. Planned signed workflow marketing version
0.1.0 differs. Reconcile this in the *existing* app record after the
owner approves the exact candidate; do not register a second app.

The existing Developer-role upload API key remains upload-only; do not
broaden it or reuse for metadata writes. Owner can use the authorized
Account Holder session. If separate automation is desired, explicitly
approve a dedicated named Marketing role limited to this app, no report
access, certificates/profile privileges or broad admin access; use an
individual API key if actually enabled and suitable for the intended
endpoints, rather than a team API key which extends across apps. Check
role requirements for each exact endpoint and operation; marketing
metadata access does not grant authority to answer/publish the privacy
questionnaire. No new account, role, invitation, credential generation
or secret entry was performed. Use secure key storage only if separately
approved; never pass credentials through chat or public documents.

Before Store metadata draft entry, read current values and verify actual
approved URL content, exact version, icon #464 integration and screenshots
from the matching installed binary, not mockups. Public release,
distribution, legal declarations and submission are separate gates.

## Official references reviewed

- [Apple App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/)
- [Apple Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)
- [Apple App Review Guidelines: privacy](https://developer.apple.com/app-store/review/guidelines/#privacy)
- [Apple View and edit app information](https://developer.apple.com/help/app-store-connect/create-an-app-record/view-and-edit-app-information)
- [Apple Platform version information / support URL](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)
- [Apple Edit access to apps](https://developer.apple.com/help/app-store-connect/manage-your-team/edit-access-to-apps/)
- [GitHub Pages and IP logging](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages)
- [GitHub general privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement)
- [Apple iCloud backup](https://support.apple.com/en-us/108770)
- [Apple analytics and privacy](https://support.apple.com/en-us/108971)
- [Apple delete or uninstall Mac apps](https://support.apple.com/en-us/102610)

Internal TestFlight is not represented here as public-ready. All signed
candidate, identity, native parity and release holds remain unchanged.
