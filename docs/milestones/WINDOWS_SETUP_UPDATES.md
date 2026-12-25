# Windows Setup updates

The manual Settings → About → Check for Windows updates action is only
shown for an x64 direct setup installed under the standard per-user Programs
directory with the exact OCF installer marker. Portable ZIP, custom
locations and store installs do not stage or open an update through this
flow. Nothing checks automatically or runs in the background.

The check offers only a newer published OCF release with the exact Windows
Setup and published checksum. Public inventory, checksum and Setup requests
explicitly request uncompressed identity encoding (including the approved asset
redirect); unexpectedly encoded responses fail closed rather than being parsed
as raw JSON or installer bytes. After choosing Download setup, the app
verifies the size and SHA-256. It asks Windows Attachment Services to save
the file under Windows attachment policy. Failure or quarantine stops the
flow; the official releases page remains available. The user is told the
setup is unsigned and must confirm opening it separately. Opening uses
the native Windows shell through the external launcher, not a command
interpreter, and does not request elevation or bypass Windows UI. Save your work and close OCF normally when setup asks. The setup checks the running app through the session-local OCF installer mutex; neither side force-closes the app or restarts it automatically.

A release checksum detects mismatched downloads, not a publisher
signature. The metadata, setup and checksum share GitHub as a trust
domain. Declining before opening Setup removes the app-created staged copy. A
shell handoff attempt leaves the copy undisturbed. On a later update,
OCF only reclaims an exact, verified receipt at least 24 hours old and no
newer than the installed build. Windows must grant the actual Inno
SetupMutex and exclusive access to the original non-linked file. Two
per-user staging slots cap retention; if neither can be reclaimed, use
the official browser fallback. OCF does not delete unknown files or an
active setup.

In the [paired hosted rehearsal](https://github.com/ocfproject-org/ocf-app/actions/runs/50910377041), a standard user opened Settings → About in a real Setup-installed app. Setup B was blocked while A ran. Clicking Cancel left A, its executable and synthetic data intact. Closing A normally allowed B to install and reopen with the same synthetic data.

[Windows Settings captured in that fixture](../screenshots/windows-setup-updates-settings.png). Those private test builds do not establish that the live GitHub transfer or device-specific Windows security dialogs have been verified. The public [Alpha.247 release](https://github.com/ocfproject-org/ocf-app/releases/tag/v0.1.0-alpha.247) now lists a per-user x64 Setup and checksum alongside the portable ZIP; it does not include this new in-app updater.

## Forward-port acceptance

The updater is tested separately from installer publication. The next
combined candidate must use the actual per-user Setup pipeline and marker
(see [installer packaging draft #338](https://github.com/ocfproject-org/ocf-app/pull/338)). Use a disposable standard account with a synthetic local library; no elevated process, production credentials, or real user data.

1. Build two consecutive test versions from the combined source; package
   each with the real Setup payload and exact corresponding digest.
2. Install A normally for the test user, open its real Settings → About,
   and confirm the Windows Setup action is visible. The unmarked portable
   build must omit it. The installed app must present only B’s notes and
   size, and stage nothing until the user explicitly chooses Download setup.
3. Provide B and its receipt through a fixture transport in a test build
   only, never through a production endpoint override. Independently check
   staged bytes against the real B payload digest. Cancel at each consent
   stage and verify A and its synthetic library remain intact.
4. Confirm the separate Open Windows setup action. Preserve normal Windows
   attachment and shell trust prompts; do not bypass unknown-publisher
   policy. Check B runs under the same account/session without elevation.
5. While A is running, verify Setup does not replace it or force it to close.
   Close A normally, finish Setup and reopen B. Verify version, payload,
   synthetic library and pinned recording persist, then remove only fixture
   files after the installer exits.

An unsigned Setup can update a per-user install. The published SHA-256 is
an integrity check, not a code-signing certificate, and no Windows policy
is bypassed. Exact live GitHub network handoff, the combined installed-app
upgrade, and final public package remain separate unverified gates.
