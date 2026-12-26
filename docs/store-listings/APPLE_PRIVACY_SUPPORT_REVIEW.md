# Apple privacy and support — publication hold

**Owner review draft, not an operative privacy policy, store declaration,
or website route.** Source audited: OCF App [#459](https://github.com/ocfproject-org/ocf-app/pull/459)
head `75bf09b5776c48cea7a9852b8b16419d60a8297e`. The public Android policy
is unaffected. Re-audit the actual integrated signed iPhone/iPad and macOS
candidate before the owner adopts any wording. The public storefront draft
is separate from internal TestFlight admissions.

## Proposed public page text — Apple app privacy

### Open Consciousness Functions — iPhone, iPad and Mac privacy policy

Open Consciousness Functions (OCF) is an independent, open-source audio
practice app. This page explains what happens to your information when you
use the OCF app on iPhone, iPad or Mac. It does not describe the Android app
or replace the privacy policies of Apple, GitHub or services you choose to use.

**Your recordings and practice data.** You do not need an OCF account.
Personal recordings, imported audio, custom sessions, timeline settings,
favorites and downloaded files are managed on your device. OCF does not
provide its own cloud account or synchronization system. When you choose
an external file provider to import or save a file, the operating system
and that provider handle the selected file. Apple device backups and
other backup tools may include app data depending on your device and
backup settings. Files you export may remain outside the app.

**Catalog, recordings and network requests.** OCF fetches public project
catalogs, recordings, scripts, guides, companion images and related files
from the project's public website and GitHub infrastructure. Some
requests, such as artwork retrieval, may occur while playing already
saved audio. Available saved audio can be played without a connection.
The public hosting and delivery services receive network connection
information (including IP address and requested content) needed to serve
these files. GitHub documents logging IP addresses for security. Refer
to [GitHub's privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement)
for its practices. OCF does not use these requests to upload your
personal recordings or session content.

**Microphone and files.** OCF asks for microphone access when you use
recording features. You can decline it or change it in your system
privacy settings. Choosing a file or save destination authorizes that
operation through Apple's file picker. OCF does not need access to your
whole photo library or all your files for ordinary listening. On Mac,
the app's sandbox limits access to selected files and the app's own
storage.

**Diagnostics and feedback.** App diagnostics are off unless you
explicitly turn them on. With diagnostics enabled, the app can retain
local technical information for troubleshooting. You can review, copy
or clear it from the diagnostics page. Turning diagnostics off stops
new diagnostic collection; use Clear to remove existing diagnostic
files. You choose whether to send any copied diagnostic information,
screenshots, exported files or support messages. Do not include
personal recordings or sensitive information unless needed. Feedback
sent by email or an external issue tracker is handled by that service;
public issues and their attachments may be visible to other people.

**Apple platform services.** Apple manages installation, Store
transactions, operating-system permissions and its own diagnostics or
analytics choices. TestFlight testers can choose to send feedback to
the developer through Apple. Apple's privacy information and device
settings describe those services. OCF does not control Apple's
account, platform or backup practices.

**Advertising and tracking.** The reviewed app source does not contain
an advertising or behavioral tracking feature. This statement is
specific to OCF's app implementation; it is not a statement about
unrelated services you visit through external links.

**Your privacy choices.** Use the Library and applicable app controls
to remove downloads, recordings and other locally managed content; use
the diagnostics page to clear diagnostics. You can change microphone
and backup choices in your device's settings. Exported files and
copies in an external backup or cloud provider must be managed there.
Uninstalling the app is not a guarantee that selected external files,
backups or every Mac app support file are deleted.

**Contact us.** For questions about personal information or support
messages, write to [ocf-app@ocfproject.org](mailto:ocf-app@ocfproject.org).
Please do not send private audio or identifying information in a public
issue. If you want to request removal of information you previously
sent to OCF, contact us directly and describe the message or submission
without including unrelated personal information. For items held by
Apple, GitHub, or a chosen file provider, use that service's privacy
controls and support.

**Policy updates.** This page will identify its effective date and
the app versions it covers. Material changes in app data handling
will be reflected here and in relevant Store disclosures.

### Owner decisions still required before adoption

- Confirm developer/publisher legal contact identity and required
  jurisdiction-specific disclosures without exposing personal details
  beyond legal obligations; confirm the existing published project
  support mailbox has a monitored owner.
- Confirm access to support correspondence, its handling/deletion policy,
  retention period and exceptions. Suggested operating commitment for
  review: retain support correspondence only as needed to resolve the
  request and satisfy applicable obligations, then remove it under
  a defined schedule; restrict access to responsible maintainers.
  This commitment is **not established or operative** yet.
- Confirm hosting/provider request retention/access, any server analytics,
  Apple App Analytics/crash/TestFlight report access and the final app
  privacy questionnaire. Verify exact binary SDKs and manifests.
- Add approved effective date and covered production version; do not
  use current date or a speculative version as an effective date.
- Review translated policy wording in EN, ES, PT-BR and FR; keep Apple
  and Android policies distinct. This document is English review copy.

## Proposed public page text — Apple app support

### Open Consciousness Functions — iPhone, iPad and Mac support

Need help using OCF? We can help with setup, playback, recordings,
timelines, accessibility and app translations.

**Start here**
- Visit [the OCF project](https://ocfproject.org/) for guides, official
  recordings and project updates.
- Download audio while connected before offline listening.
- Check microphone permission in system privacy settings if you cannot
  record. Use the system file picker to select or export files.
- Keep your original files and a separate backup before removing,
  replacing or importing recordings.

**Report a problem or request a feature**

Email [ocf-app@ocfproject.org](mailto:ocf-app@ocfproject.org) or visit
[the project feedback page](https://ocfproject.org/get-involved/#feedback).
Include the device model, operating-system version, OCF version/build
from its About/settings information, the steps you took and what you
expected. Diagnostics are optional; enable only if useful, review the
information before sharing, and clear it when you no longer need it.
Never include passwords, Apple credentials or private recordings in a
public report.

For App Store installation or Apple account issues, use
[Apple Support](https://support.apple.com/). For questions about OCF's
handling of information see our Apple app privacy policy.

**App versions and known limitations**

The release notes for each supported app version describe available
features and known limitations. Use the help instructions matching
your installed version. Features available on Android or in experiment
builds are not necessarily available in the iPhone, iPad or Mac release.

Before publishing, confirm actual contact and legally required contact
details. Link the version-specific release notes only once the
corresponding candidate is released; do not promise ProjectM, measured
visualizer or reminders on Apple until native verification.
