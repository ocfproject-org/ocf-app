# Reviewed cumulative Google Play compact notes

This is Play listing text only. The original public release chapters, full
embedded in-app history and all four staged locale packs remain unchanged.
The cumulative admission first reconstructs every applicable published chapter
after the actual attested Play predecessor and validates all original locales,
chapter/source identities, channel scope and exact all-language deduplication.

Only when the complete notes exceed 500 characters in any language, every
unique applicable original bullet must have a reviewed compact manifest from
the **exact current product** source, byte-identical to the protected control
source. Under-limit complete notes do not use this alternate projection.

## Adding a reviewed entry

1. Start with the exact original English and four packaged translated bullet
   strings, including their bullet markers. SHA-256 each UTF-8 string; the
   manifest filename is SHA-256 of the canonical JSON mapping of locale to these
   hashes. Python `packaging/play/cumulative_compact.py` implements both.
2. Include an explicit allowlist of exact published occurrences: version,
   first-parent public tag commit, chapter source fingerprint, and bullet
   index. If the identical original vector appears in another version, review
   and add its exact occurrence rather than matching English alone.
3. Partition the **entire original string** for every locale, including
   punctuation and spaces, into labeled semantic claims in the same sequence.
   Review a nonempty concise localized counterpart for each claim, retaining
   all facts. Concatenate parts to form that locale's compact bullet. Hashes
   and full source partition coverage are machine-verifiable; semantic
   equivalence requires human source review and cannot be proven by a hash.
4. Check the cumulative notes for every locale: all unique applicable bullet
   counterparts must be present and each complete note ≤500 characters. A
   missing, malformed, changed or oversized manifest, changed locale text,
   unreviewed occurrence, or still-over-limit total holds the Play lane.
   No algorithmic truncation, unsupported additions, arbitrary translation,
   or dropping a feature is allowed.

## Authoring a new fragment before its first release

An explicit occurrence reference includes the published source commit SHA. A
new fragment cannot contain its own future commit SHA, so a reviewed **schema 2**
manifest adds exactly one `authored_fragment` object containing the fragment
filename and SHA-256 of its actual UTF-8 bytes (including its terminal LF).
Keep the same exact all-five-locale original hashes and complete claims; the
explicit `references` array may be empty only for schema 2. Existing schema
1 explicit occurrence manifests remain valid and are verified unchanged.

An authored selector is not a wildcard or a replacement for historical
references. In addition to the exact current product/control manifest match,
for each occurrence outside the explicit allowlist admission requires:

- an independently verified exact published chapter, original version-specific
  fingerprint, bullet index/category and source/previous first-parent range;
- that range's exact fragment addition and ordinary immutable fragment blob,
  matching the declared digest and literal frozen English bullet;
- the identical compact manifest bytes present **in that occurrence's own
  immutable source**, not merely today's worktree, product or control;
- exact localized registry evidence in that source (or an independently
  reviewed legacy chapter literal, with an exact full chapter required before
  the compositional registry exists). Conflicting source-language or locale
  review records always hold rather than fall back.

All original localized bullets still come from the verified frozen in-app
packs. No inferred translation, placeholder source, prospective version or
mutable lookup is accepted. Each verified authored occurrence records its
actual source/previous/tag-bound chapter, fragment, source review digest and
compact manifest digest in the cumulative admission receipt. If the same
literal is carried in a later verified release from its earlier published
baseline, the same proof must succeed independently for that exact occurrence.
A source that did not contain the identical authored receipt must supply the
usual explicit reviewed historical occurrence. The complete translated claim
coverage and 500-character per-language total remain unchanged.

The initial three manifests cover actual immutable public Alpha.310 TV
behavior (Apps/TV spacing/remote, slider adjustment and exit, fullscreen
Visualizer controls, clear missing-file-picker notice), Alpha.316/.317 Focus
Journey (real reading words and pacing, narration role and distinction between
Energy Ball/REBAL, exact editable Focus 10 default preparation, preservation
of block/scroll position after edits or recording), and Alpha.318–.321
source picker (saved-bed preview, pause/resume/stop, exact cached recording
verification without unrelated Library scans, and stop on exit). The four
identical later occurrences are deduped only after all five complete original
bullet strings match. The Chinese originals fit already and are kept intact.

Actual read-only replay of the .322 unsigned public signing input and the
verified immutable .295 predecessor showed three unique full bullets, which
exceed 500 in four locales. Applying these reviewed manifests to the same
verified originals in memory yields 500 EN, 499 ES, 499 PT-BR, 499 FR, and
288 Simplified Chinese characters. This is source review evidence only:
the older .322 product and public release do not contain these new manifests
and cannot be delivered with them. The next verified ordinary product must
contain the reviewed source and pass the unchanged Play writer's entire
admission, attestation, provider, and signing gates.
