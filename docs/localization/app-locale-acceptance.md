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
commit personal device logs or screenshots. Feed a JSON receipt for the exact
source commit and exact inventory digest into the strict gate:

```sh
python3 tool/audit_locale_surfaces.py release --source-commit "$SOURCE_COMMIT" \
  --evidence "$EVIDENCE_JSON"
```

The receipt requires schema `1`, `inventory_sha256` from `inventory`,
`source_commit` (full SHA), and `sites` (map by source ID). Each site maps
`en`, `es` and `pt-BR` to its source disposition, observed copy, exact entry,
widget test path and installed evidence for its candidate platforms. Each
installed receipt names the source commit, package SHA-256, run/link, device
or emulator version, and `result`: `passed` or `not-available` with an
`availability_reason`. App-owned native rows need native installed
evidence rather than a Flutter widget test. Allowed review dispositions appear
in `SOURCE_DECISIONS`; EN must use `unchanged-english`.
For a passed runtime case, reference a real test result and recorded surface;
this tool verifies receipt completeness, not the content behind a run link.

Initially there is no complete evidence receipt. Do not confuse this PR, green
source checks, or an older private Preview install with locale release
readiness. Exhaustive product review must also add newly discovered states to
the audit, not infer their absence from a lexical scan.

## Bounded offline Android sessions

`tool/fixtures/android_locale_schedule.json` maps all 17 manual audit families
to Android session buckets, three locales, time estimates and a gate. Pick
the next independently useful action (30 minutes maximum before checkpointing).
The recommended order is A: admission/settings; B: catalog and canonical
texts; C: Help and native accessibility; D: recording, timeline and practice
(split into separate actions); E: storage and backup; F: playback and native
outputs. If a control cannot be safely executed offline, record it pending
and move to the next independent action. A device-only or policy-gated action
is not a direction to grant permission, change a system policy, connect a
guest, or reuse a failed/denied environment.

`tool/check_android_locale_acceptance.py` replays a compact *synthetic* Android
QA archive without ADB, network, extracts to disk, ROM dependencies, upload,
signing, or install. It matches the independently recorded archive digest,
source commit, installed APK digest and version codes; checks app identity
and synthetic backup-file retention before/after; validates the observed saved
names, paired cues, scoped Browse/Help routes and direct native probe
results. The earlier APK's own independent digest and certificate, the actual
API/ABI, exact AVD, guest-offline proof and source revision are still maintained
in the private installed run record; this replay does not establish them from
strings. Only run it on an independently collected test archive whose owner
authorized local synthetic data access.

```sh
python3 tool/check_android_locale_acceptance.py \
  --archive "$PRIVATE_SYNTHETIC_ARCHIVE" --archive-sha256 "$ARCHIVE_SHA256" \
  --source-commit "$PACKAGED_SOURCE" --package-sha256 "$INSTALLED_APK_SHA256" \
  --baseline-code "$OLD_CODE" --candidate-code "$NEW_CODE" \
  --labels "$PRIVATE_EXPECTED_LABEL_DIGESTS" --json
python3 -m unittest discover -s tool -p test_check_android_locale_acceptance.py
```

Generate the private policy independently from reviewed expected labels, not
from the observed UI. It is a JSON map of SHA-256 digests (UTF-8, no trailing
newline on each label). Keys are `wav` (unchanged synthetic named reference),
`timeline_es`, `timeline_pt`, `help_es`, `help_pt`, `about_es_prefix`,
`about_pt_prefix`, `start_pt_prefix`, `prep_pt_first_line`, and
`energy_pt_cues` (the exact two-cue display line in order). The repository
contains only invented labels in its test fixtures, not installed captures,
private policy, recordings, installer, file-system identifiers, secrets or
device details.

The CLI's observations are scoped, not the strict release receipt schema.
Cold manual title editing, activated Help suggestions, TalkBack audio, actual
additive restore, download/resume/cache, real official Smart media and
full-screen Visualizer, background native reminders and OS-specific
availability are not proven here. Do not enter older APK observations at the
newer signed SHA, claim a new OS from these Android runs, or pass otherwise
unverified release-site entries merely because their family appears.
