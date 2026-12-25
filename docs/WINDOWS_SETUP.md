# Windows Setup packaging

When available, the Windows x64 **Setup EXE** installs OCF Preview for the
current Windows user. It does not request administrator rights. The Start menu
and Settings → Apps → Installed apps list **OCF Preview**. Uninstalling Setup
removes the program files and shortcuts; it does not remove your recordings,
sessions, or settings. Save and close OCF Preview before running Setup or
uninstalling, particularly with Alpha.245 and other versions predating the
update guard. With compatible newer versions, Setup asks you to close OCF
normally or cancel. Setup never closes it or restarts it for you.

- Setup files: `%LOCALAPPDATA%\Programs\OCF`.
- Existing and new app data: `%LOCALAPPDATA%\OCF Preview`. The ZIP and Setup
  use the same app-data directory. Back up important data before upgrading.
- The portable ZIP remains a separate download. Its existing runtime
  prerequisites still apply. Setup carries the x64 Visual C++ app-local files
  from the Visual Studio redistributable directory, not a system-wide installer.
- Setup is unsigned. Windows may warn about the unknown publisher. Download it
  and its SHA-256 sidecar from the same official GitHub release; do not use an
  unexpected copy. A checksum verifies bytes, not an independent publisher
  signature.

## Release engineering

Build the portable ZIP normally first. Pass that exact ZIP, its independently
pinned SHA-256, and the desktop PE version (`version+build`) to
`packaging/build-windows-setup.ps1` on Windows with Inno Setup 6.3+ and the
Visual Studio x64 VC143 redistributable files. The output is a separate
`ocf-preview_<version>_windows-x64-setup.exe` and matching `.sha256`. It
includes every original ZIP file unchanged. The marker beside the program
identifies installer ownership, not provenance or authorization to update.
Installing an older OCF executable through Setup does not add new features
such as in-app updates to that executable.

The historical no-publish rehearsal upgraded the exact Alpha.238 portable
payload, wrapped in Setup, to the released Alpha.247 ZIP payload, also
wrapped in Setup. It verified the installed package files, ran the app
before and after upgrading, and retained a synthetic data file through
uninstall in an isolated standard-user profile.

The ordinary main release workflow now builds Setup as a separate candidate
from the same-run verified Windows ZIP and tests it on a dedicated hosted
standard account. Once the ordinary desktop release is public, a separate
append-only promotion checks the exact tag commit, frozen notes, release ID,
same-run Setup artifact digest, and matching published portable ZIP. It
appends only the verified Setup EXE and its SHA-256 sidecar; it never replaces
existing assets. If Setup or its verification fails, the portable ZIP and
other verified installers remain available.

[Alpha.280](https://github.com/ocfproject-org/ocf-app/releases/tag/v0.1.0-alpha.280)
includes both the portable ZIP and unsigned per-user Setup with checksums.
Use the portable ZIP for any older release where Setup and its receipt are
not listed. The exact public Alpha.279 ZIP and Setup passed the dedicated
standard-account [language, restart and corrupt-payload test](https://github.com/ocfproject-org/ocf-app/actions/runs/51672200397/job/159727067105).
That proof does not cover physical Windows hardware or the separate native
in-app updater handoff. Direct launch and copied-path acceptance remain
separate from installer publication; OCF does not bypass ordinary Windows
trust prompts.
