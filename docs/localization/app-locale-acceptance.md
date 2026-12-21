# Native app localization acceptance

Keep existing English wording, routes, settings and behavior unchanged. Before
making Spanish or Brazilian Portuguese generally available, check the exact build
for every supported page, menu, dialog and state. Matching ARB key counts does
not prove UI coverage. A compile check, a test in another OS, a translated pack,
or a single screenshot is not installed acceptance.

## Numbers are not evidence

`tool/audit_locale_surfaces.py` records source sites for navigation, rendered
pages, menus, dialogs, input controls, asynchronous/presentation feedback,
obvious direct display literals, and native notification or permission copy.
It also records a small manual inventory for content-backed screens and dynamic
states the scanner cannot infer. Several sites can belong to the same actual
screen. Some shared Dart sites aren't reachable on every platform, so document
availability with real product evidence rather than silently dropping them.
A count of zero untranslated literals does not prove there are none: this is a
lexical discovery tool, not semantic Dart analysis or translation review.

The generated report has the source line, widget/class owner, route family,
and candidate platforms. Where a caller is dynamic, follow it from the visible
app entry point, record the actual taps in the run receipt, and add it to
the maintained route map if it is useful across releases. In particular, test
phone, tablet and desktop navigation when they present different controls.

```sh
python3 tool/audit_locale_surfaces.py inventory > /tmp/ocf-app-locale-inventory.json
python3 tool/audit_locale_surfaces.py check
python3 -m unittest discover -s tool -p test_audit_locale_surfaces.py
```

When a new or changed site is expected, inspect the report and refresh the
snapshot: `python3 tool/audit_locale_surfaces.py snapshot > docs/localization/app-surface-inventory.json`.
Don't refresh simply to silence a CI failure. Routine PR CI detects inventory
drift; it does not withhold unrelated English releases.

## Required walkthrough

Every catalog row, guide, section, search result and affirmation must also be
checked by stable-ID data assertions for each locale. Use actual UI routes to
exercise the resulting views, and track each menu action/dynamic state as well
as each initial screen.

| Entry/family | Branches to exercise |
|---|---|
| Fresh install, device settings, welcome | EN/ES/PT-BR, unsupported locale, persisted override, dismiss/reopen, system permissions |
| Play > Official recordings | List, category/filter/favorite/learned menus, multiple cues in canonical order, detail, latest/prior editions, Preparation Learning, transcript, Smart Play, file format/copy/keep offline |
| Play > Quick Play / Now Playing | Source and preset picker, timer/time picker, ambience, expanded/collapsed state, Visualizer and its first-use/preset/fullscreen displays, completion and interruption |
| Offline editions and individual downloads | Queue, progress, background, silent completion, repair/resume, missing/damaged, offline reopen and play |
| Create and Library | Personal Function snippets and shared voice, real recorder/audition, timeline edit/validation, saved/open/delete/replace, Library action failures and export |
| Practice / My Morning | All localized collection data, cue picker, own affirmations, recorded track selection, empty/search/restore |
| Settings | Every dropdown, layout and theme, date/time, stereo, audio preferences, reality checks and reminders, OS-specific controls, toggle and disabled explanations |
| Backup/restore, Storage, Diagnostics | Full and selective, confirm/cancel, matches/replace, permission denial, in-use disclosures, picker and sanitized report, cache removal/error |
| Info/Help | Context icons, Start here, every article and section, offline search/open, Privacy, About, project links, license and changelog |
| Platform surfaces | In-app controls plus app-owned native permission descriptions, notifications/actions, file/error dialogs and status copy |

Proper names and original filenames need not be translated; user-authored
content and OS-owned strings are not rewritten. English official recordings
stay available with an honest audio-language label. Native UI titles, commands,
instructions and translated transcripts are not exempt because audio is English.
Record which labels are exempt and why. Do not report a dormant or unsupported
route as passed; capture separate availability evidence for that exact platform.

Retain EN expected text/UI behavior checks against the previous approved EN
build. This requires comparison, not just recording the new app in English.
Use synthetic backups/audio and disposable devices, not owner data. Audit
errors like offline/permission denied with deterministic failure fixtures.
Review copy for accidental fallback, semantic/accessible labels, unclipped
layout, correct plural/variable substitutions, and local search/navigation.

## Promote a localized package, not an inventory

Store proof alongside the release candidate's private test artifacts; do not
commit personal device logs or screenshots. Give the strict gate both the UI
evidence and a separate manifest from the exact verified release build:

```sh
python3 tool/audit_locale_surfaces.py release --source-commit "$SOURCE_COMMIT" \
  --artifacts "$EXPECTED_ARTIFACTS_JSON" --evidence "$EVIDENCE_JSON"
```

The artifact manifest uses schema `1`, `source_commit` (full SHA), and
`targets`, a map of unique installer IDs to objects with `platform` and
`package_sha256`. Enumerate every shipped installer variant covered by the
release, e.g. separate APK architectures and desktop installer types. Copy
package hashes from independently verified shipping artifacts, not from UI
receipts; choose unambiguous target IDs that distinguish architecture, package
type and channel when applicable. A strict all-platform audit requires at
least one actual artifact for each inventoried OS; omitting an unavailable
installer/OS is not evidence that it passed.

The release receipt uses schema `2`, `inventory_sha256` from `inventory`,
`source_commit` (full SHA), and `sites` (map by source ID). Each site maps
`en`, `es` and `pt-BR` to its source disposition, observed copy, exact entry,
widget test path and installed evidence. App-owned native rows need native
installed evidence rather than a Flutter widget test. EN must use
`unchanged-english`; other dispositions appear in `SOURCE_DECISIONS`.

Place each installed proof at `sites[site][locale].installed[platform][target]`
and name the source commit, exact expected package SHA-256, run/link,
device or emulator version, and `result`: `passed` or `not-available`.
`not-available` also requires an `availability_reason` observed on that
specific installer, not a missing install/test. Each locale's proof must
match every expected target for the site's platform: sharing a source commit
does not let different bytes or another installer substitute. Unknown
locales/targets are rejected. Every installer must have at least one passed
site in each locale; acknowledging unavailable individual routes cannot
stand in for running that locale at all. Source-only `check` is unchanged; legacy
single-installer schema `1` receipts cannot qualify for strict release.

A tested install payload is not interchangeable with a pre-store upload
bundle. Bind the manifest to the distribution target reviewers actually
verify and review store-generated payload provenance separately. The gate
checks matching identities and completeness, not the reality of a run or
the completeness of the supplied target list; still review it against the
approved release outputs and the actual recorded UI results.

Initially there is no complete evidence receipt. Do not confuse this PR, green
source checks, or an older private Preview install with locale release
readiness. Exhaustive product review must also add newly discovered states to
the audit, not infer their absence from a lexical scan.
