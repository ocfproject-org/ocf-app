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
