# App prerelease notes

Use [Conventional Changelog’s Angular preset](https://github.com/conventional-changelog/conventional-changelog) for new changes and squash subjects:
`type(scope): short imperative summary`. For example,
`fix(playback): keep offline playback on the selected format` or
`feat(library): show which sessions use a recording`. Prefer `feat`, `fix`
and routine types such as `docs`, `test`, `refactor`, `ci`, `build`, or
`chore`. Scope is optional; for a breaking change use a `BREAKING CHANGE:`
footer and explain the required migration in the reviewed release fragment.
Do not rewrite already-pushed history to retrofit the convention.

Both the first-parent alpha bump and the release-note range derive from exact
Git commits. A merge gets the next alpha slot; a retry keeps the same slot and
reuses the recorded previous release once the plan is reserved. A commit's
type does not create a special alpha, keep an installer back, or authorize
publishing. The release workflow uses reviewed fragments first. On a
first-parent commit that adds none, the pinned Angular parser may include a
filtered `feat`, `fix`, or `perf` subject as a fallback. Bodies, links, issue
references and routine maintenance are excluded. Write a curated fragment
whenever the title is not enough to explain the user-facing change. Private
preview notes continue to use only reviewed fragments.

Add a new file under release-notes/fragments in the PR that makes a user-facing
change. Review it as public copy. Use one plain-text line, at most 280 characters,
with no URLs, personal data, credentials, or unpublished material. Choose a
unique lowercase file name ending in .txt, with one of these prefixes:

- feature- for new capabilities. Add the matching [feature documentation entry](../docs/FEATURE_COVERAGE.md).
- fix- for fixes people can notice.
- locale- for language or translation changes.
- install- for installation or update notes.

For example, fix-download-progress.txt might say that download progress now
appears beneath the playback controls. Once a fragment has merged, do not
rename, edit or remove it. If a correction is needed, add a new note instead.
Every normal release requires an added, specific reviewed fragment and its
exact four localized records, even if the change is release engineering,
distribution, documentation, or testing rather than an app feature. Name the
actual changed subsystem and its impact; label Store-only preparation honestly.
Do not write "Maintenance release. No user-facing app changes." or imply that
a source change is installed or approved. No auto-generated commit subject may
substitute for a reviewed fragment after the new source-bound gate activates.
The release freeze refuses missing/generic notes, even if an earlier published
range contributes notes. Exact additive changelog-only reconciliation remains
a no-release operation and older tagged sources retain original frozen bytes.

Add a matching append-only entry in `release-notes/localized-fragments.json`.
Each key is the fragment's filename; `text` is the exact single English line,
`source_sha256` is SHA256 of that UTF-8 line with exactly one terminal LF,
and `locales` contains one reviewed line in each of `es`, `pt-BR`, `fr`,
`zh-Hans`. Use real translation review and include all claims. New chapters
compose exact translated literals, preserving order and headings across merged
ranges, while existing whole-chapter reviews continue to cover historical
snapshots. The existing Play cumulative gate still counts all applicable
bullets and requires complete reviewed compact coverage above 500 characters;
it never silently drops a claim.

See the [source-bound supplemental review of .294–.338](historical-294-338-review.md)
for the actual changes hidden by previous generic notes. It does not rewrite the
already-frozen public release chapters or signed artifacts.

The generator takes the version planner's alpha version and two exact Git
commit SHAs: the previous published release source and the candidate. For the
first release, explicitly choose the reviewed starting commit. Both commits
and their ancestry must be available in the app checkout. Newly added
fragments and eligible subjects in that range are grouped consistently. To
rehearse the workflow path locally on Node 22 or newer, install with
`npm ci --prefix packaging/conventional-notes --ignore-scripts` and set
`OCF_CONVENTIONAL_NOTES=1` when invoking the renderer.
The generator prints Markdown; it does not tag, publish, sign or update the
source tree. Verified packages are the source of minimum OS, signing, download,
hash and install or update details, not CI logs or commit messages.

For a signed private preview, render with `--bundled --private` from its last
delivered source **before** packaging Flutter assets. Render into a temporary
file and replace the build checkout's `CHANGELOG.md` only on success. Use a
clean build checkout; do not commit generated build-only notes. Verify the
actual delivery APK with `packaging/check-android-delivery.py`, which requires
the preview's declared version in the bundled notes. Pass `--version-name` for
other Android delivery channels. For other platforms use
`python3 packaging/bundled_changelog.py VERSION FILE` on the extracted asset,
or specify its exact `--member` for ZIP-based installers.

For subsequent LAN builds, also pass `--prior-history` (the changelog asset
extracted from the last verified delivered APK) and `--prior-version`. This
carries forward already-shipped entries without overwriting corrected source
history. Do not use a draft package as the history source.

### Repository changelog reconciliation

The tracked `CHANGELOG.md` is updated from the exact published release notes
and their frozen bundled-history receipt, never from a not-yet-published
candidate. The `Repository changelog reconciliation` workflow runs after a
successful normal main release and can be dispatched to repair any missed
publication. It generates the verified Markdown and source/digest receipt;
existing chapters and the separate Unreleased section are preserved. The
repository's authorized release supervisor reconciles that receipt against
current main and submits a normal changelog-only pull request with required
checks intact. The workflow also produces the four verified locale packs; missing
maintenance entries reuse an existing exact translated template, while feature
chapters require an exact reviewed chapter receipt (see below). GitHub's default token is read-only here and does not create
PRs; no branch protection bypass is needed. A changelog-only main change does
not trigger another app release, avoiding a feedback loop; a change with any
other file still triggers normal release automation except the exact additive
reviewed translations accompanying the root changelog. Existing translation
edits and unrelated source changes still trigger normal builds. Alpha allocation remains
first-parent based, so a documentation-only synchronization may leave an
unused number. Manual release dispatch is unchanged.

### Frozen localized notes in ordinary build packages

For ordinary Android Play and both direct Preview architectures, Linux and
Windows, the release automation materializes all four localized in-app note
packs in the disposable source archive **after** copying the exact frozen
English changelog. It verifies the frozen Markdown SHA-256, preserves existing
translations, and verifies every localized file in the package against
independently generated exact bytes. The source checkout, historical manual
replay, and released artifacts are not rewritten. Missing maintenance chapters
reuse the reviewed Alpha.293 maintenance translation only if the complete
English chapter matches that template. Missing or changed feature translations
stop the build unless an exact reviewed receipt exists.

To author a feature chapter without guessing the eventual version, use the
optional `release-notes/localized-chapters.json` manifest. Schema 1 contains a
`chapters` array. Every chapter has:
- `blocks`: the exact full English chapter blocks from
  `packaging/check-localized-release-notes.py`'s `parse_release_notes`,
  including introductory text, section labels and bullet markers ( `• ` ).
- `source_sha256`: the same checker's
  `fingerprint("public prerelease", blocks)`.
- `locales`: exactly `es`, `pt-BR`, `fr`, and `zh-Hans`; each entry supplies
  `title_suffix` beginning with `— ` (no version number) and translated
  `blocks` in identical count and sequence.

The manifest is optional for maintenance-only changes. It authorizes only an
exact full English public prerelease chapter, not a fragment, an unknown mixed
chapter or a previous translation rewrite. An exact alternative aggregate
chapter may cover intervening unpublished changes if the prior release stalls;
any overlapping bullet must retain literally identical text in all four
localized receipts. Repeated bullets inside one chapter are rejected. During staging the real release
version is prepended to each localized title; the app's normal full versioned
source fingerprint is computed from the exact frozen chapter. The repository
reconciliation uses the same reviewed receipts after publication, preserving
the complete existing English history and localized records.

Future ordinary Apple signed product staging should invoke the same helper on
its disposable archive, after copying the frozen English changelog, and verify
the installed Flutter asset bytes against the exact source. This change does
not alter existing pinned Apple signing/rehearsal source or private replay.

### Android Preview version high-water mark

The ordinary first-parent release mapping is unchanged through public
Alpha.238 (`829e9ca00a898f56bb7781dfd5947aedf99ecf3e`). The next unused
public version is Alpha.245, then Alpha.246; the first-parent position
continues to determine the result for retries. Alpha.239 through Alpha.244
(Android Preview codes 2239–2244) are permanently reserved for the separate
nonpublic test lane under the same app identity. The public train must not
create or reuse any of those tags or versions. A new public allocation
fails if any reserved tag or GitHub release record already exists, including
a draft. This gap does not reserve a particular future commit or release.

The production planner verifies the first-parent public anchor, the
published Alpha.238 Android APK checksum record, and any existing planned
release against its exact source tag and asset version before creating a
new tag. A missing anchor or conflicting version is an error, not a reason
to renumber older releases or move their tags. Play version-code policy,
package identity, signing and distribution remain separate and unchanged.
