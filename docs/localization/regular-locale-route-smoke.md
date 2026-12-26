# Ordinary paired-locale route smoke

This replaces the useful integrated coverage from the historical private canary
(#204) without reviving that canary's separate source authority or startup flag.
The normal admission reader and native identity contract are unmodified.

Ordinary hosted app CI runs the checked-in complete guide/history regression in
`test/regular_locale_routes_test.dart`: all 59 guides, 73 commands, 264
supplements, all four Preparation scripts, 65 historical cue IDs and original
English hashes. This is actual pinned content, not a translated-audio claim.
The complete Personal, affirmation and modern Morning payload pair is not
checked into the ordinary English package. Its full-route test is explicitly
skipped unless supplied by the normal exact staging helper.

## Exact full route, isolated Linux checkout

Use a clean disposable checkout of the **actual candidate revision**, with the
pinned Flutter SDK, its locked dependencies, Core Python prerequisites, Node,
CMake and Ninja already prepared. Stage the exact regular release receipt and
run the smoke against that same checkout:

```sh
source=$(git rev-parse HEAD)
payload=$(mktemp -d /tmp/ocf-route-payload.XXXXXXXX)
trap 'rm -rf -- "$payload"' EXIT
bash packaging/stage-regular-locale-payload.sh "$source" github-linux-deb \
  0.1.0-alpha.900021 900021 "$payload/pair"
bash tool/verify-regular-locale-routes.sh "$payload/pair"
```

The runner creates its own temporary XDG data/config/runtime profile and native
library build, then deletes only those directories. It does not touch an
installed app, production assets, signing keys or release settings. The test
feeds the actual exact staged immutable bytes to
`resolveInstalledRegularLocales` with a synthetic native receipt read of the
same channel, source, version and digest. It does not pretend to exercise an
installed package's native marker.

The app enters the real Settings selector with EN → ES → PT-BR → FR → zh-Hans → EN in one
offline profile, verifies the persisted choice and native localized Personal
editor/recorder prompt identity, exact source-wording accessibility metadata
and edit/save/reopen/restore (without assigning unknown edited words a guessed
language), shared voice, guide prose source attributes and selectable localized
function script, Preparation transcript, 62 modern and 65 historical Morning cue
identities and presentation,
same stable affirmation favorite, stored routine and final English source and
practice state hash/bytes. All HTTP creation in the UI journey is refused.
Recording/audio output, physical platform UI, actual installed package
admission, signer, migration and distribution acceptance still require their
normal independent checks. A passing ordinary CI result alone is **not** a
passing complete generated-pair route smoke.
