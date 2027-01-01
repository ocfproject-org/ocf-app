# Local qualification-only scope (review proposal, inactive)

This separate verifier is **not used by Play production admission**. It does
not extend the existing historical Apple-only scope. The sole fixed literal
under review refers to local unsigned synthetic package preparation, an
explicit local-only marker and the prohibition on signing/release. It makes
no change to app behavior, privacy disclosure, supported ABIs, availability
or feature coverage.

The exact fragment name and SHA-256 appear in
`packaging/play/cumulative_qualification_scope.py`; even another fragment
with the same prefix cannot be accepted. A future manifest must bind the
**actual published**, strictly earlier release version, first-parent
source and baseline, complete chapter fingerprint, exact index, five original
localized bullet hashes and the immutable fragment review. No prospective
release reference is permitted. The two other Android Sources fragments
about ABI alignment/notices and privacy/admission are mixed and are not
eligible.

No manifest is created while the relevant release is not actually
published. Any production integration requires a separate reviewed decision
and byte-identical current product/control receipts with the same strict
pre-allocation behavior. This proposal neither authorizes distribution nor
changes canonical public or in-app history. Full compact coverage and 500
characters per language remain required; this isolated exact QA review alone
does not make the forthcoming cumulative window fit.
