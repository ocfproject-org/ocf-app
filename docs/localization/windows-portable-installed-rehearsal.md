# Windows x64 standard ZIP locale rehearsal

This draft adds guarded staging and verifies the **archive contract**, not an installed Spanish or
Brazilian Portuguese Windows build. No workflow publishes or uploads a package,
uses store credentials, or requires Michael's Windows machine. Standard Windows
does not provide evidence for the visualizer.

## Frozen input for the eventual hosted rehearsal

Use Windows 2025 x64 and the existing Flutter 3.50.1 toolchain. The inputs are
one exact same-org App source SHA with a **Windows** admission branch, exact
Core/Audio/website content pins, the reviewed #261 Windows plan and independent
plan digest, and the exact standard ZIP produced by the official bundler. In
line with the Linux rehearsal's provenance split (#277), keep the original
canonical content App pin embedded in Morning Cues; set the separate runtime
App SHA to the source being packaged and tested. Don't repin the content to the
build SHA, substitute a Linux receipt, enable the Android staging flag, or use the generic provisional bypass define.
The staging adapter checks that the exact runtime is a descendant of both the
independently pinned true main and #273. Fetch real ancestry history, not only
the tip objects. It checks the #273 Timeline source and untouched English,
canonical registry, dependency lockfile and standard Windows builder against
Git. Only the projected workspace changes: Windows release startup opens
extra locales if the portable receipt and canonical content both admit; an
absent/mismatched asset falls back to normal choices without writing Settings.

Run `packaging/rehearse-windows-portable-locale.ps1` with parameters Repository
(the exact runtime Git object store), TrueMain, Projection (canonical replay
before any platform launcher mutation), ProjectionSha256, Plan, PlanSha256,
and Build (the approved Windows build integer). Projection fingerprint is
SHA-256 of UTF-8 compact JSON (no terminal newline) containing lexicographically
sorted [relative/POSIX/path, sha256] rows for every regular file. No Git
metadata, cache, junction or symlink is permitted. Record this during
independently reviewed projection, not just before accepting unknown files.
The wrapper refuses an elevated token, stages in a fresh throwaway directory,
runs the ordinary Windows native/launch smoke on the extracted ZIP, probes the
exact same ZIP, then removes the scratch package and tree. No approved Windows
candidate/standard-user session was supplied for this draft, so CI uses only
synthetic fixtures and parses the PowerShell entry point.

Check the same job's captured exact ZIP digest (or verify trusted upstream
same-org candidate provenance) before reuse. With no package extraction or UI:

```powershell
python packaging/windows_portable_locale_probe.py `
  --plan $env:FROZEN_PLAN --plan-sha256 $env:EXPECTED_PLAN_SHA `
  --registry $env:CANONICAL_REGISTRY `
  --package $env:CANDIDATE_ZIP --package-sha256 $env:EXPECTED_ZIP_SHA
