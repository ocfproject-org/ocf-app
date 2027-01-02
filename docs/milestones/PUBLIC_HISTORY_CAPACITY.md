# Public release history capacity

The published Alpha.379 receipt replay verified 198 earlier public chapters. The former default limit of 200 would reject the 201st chapter, even when every receipt is valid. Alpha.379's release body is 34,460 UTF-8 bytes, its frozen snapshot marker 30,674 bytes, and its decoded bundled changelog 88,285 bytes.

Bound the verified chapter count at 1,000, each release body at 1 MiB, cumulative verified source bodies at 128 MiB, and the accumulated and final bundled history at the existing 1 MiB decoded cap. Preserve the existing 48,000-byte compressed snapshot marker cap; do not truncate, rewrite, or drop chapters to fit. An actual oversized snapshot still requires explicit storage-format work, not silent loss. This targeted control does not increase the marker cap, and it does not change publication eligibility or publish a new package.

Tests cover exact retention at 200/201, the 1,000 boundary and 1,001 rejection, invalid overrides, exact UTF-8 aggregate bounds, oversized source bodies and unchanged replay/idempotence. Prior exact-tag ownership, hash, and format validation remain mandatory.

## App-only display window

The Settings changelog shows the newest 100 public preview release chapters,
ordered by numeric build version (including the newest published candidate).
Private and prepared builds, bare tags and drafts are not public chapters.
Older published notes remain accessible from the GitHub releases link in the
Older releases section. Exact installed notes remain readable offline even
when older than the window or from a legacy private preview; these are
separate from the public history (and do not create more public entries). The
same source chapter selection occurs before localization, so every locale
shows the same releases; exact translation and English fallback rules remain.

This is only a display projection. Keep full frozen history, exact archived
release bodies and complete localized source packs. Update-notice ranges and
Google Play cumulative notes continue to use the entire verified applicable
history, including a predecessor or change outside the displayed 100. The
separate archived history and snapshot capacity limits above are unchanged.
