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
