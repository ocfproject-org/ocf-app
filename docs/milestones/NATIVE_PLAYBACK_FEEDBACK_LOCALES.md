# Native playback feedback for Spanish and Brazilian Portuguese

The source draft maps ten stable IDs to neutral Spanish and Brazilian
Portuguese. Existing English ARB `customMix` can supply the Custom mix label;
no second translation ID is needed. A generated fallback title may be
localized in presentation only. Do not rename a saved item, user-provided
track title, media file, session mode ID or metadata token.

| Surface | Source at pinned app commit | Presentation rule |
| --- | --- | --- |
| Local start | `lib/main.dart:2227–2290` | Distinguish local files, generated noise and timeline playback by the actual operation. |
| Failed seek | `lib/main.dart:2325–2334` | Keep the unchanged-position message for a failed seek with that guarantee, and preserve the native position. |
| Shared transport | `lib/main.dart:2340–2353`, `lib/engine.dart:260–267` | Do not suggest changing download format or network settings for a local output-route error. |
| Engine availability and creation | `lib/engine.dart:160–180` | An unsupported build is not a failed output initialization. Avoid translating a stale OS support list; the Apple preview already uses platform-neutral language. |
| Timeline startup | `lib/engine.dart:546–554` | A timeline failure may call for checking block timing or an input file. |

Resolve by a stable typed reason or operation context, not by matching
exception prose. Report unknown issues with a bounded user-facing summary;
do not expose file names, paths, URLs or raw exception strings in shared
diagnostics. Preserve the existing opt-in and sanitized classification in
`lib/diagnostics.dart`. Later verification should exercise failed local
playback, an unavailable engine, and an unchanged position after a failed
seek, independently from downloaded-audio handling. This source checkpoint
changes no runtime behavior and ran no tests.
