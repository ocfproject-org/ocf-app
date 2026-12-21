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
