# Private App locale preview: Personal Functions, affirmations, guides, and Morning Cues

This source-only tooling is for isolated acceptance on App `660b07bdba11a86eaafdfb57fa81f1448438b443`. It is not a public locale rollout. Applying the patch does not change the ordinary startup, assets, approved choices, reviewed-guide loaders, or store/release paths.

1. Extract the pinned source into `mktemp -d /tmp/ocf-private-locale.XXXXXXXX`. Apply this tooling patch in the disposable archive. Do not use your main Git checkout or actual App storage.
2. Use the previously verified exact `es.json` and `pt-BR.json` Personal Function assets, 59 plans and 2,556 events each. Regenerate the separate 783-ID affirmation projections from existing Audio translations at `ce595bfba06d16eb0e97ccfc4c93dfa56280d5fe`. Fetch `site/assets/js/affirmations-data.js` as `canonical.js` and `docs/localization/affirmations-drafts/{es,pt-BR}.json`, then use the existing `node tool/pack_practice_affirmations_locale.cjs INPUT/canonical.js assets/practice/affirmations.json INPUT/LOCALE.json LOCALE PRACTICE/packed-LOCALE.json`. No new translation happens in this step.
3. From the archive run `python3 tool/stage-private-locale-preview.py --private-provisional "$PWD" PERSONAL_RECEIPTS PRACTICE_RECEIPTS MORNING_RECEIPTS`. It checks the exact App source, both canonical English catalogs, canonical guide sources, both script and practice receipt digests, all six checked-in guide draft digests, and both exact Morning Cue projections before changing the scratch archive.
4. Only for that disposable preview, pass `--dart-define=OCF_PRIVATE_PROVISIONAL_LOCALES=true` and use a separate scratch app profile. On Linux put `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, and `XDG_RUNTIME_DIR` under the disposable archive. Startup verifies all exact assets again and keeps normal Settings disabled if anything is missing or changed. The explicit unavailable screen offers Continue in English. Without the flag, normal startup and reviewed guide loading remain unchanged. Production workflows must never build directly from the staged archive, regardless of flag.
5. Test the normal Settings selector, Create/Personal Function/Shared Voice Setup, Affirmations, My Morning, and Official Browse/Function Guide. The guide index and detail show the raw pinned draft title, description, command prose and supplemental context with a clearly provisional badge. This does not translate or change official audio, canonical spoken cue strings, status, timing, or related/chain destinations. It does not promote any guide resource to reviewed. Switch back to English and confirm the same profile then delete the isolated archive, outputs and profile.

The staged draft files cover 59 titles/descriptions, 73 commands and 264 supplements per locale. Their canonical documentation index and guide payload hashes match the current App. Shared preparation explanatory copy, canonical history and spoken cues attached to English audio do not become localized official content through this overlay. The stable My Morning or offline labels are not a claim of whole-app locale parity. See [first canary gates](FIRST_PUBLIC_LOCALE_CANARY.md) before considering any public release.

Morning Cue projections use source-current modern OCF commands only: 62 eligible activation/mode commands across 59 subjects per locale. Keep historic English guide snapshots and 65 distinct Original Human Plus entries unchanged; the latter are identified as English in the Spanish or Brazilian Portuguese cue picker. The spoken-cue records intentionally do not translate app chrome, historical claims, or official audio. The English picker and stored backups use their current shape, and PLUS FOCUS remains the existing English-only special case.

The checked-in private registry pins scripts and Morning Cues to [Core #82](https://github.com/ocfproject-org/open-consciousness-functions/pull/82) at \`cd221c5d39d21a071419607753f546948287b13e\`, not to unpublished authoring branches. Run both projection helpers against the exact source checkout before staging. Guide and affirmation assets retain their own source and digest pins; they are not represented as reviewed Core releases. Add an exact locale registry entry only after its native prefix, full verified script, Morning cues and affirmation assets exist. Registry choices are generated only into the disposable App and are never the public language list.

## Regenerate private script and Morning inputs

Use a disposable generation root with directories `app/`, `core/`, `deliver/`,
and `out/`. Extract the exact registry App revision into `app/` and the exact
registry Core revision into `core/`. Copy
`app/assets/practice/morning-cues.json` to the generation root as
`morning-cues.json`. With Core's Python dependencies installed, set
`PYTHONPATH` to the generation root's `core/scripts`, run both
`tool/project-private-personal-receipts.py GENERATION_ROOT` and
`tool/project-private-morning-receipts.py GENERATION_ROOT`, in that order.
Use `deliver/` as PERSONAL_RECEIPTS and `out/` as MORNING_RECEIPTS for
the stager. Keep generated provider JSON and packs private and temporary.

To reproduce the Linux route check, copy the two `tool/private_locale_*_test.dart.in`
files into the staged App's `test/` directory with the `.in` extension removed.
Copy the projection's `deliver/receipt.json` to
`private-locale-proof/receipt.json` in the staged App. Set the isolated XDG
directories, build the repository's native debug `ocf_engine` with CMake, and
point `LD_LIBRARY_PATH` to the build output. Run the two tests with the same
explicit private Dart flag. They exercise real Settings, Personal Functions,
shared cues, guides, affirmations, and the Morning Cue snapshot contract.

## One-command source-only CI verification

On Linux, run `tool/verify-private-locale-preview.sh APP_GIT CORE_GIT AUDIO_GIT`
with local read-only Git mirrors containing the exact commits in the two
checked-in pin files. Install the pinned Flutter SDK, Node, Core Python
requirements, CMake and Ninja first. `OCF_FLUTTER` and `OCF_PYTHON` may point
to the prepared executables. This runner reuses the repository projection,
staging and native Settings test entry points. It verifies the ordinary pinned
App does not package any private payloads, verifies exact English asset bytes,
runs both locale gates against the isolated native profile, and produces no
installer. All projected data and raw logs are discarded.

If used in hosted CI, run as an explicit source-only, read-only test job with
no signing secrets, release trigger or artifact upload. Do not call the
normal App release workflows on its scratch tree. Promoting either locale
to an installable edition is separate: require dedicated edition identity
and visible Preview labeling, a package-bound allowlist of exact locale
receipts, store/stable/default rejection, and installed-device upgrade/data
retention checks. An ordinary Flutter Dart define is not a package identity.

### Alpha.238 replay

Replayed the private Spanish and Brazilian Portuguese source-only harness on
Alpha.238 (`829e9ca00a898f56bb7781dfd5947aedf99ecf3e`). Both exact script
projections, regional My Morning choices and stale-affirmation controls passed.
Canonical English assets stayed byte-for-byte unchanged; the ordinary app
manifest still contains no provisional packs. Locked Flutter dependencies,
native engine build, default/invalid locale gates, and the real Settings and
Personal Function text routes passed. This does not publish an installer or
prove on-device microphone capture, rendered personal sessions or updates.

### Opt-in Linux recording round trip

Set `OCF_TEST_LOCALE_CAPTURE=1` when running the existing three-mirror
verification command on Linux. The verifier uses only a paced synthetic
stereo source in a private FIFO and a null playback device. It exercises
the normal Spanish and Brazilian Portuguese Personal Function recording,
full audition, acceptance, durable locale-keyed Library lookup, and replay.
The app tree is pinned; the recorder-title source under review is explicitly
overlaid before this opt-in test. No real microphone, personal recordings,
profiles, or packaged installer are used. The default source-only test mode
does not start a recorder.

### Full-session render check

With the exact projected Personal Function packs already in a disposable
generation directory, set `OCF_TEST_FULL_LOCALE_PERSONAL_PACKS` to its
`deliver/` directory and run `flutter test test/personal_spanish_render_test.dart`
with the native test engine and isolated audio sink described above. Both exact
locale packs are checked against the registry. Each case accepts synthetic
replacement takes, reopens a complete timeline with its own locale’s clips and
Focus beds, renders FLAC, and checks native replay and completion. The legacy
Spanish-only environment override is still supported. No audio or installer is
published by this check.


### Translation corrections in staged Preview

Open **Settings → Listening help** for a general correction, or open a
function’s recording details or guide to send a correction tied to that
function. The general action appears only after the matching provisional
Help translation loads. A provisional guide or recording detail shows a brief community translation
label with a **Report a translation problem** action in Spanish or Brazilian
Portuguese. This only appears when the displayed content has an admitted
provisional pack. English, reviewed content and failed pack lookups do not
get the action. The report screen shows the exact locale, public function
or page reference, app version and an empty suggestion line before
opening a mail draft. People can copy the template offline or open the
official OCF Discord separately. Opening Discord does not fill a post or
copy the template; the app does not send the email, include logs, read
personal content or attach account/device identifiers. A missing mail client
does not block copying the visible template.
