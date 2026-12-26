# Simplified Chinese draft QA checkpoint

Exact App source baseline: 0ff96ef496d6e9b6b640827aa9dcedfa9066f481.
All product localization files, canonical assets, Android native source and
admission/packaging files remain byte-for-byte identical to that baseline.

Checks completed:
- Complete deterministic validation of 2,068 ARB keys and metadata, 4+45
  Android resource shapes/placeholders, 4 website-reference articles, 15
  contextual articles, 186 published releases and all 167 manual adapter
  copy call sites. Full exact .287 release fingerprints passed.
- Flutter 3.50.1 generator succeeded in disposable scratch for explicit zh_Hans
  and mechanically generated zh fallback. No fallback locale is admitted.
- Source-receipt-bound manual candidate generator created 17 scratch Dart
  copies. Dart parse/format succeeded and focused analyzer found no issues.
- Scratch CJK test using material_ui and actual installed Noto CJK font:
  360px/200% text, ICU placeholders, wrap controls and scrollable dialog passed.
- Detached actual App scratch candidate: the production localized listening
  help reader, Chinese substring search, native contextual guides, real
  Smart Play/Farfield and website-backup manual adapters, actual TimelinePage
  at 360px/200% CJK text, exact Alpha.287 changelog display all passed.
  Changelog locale lookup was explicitly overridden only in scratch to
  test the full record pack before product admission.
- Combined scratch runtime and existing-language regressions: 39 passed
  (listening help, website-backup localized import, cumulative changelog).
  An existing listening-help widget hit-test warning was emitted, not a failure.

Not yet verified: admitted package or selection, original-language regression
through each platform's installed binary, complete CJK device font/screen
reader and keyboard walkthrough, Core or Audio-projected pinned assets,
native notification delivery, localized official content boundary routes
requiring those exact admitted sources. No native runtime claim based on
resource validation alone. No production installer, signing, release, pinning,
or language activation performed.
