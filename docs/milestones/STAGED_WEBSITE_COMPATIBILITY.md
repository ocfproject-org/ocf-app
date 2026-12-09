# Staged website and native-reader compatibility receipt

This is a source-level regression receipt. It does not authorize publication,
platform packaging, a live deployment, or release of any draft locale.

## Exact public inputs and reproduction

- Website proposal [#74](https://github.com/ocfproject-org/open-consciousness-functions-audio/pull/74): `29981b2361d742358d27376ccfda59b0e3e837ca`.
- Canonical source checkout: `22e65458a575e0a876a46f5d76b779521f758dc4` (the site's `site/source.json` pin).
- Proposed app localization and parity stack [#21](https://github.com/ocfproject-org/ocf-app/pull/21): `93a143843170308749edf481c2cf73347b0f7616`.
- Published English catalog SHA-256: `ad49e049bf49964a8ddf300a2352d58a66a4a99ccde553f6f1c1600fd2cc5eee`.
- Rebuilt documentation index SHA-256: `7792ab2a8c46cb315b14e2d04d599106639d8534d8445d601945ef7c90490cf0`.
- Smart Play registry SHA-256: `50d392cf66cac35145ce4647ad9bc83ceb4274fad33217e509f7942f876cd42d`.
- Generated `site-build-receipt.json` SHA-256: `65db44df5861e254cdc1e017f82a226cfa0d5cbe00fa084318c48f774985a0b9`.

Use an independent scratch directory and the two pinned site/core checkouts.
Set `PYTHONPATH` to the canonical checkout's `scripts`, install that project's
exporter dependencies, and run `python -m ocf_tools.public_site_export`
with the canonical commit and `--output public-guide-export.json`.
Retrieve the published `catalog.json` and verify the pinned digest above.
For every published `txt` or `vtt` companion in the catalog, mirror
`https://ocfproject.org/transcripts/<asset_id>.<format>` under that filename;
require HTTP 200 without redirect and its catalog length and digest.
This stage used 178 TXT and 178 VTT sidecars (6,431,504 bytes total).

From the pinned website checkout, run its `scripts/build_public_site.py`
with `--site-root site --content-dir docs/website --source-pin site/source.json`,
the guide export and catalog as `--guide-export` and `--catalog`,
the canonical `docs/releases/OCF_HISTORICAL_LOOKUP_CURRENT.md` as
`--historical-reference`, and
`--published-transcript-mirror <mirror> --public-smart-play --output <stage>`.
Run `scripts/load_public_smart_play.py --site <stage>`, then
`scripts/validate_site.py <stage>`. This recreates the production-facing
stage, excluding the separate continuous-player experiment; it is not a
claim about the whole CI artifact or the current live site.

Serve that directory on loopback only. At the exact app ref, run
`flutter pub get --offline --enforce-lockfile` with the pinned cached SDK,
then `flutter test --no-pub test/staged_website_contract_test.dart
test/web_backup_test.dart test/app_localization_test.dart` with
`OCF_STAGED_WEBSITE_URL=http://127.0.0.1:<port>`. To repeat the one-off
exhaustive check, expand the stage reader test in scratch to iterate every
returned `OfficialAudio` and require its matched `ready.recording(audio)`
transcript to pass `fetch(client)` and its `encoding(OfficialRecordingFormat.flac)`
to be non-null. This checks text/digests/encoding identity, not downloading
or playing all audio.

## Results and remaining gate

- The same stage receipt was reproduced twice. Website validation and
  synthetic preference-backup tests passed. Seven sampled English canonical
  routes retained English paths and offered no locale alternates.
- The latest currently installed preview source (Alpha.120) and its
  Alpha.119 rollback source each passed 18 staged-reader and synthetic
  backup tests; both resolved all 178 original recording/transcript/FLAC
  associations. Their bundled catalog assets matched the retained packages;
  the installed Alpha.120 binary matched the retained Linux package.
  Alpha.119 is only rollback evidence, not an updated-app candidate.
- App proposal #21 independently passed 23 tests against that identical
  stage receipt, including all 178 receipt checks, matching English guides,
  synthetic backup, Smart Play metadata, and the English-only production
  locale gate. Its Spanish and Brazilian Portuguese UI fixtures remained
  private test coverage.
- No newly browser-exported backup, installed-app UI/playback, physical phone,
  full-size offline download, or cumulative localized installer was tested
  by this pass. The existing installed source already carries the
  review-gated locale readers and newer preview UX; do not substitute the
  older proposal source for a future cumulative localized build.
