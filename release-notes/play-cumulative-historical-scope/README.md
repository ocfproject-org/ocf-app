# Reviewed historical Apple distribution scope (Google Play listing only)

Full published English release chapters, all localized in-app history and
Preview/repository notes remain unchanged. The ordinary exact historical-source
channel scope remains primary. A missing original scope cannot be inferred
from title, product, wording or note length. This optional current-product
review is **only** for a separately reviewed prior immutable Apple-only
distribution preparation bullet with no original source scope.

A real prior release must already be publicly frozen, on the verified
protected first-parent tag history, with exact full chapter and all five
locale blocks. The exact new product/control source must contain the same
review file, using the prior release version as its filename:

```json
{
  "schema": 1,
  "scope": "reviewed-historical-apple-only-play-not-embedded",
  "version": "<actual prior published version>",
  "source": "<actual prior lightweight tag commit>",
  "previous": "<actual prior release source from its frozen receipt>",
  "source_sha256": "<exact versioned full English chapter fingerprint>",
  "excluded": [{
    "index": 2,
    "reason": "apple-only",
    "original_sha256": {
      "en-US": "<exact original bullet UTF-8 SHA-256>",
      "es": "<same locale-specific bullet SHA-256>",
      "pt-BR": "<same locale-specific bullet SHA-256>",
      "fr": "<same locale-specific bullet SHA-256>",
      "zh-Hans": "<same locale-specific bullet SHA-256>"
    },
    "source_fragment": {
      "name": "<exact Apple distribution install fragment filename>",
      "source_sha256": "<actual fragment UTF-8 SHA-256 including terminal LF>"
    }
  }]
}
```

Use only explicitly reviewed `apple-only` distribution preparation notes with
the exact immutable `install-ios-…`, `install-tvos-…`, `install-macos-…` or
`install-apple-…` receipt; the filename is an additional safety constraint,
never automatic semantic classification. Review every actual claim before
authoring. A genuine Android-applicable note or mixed Apple/Android note must
not be excluded even when a compact description is inconvenient. The verifier
requires the actual old source/previous first-parent addition of that exact
fragment, exact ordinary blob and all locale source reviews, exact old full
chapter fingerprint/index/category, and the original all-five packaged bullet
hashes. No mutable historical lookup or retroactive frozen history edit.

Do not add this review for the current candidate; use the existing original
source channel-scope gate for current preparation when its exact plan is known.
Both current product/control files absent leaves the original scope unchanged.
Only one present, mismatch, unsafe path, changed source or original locale,
unknown reasons/indices, existing historical-source scope conflict, or any
unreviewed original material holds instead of falling back. The cumulative
receipt records the actual old immutable fragment and source review proofs,
preserving original history/locale validation and all normal provider, ledger,
signing and size/claim limits.
