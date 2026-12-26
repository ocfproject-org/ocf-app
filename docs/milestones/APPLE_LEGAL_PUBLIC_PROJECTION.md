# Apple About privacy and support — adopted prospective text

This source change corrects the existing Apple About entry, which previously
showed the Android policy. The iPhone/iPad and Mac routes now offer separate
Apple privacy and support documents, available offline and with explicit
Open and Copy actions for their actual published web addresses. Other
platforms retain their existing Android-policy entry and rendering.

The bundled documents are the eight exact Markdown outputs of the adopted
website policy producer, not rewritten legal claims or newly adopted
translations. See [public projection receipt](APPLE_LEGAL_PUBLIC_PROJECTION.json).
The source derives from [website #150](https://github.com/ocfproject-org/open-consciousness-functions-audio/pull/150)
and its exact first-publication receipt; the original content from App
[#469](https://github.com/ocfproject-org/ocf-app/pull/469) and
[#472](https://github.com/ocfproject-org/ocf-app/pull/472) was carried into that
approved website adoption, with the explicitly adopted factual additions.
The public main content of each of the eight generated documents was
independently compared to its live HTTPS page.

The policy is effective 2026-12-26 and names the reviewed ordinary .288
source, **not** a signed or publicly available Apple app version. It does not
assert an actual covered Apple marketing version/build, Store approval, public
availability, or an App Store privacy questionnaire result. Those are separate
review gates. No Apple signing, Store review, credential or environment
admission is changed here.

| App language | Actual adopted privacy / support |
| --- | --- |
| English | [Privacy](https://ocfproject.org/apple-privacy/) · [Support](https://ocfproject.org/apple-support/) |
| Español | [Privacidad](https://ocfproject.org/es/apple-privacy/) · [Ayuda](https://ocfproject.org/es/apple-support/) |
| Português (Brasil) | [Privacidade](https://ocfproject.org/pt-br/apple-privacy/) · [Suporte](https://ocfproject.org/pt-br/apple-support/) |
| Français | [Confidentialité](https://ocfproject.org/fr/apple-privacy/) · [Assistance](https://ocfproject.org/fr/apple-support/) |
| 简体中文 | Explicit approved English document fallback; no adopted Chinese legal pages yet. |

Do not hand-edit the bundled legal documents, substitute Android privacy
text, add a machine-translated legal assertion, or change the effective date.
When the owner approves and the website deploys new exact wording or a
covered Apple version, regenerate the approved Markdown from the exact
website producer/adoption record, verify each corresponding public main
body and source digest, and update the receipt, bundle registration and tests.
Only add the Chinese legal route after the actual translated legal documents
are independently adopted and live.

Focused acceptance: `flutter test test/apple_legal_pages_test.dart
test/privacy_policy_page_test.dart test/document_viewer_localizations_test.dart`.
The eventual actual signed iOS/Mac candidate still needs real About entry,
offline locale selection, native system browser/copy actions, accessibility,
and policy/readback verification.
