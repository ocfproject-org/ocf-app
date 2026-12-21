# Windows Setup updates

The manual Settings → About → Check for Windows updates action is only
shown for an x64 direct setup installed under the standard per-user Programs
directory with the exact OCF installer marker. Portable ZIP, custom
locations and store installs do not stage or open an update through this
flow. Nothing checks automatically or runs in the background.

The check offers only a newer published OCF release with the exact Windows
Setup and published checksum. After choosing Download setup, the app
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

[Windows Settings captured in that fixture](../screenshots/windows-setup-updates-settings.png). These private test builds do not establish that a public setup is available or that the live GitHub transfer and device-specific Windows security dialogs have been verified.