```

The probe checks exact receipt, pinned asset bytes (including English and
reviewed changelog), ZIP path aliases and x64 PE runtime modules. An archive
preflight result is never accepted as runtime evidence.

## Runtime evidence to collect, separately per case

1. Reuse the extraction, PE version check and synthetic decoder from
   `packaging/build-windows-preview.ps1 -SmokeLaunch -SmokeNativeAudio` for
   the **same hashed ZIP**, not a second source build. The existing launcher
   only proves an expected window appears and the native fixture decodes; it
   does not prove UI language or physical output. Put the runner/child check
   under a real standard user token before claiming non-admin acceptance; a
   temp profile alone does not de-elevate the GitHub runner.
2. For OS detection, configure a disposable user's Windows preferred language
   list for each case (English, es-MX, pt-BR) before child launch and verify
   the exact child-reported `PlatformDispatcher.locales` tags. Do not treat
   PowerShell culture overrides, POSIX `LANG`, or the app's language override
   as Windows OS-locale evidence. If the runner cannot provision the profile,
   spawn the child in it, or reliably expose the actual locale, report that
   case unavailable on hosted Windows without silently skipping it.
3. Drive Home → Settings using actual accessibility labels. Verify first launch
   selects the expected language, manual override to English persists on
   restart, and System resets to the OS-selected language. Check Browse cue
   and Preparation text, Help/Info, and standard Windows controls/dialogs;
   confirm official English audio is still described as English. Synthetic
   audio can establish decode; installed playback/persistence/dialog
   acceptance needs its own observations. Record exact failures separately
   instead of counting an English fallback as localized.
4. Use fresh child data per case, normal launch without elevation or Windows
   registration, stop only owned test processes, and remove only owned setup
   and test profiles when finished. No installer or artifacts are published.
   Once real results exist, use the full #248 evidence against the exact source
   inventory, package digest and tested source via #261's release verifier.

## Fixed Alpha.240 hosted rehearsal

The separate Windows plan is [frozen here](windows-alpha-240-plan.json).
The no-publish workflow independently compares the observed hashes to these
pre-recorded local source measurements before building:

- Projected tree b42baf26e62549fefa7f31b567fa7bb649e911ea79bff5ebeee43d7d9680142a
- Plan 5b70b08a07e2a2428894d457903498916198845c73e59b7745ed33b1a7cb2de5
- Packaged receipt expected f8f88b02575ece1ce5afd313677faa491ec284c595dc7032033c592f2e5d9b8b

The exact runtime App source is #273; the Morning Cues App content source
remains the older canonical pin. The existing renderer generates private
Alpha.240 notes for the recorded ancestry range rather than passing off the
old tracked changelog as current. The downstream Windows builder does not
re-render them. No source archive, installer, replay packet or synthetic
fixtures are uploaded. If the hosted process has an elevated token, run
build/native-decoder verification only. Such a job does not prove
non-elevated startup, OS locale selection, local playback or saved settings.

## Disposable standard-user startup probe

The separate hosted-only standard-user QA branch uses the normal Windows local
account and PowerShell alternate-credential process APIs, not a simulated
token. The job's elevated build process never opens the test app. It checks
and extracts the same ZIP, creates one short-lived account with only Users
membership, and grants that SID read/execute access only to the scratch
app/harness. The child checks the SID, actual non-admin membership, medium
integrity, and its loaded profile before executing the app. OCF's window
owner must match that SID. The per-user language-list probes expect real
English, Spanish, and Brazilian Portuguese Home and Settings labels from
Windows Microsoft Active Accessibility (MSAA), which Flutter enables when a
screen reader queries the child window. Each per-user language-list change
precedes a fresh login so the startup uses the Windows setting, not a Flutter
override. Names are verified on the owned app's window descendants; title
and ownership still emit separate startup evidence when a locale's labels
are missing. The probes do not alter machine language, UAC, security
policy, credentials, or a user's machine. The account, profile when unloaded,
and all job-owned copies are cleaned; no artifact is uploaded.

The Windows runner may not support ordinary alternate local logon into a
usable desktop, changing the temporary user's language preferences, or the
accessibility surface. A failed or unavailable probe is not an installed
success and does not invalidate the independent compiled ZIP/native decode.
The independent Settings picker case uses only the normal accessibility
default actions on the app's own verified Windows controls to choose Spanish
and Brazilian Portuguese with Windows kept in English. Each case requires the
actual captions after selecting, followed by a closed and freshly started
process with the same standard user's profile. Picker/restart success is
separate from System auto-detection and from deeper route or playback proof.

Microsoft references:
[Start-Process](https://learn.microsoft.com/powershell/module/Microsoft.PowerShell.Management/Start-Process),
[New-LocalUser](https://learn.microsoft.com/powershell/module/microsoft.powershell.localaccounts/new-localuser),
[mandatory integrity control](https://learn.microsoft.com/windows/win32/secauthz/mandatory-integrity-control).

The locale diagnostic also reads the first Windows thread language with the
same read-only MUI fallback flags used by Flutter's embedder. This separates
a preferred-language list entry from what the OS actually exposes through
its native language API. If the expected captions are absent, the probe
reveals only whether literal English fallback captions exist, never a dump
of the accessibility tree.

The bounded keyboard-only draft branch reuses the exact Windows packaging
workflow and standard account for a single Settings-picker case. It confirms
the normal English startup, asks Windows to activate only the app's owned
foreground handle, cycles focus with at most 48 permitted navigation
keystrokes per phase, and sends Enter only after the actual focused MSAA
caption matches the expected control. It immediately aborts on an unsafe or
denied foreground transition, a missing label, or rejected input. This does
not install language packs or prove the hosted OS can select a regional UI
language. An unproven picker action leaves the regional persistence test
incomplete.

The Windows catalog-reader branch extends the normal Settings picker route,
but does not repeat a restart solely to prove the already-verified picker
persistence. It opens Listen → Browse official recordings, filters the
packaged catalog by Clear Zone's stable ID, verifies the combined cue order,
follows the normal Function Guide → Open Preparation button to the
standalone detail and its localized bundled-script reader, then checks a
canonical opening sentence. This avoids the ambiguous recording row with a
separate Play control. English UI startup and locale selection remain
strict checks; both regional packaged routes run even if one does not pass. The fresh profile has no
prior catalog cache. The reviewed source loads its packaged catalog when no
cache exists and loads the localized Preparation assets through the verified
bundle. The probe does not activate any Refresh, Play, download, copy, or
remote edition transcript actions.

The hosted Windows runner's network is not isolated. This is a packaged-text
UI check with ambient connectivity, **not** a Windows offline acceptance
test; it does not assert no egress was possible. A genuine offline rehearsal
needs a separate pre-approved isolated Windows desktop (with no network
adapter or default routes) and the same verified ZIP and standard-user steps.
Do not change firewall or system settings on this hosted worker or anyone's
workstation to make this smoke look offline.

The Windows info-route probe is stacked separately on the catalog probe.
It checks the shipped Settings entry points for About, Listening Help,
Quick Tour, app changelog, and the bundled privacy page in English,
Spanish, and Brazilian Portuguese. It only checks specific visible
route markers (not exhaustive text coverage), uses the real application
language picker for the two non-English cases, and never opens external
pages or uploads the package. Regional Windows auto-detection is not
covered by this probe.

The separate Windows Settings-menu rehearsal opens native appearance and
official recording format dropdowns in English, Spanish, and Brazilian
Portuguese, chooses options with normal keyboard input, restarts the
program, and closes each reopened menu with Escape. Only two known
preference records in the disposable profile are read to independently
verify saved choices. This samples interaction and localization; it
does not test dark-mode contrast, real-device rendering, or playback.
