# Regular desktop locale payloads

Each ordinary main-push release builds the full provisional Spanish, Brazilian Portuguese, French and Simplified Chinese text payload for the independently verified Linux DEB and Windows portable ZIP. The pinned Core and Audio projection generates all 33 localized resources and checks the five canonical English files without changing English. The staged checkout is an exact Git archive with LF byte preservation and the frozen bundled changelog. Native locale receipt and package identity are checked before and after compilation and again by the independent artifact verifier.

Windows Setup consumes only the verified same-run portable ZIP; its standard-account install/upgrade checks and separate append-only publication remain intact. A failing platform cannot hold back independently verified artifacts. Exact historical manual replays retain their original package path, and the dedicated desktop rehearsal cannot tag, publish, sign Android, or submit to a store.

Verification before activation:

- Full staged offline EN/ES/PT-BR route test, exact Linux and Windows package verification, native launch, and current Linux extracted release selector/persistence/corrupt-payload English-only fallback: [rehearsal](https://github.com/ocfproject-org/ocf-app/pull/408).
- Actual Windows standard-account portable and same-ZIP Setup selectors, locale persistence after process restart and corrupt-payload fail-closed behavior: [acceptance](https://github.com/ocfproject-org/ocf-app/pull/409).
- Each ordinary release independently checks package bytes, exact receipt, frozen history, native Linux package admission, and Windows Setup standard-account upgrade from the verified same-run portable payload.

Official recordings remain in their original language. These payloads do not synthesize translated recordings. Physical display and audio-device acceptance remain separate from the isolated tests.
