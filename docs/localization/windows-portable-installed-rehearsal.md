# Windows x64 standard ZIP locale rehearsal

This draft verifies the **archive contract**, not an installed Spanish or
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
build SHA, substitute a Linux receipt, enable the Android staging flag, or use
the generic provisional bypass define. If the Windows startup adapter is
absent, keep this a source-only rehearsal.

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
