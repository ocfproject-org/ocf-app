# Apple-specific About privacy/support routing — source draft

The existing Android privacy policy and locale assets remain unchanged.
The Apple privacy/support selection is separate for iOS/iPadOS/macOS;
Linux, Windows and Android retain their prior behavior. The actual
About page never shows the Android policy on Apple. A hard-coded
`appleLegalPagesApproved = false` holds both Apple legal pages: actual
runtime shows a localized review/pending message, no operative draft
text or site link. The explicit review-only test mode displays the
bundled source draft with a visible pending notice and no site link.
Do not enable it in the real About route.

Four complete provisional locale drafts preserve #469 English policy/
support copy unchanged, with separate ES/PT-BR/FR translations.
The proposed Apple route pairs are localized under root, /es/, /pt-br/
and /fr/. No public URL exists merely because these strings are in
source; the independently isolated website review renderer must not be
deployed. See #469 for exact audit, unresolved owner retention/contact,
partner data and final SDK review. Only after the facts, copy,
translations, effective date, release version and real HTTPS routes
are approved and verified, adopt the exact final policy and turn on
the gate in an explicitly reviewed matching release. No signing,
public rollout, declaration or existing locale content changes here.

Local locked Flutter 3.50.1: seven focused widget/route tests passed,
including actual About on iOS/macOS, all eight review-only localized
assets and two existing Android privacy tests. Targeted static
analysis passed with no issues. Runtime physical Apple device,
full native packaging and actual published URL acceptance are not
claimed.
