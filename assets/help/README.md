# Public OCF listening help

The bundled snapshot uses project-authored public website copy from
`ocfproject-org/open-consciousness-functions-audio`, exact website commit
`5c609991662703d66c94926c52c1affa0eaee374`. The canonical originals are
`docs/website/start-here.md`, `how-it-works.md`, `glossary.md`, and `smart-play.md`.
It keeps the original headings, order, words, and source URLs in a native
reader format. Third-party reference material is linked, not copied.

Regenerate from a reviewed published commit with
`python3 packaging/export-listening-help.py --repo PATH --commit FULL_SHA --output assets/help/listening-help.json`.
The four canonical source blobs were independently compared against current public Audio/website main on 2026-12-26; they are byte-identical to the pinned website commit. The reference snapshot therefore remains unchanged.
The generator intentionally accepts only these four sources and this
reviewed format. It is not a general Markdown renderer. Smart Play is
explicitly scoped to the website and links to its section within the
Listening Guide. The full Listening Guide and audio test remain separate.

## Localized bundled release-note receipts

The Spanish and Brazilian Portuguese note archives include previously
published versions that are not all present in the source checkout's
`CHANGELOG.md`. The native reader only displays entries from the bundled
English source, and accepts a translation only when its exact heading and
paragraph fingerprint matches.

Run the read-only verifier against the actual English changelog asset and
its matching locale pack. Without `--require-version`, it checks every
release entry in that English asset; unrelated archive records are not
displayed or treated as admitted by this check. To require a particular
installer's exact release, supply its version (repeat for several versions):

```sh
python3 packaging/check-localized-release-notes.py \
  --changelog /path/to/extracted/CHANGELOG.md \
  --pack /path/to/extracted/assets/help/release-notes-es.json \
  --locale es --require-version 0.1.0-alpha.247
```

Repeat with `--locale pt-BR` and the Portuguese pack. Unknown, missing, stale,
blank, mismatched-locale or wrong-shaped records fail verification. Do not
rewrite published English release history to pass a translation receipt.
The app continues to show the exact English note and its language notice
when a translation is missing or invalid. This verifier is a source-only
acceptance tool; it does not alter packaging, activate locales, or publish
a release.
