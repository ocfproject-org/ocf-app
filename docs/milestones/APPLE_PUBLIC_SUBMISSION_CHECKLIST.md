# Apple public Store / external TestFlight checklist (not submitted)

The Account Holder requested both internal QA for himself and easy public testing
plus eventual native iOS and macOS App Store distribution. These are separate
build audiences. Internal-only build 285 cannot be promoted; a subsequent distinct
unused higher build must be produced by the reviewed **standard** Apple Store
routes after production admission. No public submission, public invite, external
assignment, store release or authorization flag is executed here. Use the same
registered production identifier `org.ocfproject.ocf` and existing iOS/macOS
platform record. Do not create a second app record or a Preview App ID.

| Stage | Actual required evidence / owner action |
|---|---|
| Signed standard build | Reviewed production privacy/identity/locale/function/security gates, exact published Preview source and a separate unused build number, approved protected workflow and distribution profiles/certificate, actual Apple validation and upload; confirm `APP_STORE_ELIGIBLE` and `VALID`. |
| External TestFlight | Account Holder/Admin/App Manager sets beta description, feedback email, review contact, what to test, and review notes/prerequisites; add exact standard processed build to external group and submit first build for TestFlight App Review. Only after approval create/enable a public invite link and choose tester cap; give users the actual verified link and limitations. Native Mac TestFlight is supported. |
| App Store listing | Account Holder/Admin/App Manager/Marketing may edit platform metadata; provide accurate app name, subtitle, descriptions, keywords, support URL with contact method, copyright and approved real screenshots. Account Holder/Admin/App Manager publishes accurate App Privacy response and policy URL for both platforms after auditing SDK/data practices; answer age rating, content-rights, encryption/compliance, categories, availability, price/tax category and any applicable regional/medical/trader declarations. Account Holder handles legal agreements. |
| App Review | Account Holder/Admin/App Manager selects exact processed store-eligible build for each platform, supplies review contact, demo access if required or confirms none, reproducible feature instructions and any rights documentation. Submit for review and select **manual** release to avoid automatic publication before verification. Review status/approvals and actual public availability must be checked independently. |

Existing dedicated Developer-role team API key may upload and read applicable
build information, but is not sufficient for editing all listing/privacy fields,
assigning builds to groups, or submitting/releasing App Review. Use Account
Holder's existing secure App Store Connect session; no elevated key, password,
2FA code or private signing key in chat/GitHub artifacts. All legal/trader/privacy
answers must be based on confirmed facts, never inferred from an open-source
manifest alone. Existing branding and listing draft may be reused only if it
matches actual Apple features; do not claim unavailable ProjectM, platform parity,
medical efficacy or hardware results. Screenshots from actual Apple UI, not mockup,
Android, or synthetic examples. Apple requires 1–10 screenshots per required
screen size: iPhone highest required resolution, 13-inch iPad if supported, and
native Mac 16:10 (e.g. 1280×800); check current accepted dimensions before handoff.
Account Holder can stage metadata while native verification and internal QA run.
Do not mark privacy declarations done or assume an actual App Review/submission
or public link exists from source docs alone.

Official guidance: [Upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/), [Beta test information](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information/), [External TestFlight & public links](https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/), [App compliance information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information), [App privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/), [Screenshots](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/), [Submit an app](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app/), [Publishing](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/overview-of-publishing-your-app-on-the-app-store/).
