# Public OCF listening help

The bundled snapshot uses project-authored public website copy from
`ocfproject-org/open-consciousness-functions-audio`, exact website commit
`5c609991662703d66c94926c52c1affa0eaee374`. The canonical originals are
`docs/website/start-here.md`, `how-it-works.md`, `glossary.md`, and `smart-play.md`.
It keeps the original headings, order, words, and source URLs in a native
reader format. Third-party reference material is linked, not copied.

Regenerate from a reviewed published commit with
`python3 packaging/export-listening-help.py --repo PATH --commit FULL_SHA --output assets/help/listening-help.json`.
The generator intentionally accepts only these four sources and this
reviewed format. It is not a general Markdown renderer. Smart Play is
explicitly scoped to the website and links to its section within the
Listening Guide. The full Listening Guide and audio test remain separate.

The Spanish and Brazilian Portuguese overlays translate all four snapshots in
place. They must keep the English source commit, article IDs, section IDs, block
order, and link slots; link targets are read only from the vetted English bundle.
Each translated block is an array whose first element is its paragraph; remaining
elements translate the source link labels in order. Update both overlays when
changing the original bundle and run the locale coverage and navigation tests.
Command examples match the corresponding localized function guides. Do not
republish the English snapshot or substitute current website copy in the native
guide just to update a translation. The explicit website reference and its
original links stay distinct from the app workflow.

`release-notes-es.json` and `release-notes-pt-BR.json` are editable
release-note overlays on the original English changelog, not replacement release
histories. They preserve each version and date, and keep one translated block
per original block. Each record is bound to the SHA-256 of compact JSON UTF-8
`[original title, ...original rendered blocks]`, including rendered bullet and
emphasis markers. Read the package's actual English changelog after any release
notes have been generated. The tooling's `parse_release_notes` and
`fingerprint` functions produce this same receipt for a new release.

Add the exact new version's translated title, blocks and source receipt to
both packs before declaring localized notes available. In the final package
workspace, verify both full packs and explicitly admit the actual installed
version; for each tag use:

```sh
python3 packaging/check-localized-release-notes.py \
  --changelog CHANGELOG.md --locale "$tag" \
  --pack "assets/help/release-notes-$tag.json"
python3 packaging/check-localized-release-notes.py \
  --changelog CHANGELOG.md --locale "$tag" \
  --pack "assets/help/release-notes-$tag.json" --require-version "$version"
```

A missing, invalid or stale translation must not take the place of authentic
release information. Only that entry shows the exact English text with an
explicit language notice at runtime; the untranslated condition fails the
target-version verifier above. English reads its existing bundle unchanged.

Published Android Preview Alpha.238 carried 143 exact entries in its bundled
changelog, including release-generated entries beyond the repository history.
Both locale packs cover all 143, verified from the publicly released ARM64
Preview APK changelog (SHA-256
`682c5263305324292ff57b71581060f47806f3c6fd5841eec81f31560769d5dc`).
The earlier 49 source-bound translation records are unchanged. Additional
candidate or later release notes must be bound separately to their own exact
number and source text before they are offered in a localized build.
