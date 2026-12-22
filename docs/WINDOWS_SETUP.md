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

The Windows rehearsal upgrades the exact historical .238 portable payload,
wrapped in Setup, to the exact released .247 ZIP payload, also wrapped in
Setup. It runs the Windows application before and after upgrading and verifies
the installed package files and a synthetic data file through uninstall.
A dependent hosted job checks the same run’s artifact and exercises those exact
Setup bytes as a disposable standard local user against the pinned .247 ZIP.
It does not publish anything or use an owner's Windows profile.

For future main releases, Setup is smoke-tested as a separate candidate after
the same-run Windows ZIP, including a disposable standard-account install/upgrade
check before artifact upload. Only after the ordinary desktop release is public,
a separate promotion job checks the exact tag commit, frozen notes, release ID,
same-run Setup artifact digest, and the matching published portable ZIP.
It appends only the verified Setup EXE and its sidecar, without replacing
anything. If Setup or its verification fails, the portable ZIP and other
installers are unaffected.
