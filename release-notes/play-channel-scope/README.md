# Optional exact Google Play channel scope

Ordinary release history and the in-app English and translated changelog remain
unchanged. Use a scope manifest only when specific approved release-note bullets
apply exclusively to an Apple app or the directly distributed GitHub Preview
Android app; never infer scope from wording. The Play workflow consumes the
manifest in the **exact product source**, not a later automation checkout.

When the actual release plan is known, create a reviewed
`release-notes/play-channel-scope/<actual-version>.json`:

```json
{
  "schema": 1,
  "source_sha256": "<exact localized-note fingerprint of the release title and all English blocks>",
  "excluded": [
    {
      "index": 2,
      "reason": "apple-only",
      "bullet_sha256": "<SHA-256 of the exact normalized English bullet including the • and space>"
    }
  ]
}
```

The only reasons are `apple-only` and `github-preview-only`. An index is the
zero-based index in the normalized English block sequence (including section
headings); it must refer to a real bullet. The source fingerprint and each
bullet hash are checked. No heuristic filtering, no rewriting user-facing notes,
and no retroactive scope files for frozen versions. All original translated
blocks must remain exact and valid even when a bullet is excluded from Play.

If eligible bullets remain, Play includes their aligned approved translations,
subject to the existing whole-bullet length limit. If all bullets are excluded,
Play uses reviewed native-language channel maintenance text explicitly saying
that the Google Play app has no user-facing changes. The admission receipt
records the scope manifest digest and excluded bullet identities. Existing
version-bound compact note packs cannot override a channel scope.

This directory provides the mechanism only. It does not reserve a version or
modify a frozen release, and no manifest should be created until the actual
release plan and channel classification are reviewed.
