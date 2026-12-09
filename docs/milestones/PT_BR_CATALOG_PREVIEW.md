# Internal Brazilian Portuguese catalog preview

The exact public Brazilian Portuguese function and shared source is core
`8f2c3b2c7daa4f8f398ba5682051d8ab5b4b7e4f`. Use reconciled exporter head
`4acd4c7617cea502bd81eee006473b10a12b33f0`, which preserves that content and
adds only the draft-title resolution for EXP-005 and EXP-007. This exports
59 exact-locale provisional function payloads, 59 native personal recording
plans and 235 exact native prompts; no exclusions and no English fallback.

The Portuguese catalog is independently pinned. Its bundled bytes have
SHA-256 `846fecc4404cc697745f23e529e6a4c3dc0da66425fef6565894128371226a3a`.
The existing Spanish asset is unchanged. The same reader checks the locale,
status, source revision, inventory, payload hashes, and exact pinned native
timing. Recording identifiers include locale and wording hashes so drafts
cannot adopt another language's takes. This is local self-recording only;
no official Portuguese audio, production locale approval, automatic locale
selection, audio download, or change to learned/edition identity.

For a later internal build:

- Set `OCF_PROVISIONAL_TEXT_PREVIEW=true` and `OCF_PT_BR_CATALOG_PREVIEW=true`
  to open **Português (Brasil) · rascunho** from a function guide.
- Set `OCF_PT_BR_CATALOG_PREVIEW=true` and
  `OCF_PT_BR_PERSONAL_RECORDING_PREVIEW=true` for the explicit Portuguese
  personal recorder entry under Create. This uses the existing default
  waking template; it does not offer a localization of official recordings
  or third-party affirmations.

Regenerate with core's Python dependencies installed and its checkout on
the exact source/exporter commit:

```sh
python3 tool/export-pt-br-app-preview.py /path/to/public/core \
  4acd4c7617cea502bd81eee006473b10a12b33f0
```

Review the resulting catalog hash before updating the loader pin. The
producer requires all 59 functions and all 235 exact native prompts.
The two shared-state lines use exact Portuguese draft literals and the
canonical shared-state registry's allowed selector/authorized resource
pairs. This scoped packaging does not change the shared-state production
renderer, expand generic draft commands, or treat unreviewed words as
production-authorized.

This source checkpoint was materialized and formatted only. No app build,
test, device run, spoken review, audio generation, merge, or release.
