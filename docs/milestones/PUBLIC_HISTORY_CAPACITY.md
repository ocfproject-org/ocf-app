# Public release history capacity

The published Alpha.379 receipt replay verified 198 earlier public chapters. The former default limit of 200 would reject the 201st chapter, even when every receipt is valid. Alpha.379's release body is 34,460 UTF-8 bytes, its frozen snapshot marker 30,674 bytes, and its decoded bundled changelog 88,285 bytes.

Bound the verified chapter count at 1,000, each release body at 1 MiB, cumulative verified source bodies at 128 MiB, and the accumulated and final bundled history at the existing 1 MiB decoded cap. Preserve the existing 48,000-byte compressed snapshot marker cap; do not truncate, rewrite, or drop chapters to fit. An actual oversized snapshot still requires explicit storage-format work, not silent loss. This targeted control does not increase the marker cap, and it does not change publication eligibility or publish a new package.

Tests cover exact retention at 200/201, the 1,000 boundary and 1,001 rejection, invalid overrides, exact UTF-8 aggregate bounds, oversized source bodies and unchanged replay/idempotence. Prior exact-tag ownership, hash, and format validation remain mandatory.

## App-only history window

A source containing `packaging/inapp-history-window.json` now freezes its
**latest 100 published preview versions**, including the current release.
The ordinary freeze and first-publication validator use the same deterministic
version-ordered projection of verified public notes and explicitly public
tracked legacy chapters. Drafts, failed gaps, private/prepared tracked
versions and future versions are not shown. Actual public release notes,
tracked repository history, old frozen snapshots and cumulative Play Store
notes are unchanged. Packaged localized notes are limited to the exact new
window; tracked translations are not deleted.

The ordinary bounded collector still validates every consulted owned public
receipt, including older discarded chapters, and detects duplicate versions
and sources across the entire inventory. It retains only the newest 99 prior
verified chapter bodies and applies byte budgets to that retained window;
valid public history exceeding 1,000 releases is not itself a release blocker.
The older full-audit API retains its separate 1,000-entry and aggregate body
budgets. Existing per-receipt bounds, final 1 MiB decoded limit and 48,000-byte
encoded marker limit remain unchanged; a selected oversized or malformed
chapter fails rather than silently dropping a release to fit.
