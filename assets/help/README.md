# Public OCF listening help

The bundled snapshot uses project-authored public website copy from
`ocfproject-org/open-consciousness-functions-audio`, exact website commit
`5c609991662703d66c94926c52c1affa0eaee374`. The canonical originals are
`docs/website/start-here.md`, `how-it-works.md`, and `glossary.md`.
It keeps the original headings, order, words, and source URLs in a native
reader format. Third-party reference material is linked, not copied.

Regenerate from a reviewed published commit with
`python3 packaging/export-listening-help.py --repo PATH --commit FULL_SHA --output assets/help/listening-help.json`.
The generator intentionally accepts only these three pages and this
reviewed format. It is not a general Markdown renderer. Availability of the
three articles offline does not establish full information parity with
the website; the dedicated Listening Guide and Smart Play Help are separate.
