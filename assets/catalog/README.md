# Bundled OCF browsing data

These are public metadata files, not audio. They are the source website's
generated indexes copied byte-for-byte on 2026-12-03 UTC:

| File | Source | SHA-256 |
| --- | --- | --- |
| catalog.json | https://ocfproject.org/catalog.json | ad49e049bf49964a8ddf300a2352d58a66a4a99ccde553f6f1c1600fd2cc5eee |
| documentation-index.json | https://ocfproject.org/documentation-index.json | 7792ab2a8c46cb315b14e2d04d599106639d8534d8445d601945ef7c90490cf0 |

Refresh bundled data from the generated site, not by editing entries.
A valid complete refreshed catalog takes precedence over the bundle;
a legacy single-entry cache does not. Opening the browser reads only
local metadata. Playback still validates the publication manifest and
recording bytes on a user-requested download.

## Native written guides and recording transcripts

`function-guides.json` is a generated projection of the reviewed public site
guide export, Function Chains, and the bundled `catalog.json`. It includes no
narration files, draft procedures, or relationship proposals. Function history
is bounded to the same latest five canonical-file revisions as the public site;
recording release notes are separate and speak for the release, not necessarily
the selected function.

| Input | Exact revision or digest |
| --- | --- |
| Public website checkout | `5c609991662703d66c94926c52c1affa0eaee374` |
| Public canonical source pin | `22e65458a575e0a876a46f5d76b779521f758dc4` |
| Generated bundle SHA-256 | `49eed0110f371b2d8816e671f9f7c1c1fe464d401c3771f358a617298aa18394` |

From the app checkout, regenerate with the public website checkout and a full
canonical Git checkout at its `site/source.json` pin. Use the canonical
project's Python environment (Python 3.10+ and the exporter dependencies):

```sh
python3 packaging/project-function-guides.py <website checkout> <source checkout> assets/catalog/function-guides.json
```

The text guides work offline. On explicit request, an exact-edition transcript
is read from a ready offline edition pack when present and independently
verified. It otherwise uses the established public OCF website mirror.
Both routes enforce length, SHA-256, and UTF-8 verification; an online read
alone does not save the transcript. The transcript is not a substitute
for a session's audio. An edition added by runtime
catalog refresh without a matching bundled receipt has no transcript or
recording release notes until the app's projection is refreshed. There is no
fallback to another edition, locale, narrator, or to current guide wording.

### Provisional standalone Preparation Learning text

`preparation-locales-draft/` holds the untimed, text-only standalone session in
Spanish and Brazilian Portuguese, not a transcript synchronized to any audio
edition. The pack retains the canonical Preparation identity and records the
exact Core source revision. The official recording and its exact-edition
transcripts keep their original language, identity and timing.

The private locale workflow admits only exact pinned bytes for the requested
locale; the normal App manifest and Android delivery guard exclude the drafts.
To verify the projections from the pinned Core checkout:

```sh
PYTHONPATH=<pinned Core checkout>/scripts python3 tool/project-private-preparation-receipts.py
```

This checks the full 52-event order, the three exact open and three close cue
bindings, and byte parity with the standalone site transcript. It never
authorizes or renders localized audio.
